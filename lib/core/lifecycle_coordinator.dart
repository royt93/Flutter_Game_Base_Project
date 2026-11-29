import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'audio_manager.dart';
import 'debug_log.dart';
import 'storage_service.dart';

/// App visibility as the coordinator sees it. Everything except `resumed`
/// (inactive, paused, hidden, detached) counts as `background`.
enum RoyLifecycleState { foreground, background }

/// What a lifecycle hook is told: the app just went to `background`, or came
/// back (`resumed`). Only fired when [RoyLifecycleState] actually changes.
enum RoyLifecycleEvent { background, resumed }

/// A callback registered with [RoyLifecycleCoordinator.registerHook]. Hooks
/// run one at a time in registration order; one that throws or exceeds
/// `hookTimeout` is recorded as a failure and does not stop the others.
typedef RoyLifecycleHook = Future<void> Function(RoyLifecycleEvent event);

/// A lifecycle step that failed: the hook's registered [name] (or the built-in
/// `storage.flush` / `memory.trim`) and the [error] it threw.
class RoyLifecycleHookFailure {
  const RoyLifecycleHookFailure(this.name, this.error);
  final String name;
  final Object error;
}

/// Ordered, isolated lifecycle dispatcher shared by SDK modules and consumers.
class RoyLifecycleCoordinator extends GetxService with WidgetsBindingObserver {
  RoyLifecycleCoordinator({
    this.hookTimeout = const Duration(seconds: 2),
    this.trimMemoryOnBackground = false,
    void Function()? onTrimMemory,
  }) : _onTrimMemory = onTrimMemory;

  final Duration hookTimeout;
  final bool trimMemoryOnBackground;
  final void Function()? _onTrimMemory;
  final state = RoyLifecycleState.foreground.obs;
  final failures = <RoyLifecycleHookFailure>[].obs;
  final _hooks = <({String name, RoyLifecycleHook callback})>[];
  RoyLifecycleState? _lastDispatched;

  /// Gets the instance if already registered (safe to call from
  /// game/widget tests).
  static RoyLifecycleCoordinator? get maybe =>
      Get.isRegistered<RoyLifecycleCoordinator>()
      ? Get.find<RoyLifecycleCoordinator>()
      : null;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  void registerHook(String name, RoyLifecycleHook callback) {
    _hooks.add((name: name, callback: callback));
  }

  void removeHook(String name) {
    _hooks.removeWhere((hook) => hook.name == name);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final next = switch (state) {
      AppLifecycleState.resumed => RoyLifecycleState.foreground,
      AppLifecycleState.inactive ||
      AppLifecycleState.paused ||
      AppLifecycleState.hidden ||
      AppLifecycleState.detached => RoyLifecycleState.background,
    };
    if (_lastDispatched == next) return;
    _lastDispatched = next;
    this.state.value = next;
    unawaited(
      _dispatch(
        next == RoyLifecycleState.background
            ? RoyLifecycleEvent.background
            : RoyLifecycleEvent.resumed,
      ),
    );
  }

  Future<void> _dispatch(RoyLifecycleEvent event) async {
    if (event == RoyLifecycleEvent.background) {
      AudioManager.maybe?.pauseBgm();
      try {
        await StorageService.maybe?.flush();
      } catch (error) {
        failures.add(RoyLifecycleHookFailure('storage.flush', error));
      }
      if (trimMemoryOnBackground) {
        try {
          if (_onTrimMemory != null) {
            _onTrimMemory();
          } else {
            PaintingBinding.instance.imageCache.clear();
            PaintingBinding.instance.imageCache.clearLiveImages();
          }
        } catch (error) {
          failures.add(RoyLifecycleHookFailure('memory.trim', error));
          dlog('memory trim failed: $error');
        }
      }
    } else {
      AudioManager.maybe?.resumeBgm();
    }
    for (final hook in List.of(_hooks)) {
      try {
        await hook.callback(event).timeout(hookTimeout);
      } catch (error) {
        failures.add(RoyLifecycleHookFailure(hook.name, error));
        dlog('lifecycle hook ${hook.name} failed: $error');
      }
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _hooks.clear();
    super.onClose();
  }
}
