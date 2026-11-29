import 'dart:collection';

import 'package:get/get.dart';

import 'utils/sdk_result.dart';

/// Which loader path an item needs — the coordinator itself never touches
/// Flame/audio/Flutter asset APIs directly; a consumer's injected
/// [AssetLoaderFn] dispatches on this.
enum AssetKind { image, audio, flutterAsset, shader }

/// One entry in a scene's asset manifest.
///
/// [weight]'s only invariant (`> 0`) is enforced by
/// [AssetPreloadCoordinator]'s own `preload()` (ENH-89), not here — a
/// runtime `assert` on this `const`-constructible class would be
/// stripped from release builds anyway, and a genuine `if`/`throw` here
/// would force every `const` manifest list in this repo/consumers off
/// `const`. See `_validate()`'s own doc comment for the real check.
class AssetManifestItem {
  const AssetManifestItem({
    required this.id,
    required this.kind,
    required this.path,
    this.dependsOn = const [],
    this.required = true,
    this.weight = 1.0,
  });

  final String id;
  final AssetKind kind;
  final String path;

  /// Other item ids in the same manifest that must finish loading first.
  final List<String> dependsOn;

  /// A failed required item fails the whole [AssetPreloadCoordinator.preload]
  /// call (and blocks anything depending on it); a failed optional item is
  /// simply skipped — the scene proceeds without it.
  final bool required;

  /// Relative share of the overall progress bar this item represents.
  final double weight;
}

/// Loads one asset of a scene manifest. Called at most once per asset id until
/// that asset is unloaded.
typedef AssetLoaderFn = Future<void> Function(AssetManifestItem item);
/// Releases one asset when the last scene using it is unloaded.
typedef AssetUnloaderFn = void Function(AssetManifestItem item);

/// Preloads a scene's assets against a typed, dependency-aware manifest —
/// no concrete Flame/audio/Flutter-asset/shader API baked in; a consuming
/// app injects [loader] (dispatching on [AssetManifestItem.kind]) and
/// optionally [unloader].
///
/// **Cache**: an item id already loaded by a previous [preload] call is
/// never loaded twice — [loader] is only invoked the first time a given id
/// is needed, and every subsequent [preload]/[unloadScene] call for that
/// id just adjusts a reference count. Only once that count reaches 0 does
/// [unloadScene] call [unloader] — a shared asset shared across 2 scenes
/// survives unloading either scene alone.
///
/// **Dependency graph**: [AssetManifestItem.dependsOn] referencing an id
/// not present in the manifest, or a dependency cycle, is caught by
/// [preload] up front — a typed [SdkFailure] before any loader call runs,
/// never a runtime crash mid-load.
///
/// **Bounded concurrency**: items whose dependencies are already satisfied
/// load in parallel, capped at [maxConcurrent] in flight at once; a later
/// wave only starts once its dependencies finish.
///
/// **Progress** ([progress]/[progressOf], 0.0–1.0) only advances when an
/// item finishes in a way that lets the scene proceed with it — a
/// successful load, or an optional item's failure. A required item's
/// failure (and everything that transitively depends on it) never
/// contributes, so progress can never reach 1.0 while a required asset is
/// missing — a caller must inspect the returned [SdkResult] instead of
/// waiting for progress `== 1.0` to decide a scene is ready. [progress] is
/// shared across every call (correct for the common single-scene-at-a-time
/// usage); [progressOf] (ENH-88) tracks a specific [sceneId] independently,
/// for 2+ scenes actually preloading concurrently.
///
/// **Cancel/retry**: [cancel] stops starting new waves — everything already
/// in flight is still awaited to completion (never abandoned, so nothing
/// leaks), only items that hadn't started yet are left unprocessed.
/// [retryFailed] re-runs [preload] against [sceneId]'s own stored manifest
/// (the most recently preloaded scene when omitted) — already-cached items
/// are skipped again via the same cache, so only the previously-failed
/// (and anything they blocked) actually re-attempts, and reusing that same
/// scene id means none of them get double-counted in the ref count below.
///
/// **Scenes**: each [preload] call is its own scene, identified by
/// `sceneId` (an id you choose, so you can target a specific earlier scene
/// later) or an auto-generated one when omitted (matching the id of the
/// single implicit "current scene" every call site that doesn't need
/// multiple concurrent scenes already uses). An asset shared by more than
/// one scene is loaded once but reference-counted per scene: [unloadScene]
/// on one scene only calls [unloader] for an id once no other scene still
/// holds a reference to it.
class AssetPreloadCoordinator extends GetxService {
  AssetPreloadCoordinator({
    required this.loader,
    this.unloader,
    this.maxConcurrent = 4,
  }) {
    // BUG-49: was `assert(maxConcurrent >= 1, ...)` — stripped entirely in
    // release builds. A `maxConcurrent` sourced from remote/CMS config
    // could then arrive as 0 (or negative) in production with the check
    // compiled out, and `preload`'s inner `batch.length < maxConcurrent`
    // condition would never be true — `batch` stays empty forever, `ready`
    // never shrinks, and the outer loop spins forever without completing.
    // A plain `if`/`throw` is never stripped, in any build mode.
    if (maxConcurrent < 1) {
      throw ArgumentError.value(
        maxConcurrent,
        'maxConcurrent',
        'must be >= 1',
      );
    }
  }

  final AssetLoaderFn loader;
  final AssetUnloaderFn? unloader;
  final int maxConcurrent;

  static AssetPreloadCoordinator? get maybe =>
      Get.isRegistered<AssetPreloadCoordinator>()
      ? Get.find<AssetPreloadCoordinator>()
      : null;

  /// Shared "last active [preload] call" progress — fine for the common
  /// single-scene-at-a-time usage (every existing call site, unchanged),
  /// but 2+ [preload] calls actually running concurrently (fired without
  /// awaiting the first) interleave their writes to this SAME field, so
  /// neither scene's number is meaningful on its own. Use [progressOf]
  /// instead for that case (ENH-88).
  final progress = 0.0.obs;

  // ENH-88: per-scene progress, keyed the same way `_manifestsByScene`/
  // `_sceneHoldsId` already are — completes the "explicit sceneId, not an
  // implicit 'last scene'" API BUG-49 started for ref-counting/unload, but
  // hadn't yet covered for progress. Not removed on `unloadScene` (same as
  // `_refCounts`/`_loadedIds` aren't reset per-scene either) — a caller
  // can still read a just-unloaded scene's final progress value.
  final _progressByScene = <String, RxDouble>{};

  /// [sceneId]'s own weighted preload progress (0.0–1.0), independent of
  /// any other scene's concurrent [preload] call — see [progress]'s doc
  /// for why the shared field isn't safe to read under real concurrency.
  /// `0.0` for a [sceneId] never passed to [preload].
  RxDouble progressOf(String sceneId) =>
      _progressByScene.putIfAbsent(sceneId, () => 0.0.obs);

  final _refCounts = <String, int>{};
  final _loadedIds = <String>{};
  final _failedIds = <String>{};

  // BUG-49: was a single `_lastManifest` field — `unloadScene()` could only
  // ever target whichever scene was preloaded most recently, so preloading
  // scene A then scene B left no way to unload A specifically (or to
  // unload B while keeping A). Each scene now gets its own id (caller-
  // supplied via `preload(..., sceneId: ...)`, or an auto-generated one
  // when omitted — which is what every existing single-scene call site
  // still does, unchanged) and its own manifest + ref-count bookkeeping.
  final Map<String, List<AssetManifestItem>> _manifestsByScene = {};
  // assetId -> the set of scene ids currently holding a reference to it.
  // Re-preloading the SAME scene id (e.g. retryFailed()) must not add a
  // second reference for an id that scene already holds one for — that
  // was the other half of this bug: retryFailed() re-ran the full last
  // manifest through preload(), and every already-cached id in it got its
  // refCount bumped again on every retry, so a single unloadScene() call
  // could never actually free an asset that had been retried even once.
  final Map<String, Set<String>> _sceneHoldsId = {};
  String? _lastSceneId;
  int _autoSceneCounter = 0;

  bool _cancelRequested = false;

  bool isLoaded(String id) => _loadedIds.contains(id);

  Future<SdkResult<void>> preload(
    List<AssetManifestItem> manifest, {
    String? sceneId,
  }) async {
    final resolvedSceneId = sceneId ?? '__auto_${_autoSceneCounter++}';
    _manifestsByScene[resolvedSceneId] = manifest;
    _lastSceneId = resolvedSceneId;
    _cancelRequested = false;
    final sceneProgress = _progressByScene.putIfAbsent(
      resolvedSceneId,
      () => 0.0.obs,
    );
    progress.value = 0.0;
    sceneProgress.value = 0.0;

    final validationError = _validate(manifest);
    if (validationError != null) return validationError;

    if (manifest.isEmpty) {
      progress.value = 1.0;
      sceneProgress.value = 1.0;
      return const SdkSuccess(null);
    }

    final byId = {for (final item in manifest) item.id: item};
    final blocked = <String>{};
    final processed = <String>{};
    final totalWeight = manifest.fold<double>(0, (sum, i) => sum + i.weight);
    var doneWeight = 0.0;

    final ready = Queue<String>()
      ..addAll(manifest.where((i) => i.dependsOn.isEmpty).map((i) => i.id));

    while (ready.isNotEmpty && !_cancelRequested) {
      final batch = <String>[];
      while (ready.isNotEmpty && batch.length < maxConcurrent) {
        batch.add(ready.removeFirst());
      }

      await Future.wait(
        batch.map((id) async {
          final item = byId[id]!;
          processed.add(id);

          bool ok;
          if (blocked.contains(id)) {
            ok = false;
            _failedIds.add(id);
          } else if (_loadedIds.contains(id)) {
            ok = true;
          } else {
            try {
              await loader(item);
              _loadedIds.add(id);
              _failedIds.remove(id);
              ok = true;
            } catch (_) {
              _failedIds.add(id);
              ok = false;
            }
          }

          if (ok) {
            final holders = _sceneHoldsId.putIfAbsent(id, () => <String>{});
            if (holders.add(resolvedSceneId)) {
              _refCounts[id] = (_refCounts[id] ?? 0) + 1;
            }
          }
          if (ok || !item.required) {
            doneWeight += item.weight;
          }
          if (!ok && item.required) {
            for (final other in manifest) {
              if (other.dependsOn.contains(id)) blocked.add(other.id);
            }
          }
        }),
      );

      final currentProgress = totalWeight == 0 ? 1.0 : doneWeight / totalWeight;
      progress.value = currentProgress;
      sceneProgress.value = currentProgress;

      for (final item in manifest) {
        if (processed.contains(item.id) || ready.contains(item.id)) continue;
        if (item.dependsOn.every(processed.contains)) {
          ready.add(item.id);
        }
      }
    }

    if (_cancelRequested) {
      return const SdkFailure(
        kind: SdkErrorKind.unknown,
        message: 'Asset preload cancelled',
        retryable: true,
      );
    }

    final requiredFailedIds = [
      for (final item in manifest)
        if (item.required &&
            (_failedIds.contains(item.id) || blocked.contains(item.id)))
          item.id,
    ];
    if (requiredFailedIds.isNotEmpty) {
      return SdkFailure(
        kind: SdkErrorKind.unknown,
        message:
            'Required asset(s) failed to load: ${requiredFailedIds.join(', ')}',
        retryable: true,
      );
    }
    return const SdkSuccess(null);
  }

  /// Stops starting new waves — anything already loading finishes normally
  /// (never abandoned), items that hadn't started stay unprocessed.
  void cancel() => _cancelRequested = true;

  /// Re-runs [preload] for [sceneId] (the most recently preloaded scene
  /// when omitted) against its own stored manifest — reusing the SAME
  /// scene id, so ids that scene already holds a reference for don't get
  /// double-counted (see `_sceneHoldsId` above). Already-loaded ids are
  /// cache hits inside [preload] and never call [loader] again; only ids
  /// still in [_failedIds] (or newly blocked by one) actually retry.
  Future<SdkResult<void>> retryFailed({String? sceneId}) async {
    final target = sceneId ?? _lastSceneId;
    if (target == null) return const SdkSuccess<void>(null);
    return preload(_manifestsByScene[target] ?? const [], sceneId: target);
  }

  /// Decrements the reference count of every item in [sceneId]'s manifest
  /// (the most recently preloaded scene when omitted), calling [unloader]
  /// only for the ones that reach 0 — a still-referenced-by-another-scene
  /// asset survives.
  void unloadScene([String? sceneId]) {
    final target = sceneId ?? _lastSceneId;
    if (target == null) return;
    final manifest = _manifestsByScene[target];
    if (manifest == null) return;
    for (final item in manifest) {
      final holders = _sceneHoldsId[item.id];
      if (holders == null || !holders.remove(target)) continue;
      final current = _refCounts[item.id];
      if (current == null) continue;
      final next = current - 1;
      if (next <= 0) {
        _refCounts.remove(item.id);
        _loadedIds.remove(item.id);
        _sceneHoldsId.remove(item.id);
        unloader?.call(item);
      } else {
        _refCounts[item.id] = next;
      }
    }
    _manifestsByScene.remove(target);
  }

  SdkFailure<void>? _validate(List<AssetManifestItem> manifest) {
    // ENH-89: AssetManifestItem's own `weight` invariant is only an
    // `assert` (stripped in release builds) — it stays that way
    // deliberately, since AssetManifestItem is `const`-constructible and
    // used in `const` manifest lists throughout this repo/consumers;
    // giving its constructor a runtime-throwing body would force every
    // one of those call sites off `const`. This is the real runtime
    // trust boundary instead — every manifest passed to `preload()`
    // (including one assembled from remote content, not just a
    // hardcoded literal) is checked here, unconditionally, in every
    // build mode.
    for (final item in manifest) {
      if (item.weight <= 0) {
        return SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'Asset "${item.id}" has weight <= 0',
        );
      }
    }

    final ids = manifest.map((i) => i.id).toSet();
    for (final item in manifest) {
      for (final dep in item.dependsOn) {
        if (!ids.contains(dep)) {
          return SdkFailure(
            kind: SdkErrorKind.validation,
            message: 'Asset "${item.id}" depends on missing asset "$dep"',
          );
        }
      }
    }

    final byId = {for (final item in manifest) item.id: item};
    final color = <String, int>{};
    bool hasCycle(String id) {
      color[id] = 1;
      for (final dep in byId[id]!.dependsOn) {
        final depColor = color[dep] ?? 0;
        if (depColor == 1) return true;
        if (depColor == 0 && hasCycle(dep)) return true;
      }
      color[id] = 2;
      return false;
    }

    for (final item in manifest) {
      if ((color[item.id] ?? 0) == 0 && hasCycle(item.id)) {
        return const SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'Asset manifest has a dependency cycle',
        );
      }
    }
    return null;
  }
}
