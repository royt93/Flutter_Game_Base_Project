import 'dart:math';

import 'seeded_random.dart';
import 'sdk_result.dart';

/// One kind of enemy (or pickup, or hazard) a wave should produce: [count]
/// spawns of [kind], one every [intervalMs] milliseconds, starting
/// [startOffsetMs] after the wave begins.
///
/// [jitterMs] (default 0) adds a random delay of `0..jitterMs` to EACH spawn,
/// drawn from the schedule's seeded generator, so a wave feels less
/// mechanical while staying reproducible. Jitter never reorders a kind's own
/// spawns: spawn *n* is never later than spawn *n+1* would be at zero jitter
/// plus its own jitter, and the schedule sorts every due spawn by time.
class SpawnEntry {
  SpawnEntry({
    required this.kind,
    required this.count,
    required this.intervalMs,
    this.startOffsetMs = 0,
    this.jitterMs = 0,
  }) {
    if (kind.trim().isEmpty) {
      throw ArgumentError.value(kind, 'kind', 'must not be blank');
    }
    if (count <= 0) {
      throw ArgumentError.value(count, 'count', 'must be positive');
    }
    if (intervalMs <= 0) {
      throw ArgumentError.value(intervalMs, 'intervalMs', 'must be positive');
    }
    if (startOffsetMs < 0) {
      throw ArgumentError.value(
        startOffsetMs,
        'startOffsetMs',
        'must not be negative',
      );
    }
    if (jitterMs < 0) {
      throw ArgumentError.value(jitterMs, 'jitterMs', 'must not be negative');
    }
  }

  /// What to spawn; the game decides what the string means.
  final String kind;
  final int count;
  final int intervalMs;
  final int startOffsetMs;
  final int jitterMs;

  /// Time of the last spawn at zero jitter, relative to the wave start.
  int get lastSpawnMs => startOffsetMs + (count - 1) * intervalMs;

  /// Reads an entry from untrusted data (remote config, a content pack).
  /// Never throws: any bad or missing field returns a failure.
  static SdkResult<SpawnEntry> fromJson(Object? json) {
    if (json is! Map) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'spawn entry must be an object',
      );
    }
    final kind = json['kind'];
    final count = json['count'];
    final interval = json['intervalMs'];
    final offset = json['startOffsetMs'] ?? 0;
    final jitter = json['jitterMs'] ?? 0;
    if (kind is! String ||
        count is! int ||
        interval is! int ||
        offset is! int ||
        jitter is! int) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'spawn entry fields have the wrong type',
      );
    }
    try {
      return SdkSuccess(
        SpawnEntry(
          kind: kind,
          count: count,
          intervalMs: interval,
          startOffsetMs: offset,
          jitterMs: jitter,
        ),
      );
    } on ArgumentError catch (e) {
      return SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'spawn entry is out of range: ${e.name}',
      );
    }
  }
}

/// One wave: the entries that run together. It ends when its last spawn is
/// due, or earlier if the game calls [WaveSchedule.nextWave].
class Wave {
  Wave(List<SpawnEntry> entries) : entries = List.unmodifiable(entries) {
    if (entries.isEmpty) {
      throw ArgumentError.value(entries, 'entries', 'must not be empty');
    }
  }

  final List<SpawnEntry> entries;

  /// Latest possible spawn time of this wave relative to its start, jitter
  /// included.
  int get durationMs =>
      entries.map((e) => e.lastSpawnMs + e.jitterMs).reduce(max);
}

/// One thing that became due: spawn [kind] now. [waveIndex] is the wave it
/// belongs to and [atMs] is the exact time within that wave it was due, so a
/// large [WaveSchedule.advance] can still place each spawn precisely.
class Spawn {
  const Spawn({
    required this.kind,
    required this.waveIndex,
    required this.atMs,
  });

  final String kind;
  final int waveIndex;
  final int atMs;

  @override
  bool operator ==(Object other) =>
      other is Spawn &&
      other.kind == kind &&
      other.waveIndex == waveIndex &&
      other.atMs == atMs;

  @override
  int get hashCode => Object.hash(kind, waveIndex, atMs);

  @override
  String toString() => 'Spawn($kind, wave $waveIndex, at ${atMs}ms)';
}

/// A deterministic spawn timetable for shooters, tower defense and survival
/// games. Pure Dart: it tells you WHAT to spawn and WHEN; creating the
/// enemies, their behavior and counting survivors are the game's job.
///
/// Waves run one after another on game time you feed in with [advance]. Wave
/// *n+1* starts when wave *n*'s last spawn is due (time based), or as soon as
/// the game calls [nextWave], for example when the player cleared the field
/// early. [nextWave] drops the spawns still pending in the current wave.
///
/// Reproducible: the same [seed] and the same sequence of [advance] and
/// [nextWave] calls always give the same spawns, however the time is sliced
/// (one big step or many small ones). All random jitter is drawn up front
/// when a wave starts, so slicing cannot change the draws.
///
/// [toJson] and [restoreFrom] save and resume mid-wave with identical
/// results. [restoreFrom] reads untrusted data and never throws.
///
/// The constructor throws [ArgumentError] for no waves.
class WaveSchedule {
  WaveSchedule({required List<Wave> waves, required int seed})
    : waves = List.unmodifiable(waves),
      _seed = seed,
      _random = SeededRandom(seed) {
    if (waves.isEmpty) {
      throw ArgumentError.value(waves, 'waves', 'must not be empty');
    }
    _startWave(0);
  }

  final List<Wave> waves;
  final int _seed;
  SeededRandom _random;

  int _waveIndex = 0;
  int _waveElapsedMs = 0;
  // Pending spawns of the current wave, sorted by time (stable by entry order).
  List<_Pending> _pending = [];
  bool _finished = false;

  /// Index of the wave now running (the last wave's index once finished).
  int get currentWave => _waveIndex;

  /// True once every wave's spawns have been handed out.
  bool get isFinished => _finished;

  /// Milliseconds elapsed in the current wave.
  int get waveElapsedMs => _waveElapsedMs;

  void _startWave(int index) {
    _waveIndex = index;
    _waveElapsedMs = 0;
    final list = <_Pending>[];
    var order = 0;
    for (final e in waves[index].entries) {
      for (var i = 0; i < e.count; i++) {
        final jitter = e.jitterMs == 0 ? 0 : _random.nextInt(e.jitterMs + 1);
        list.add(
          _Pending(
            e.startOffsetMs + i * e.intervalMs + jitter,
            order++,
            e.kind,
          ),
        );
      }
    }
    list.sort((a, b) {
      final byTime = a.atMs.compareTo(b.atMs);
      return byTime != 0 ? byTime : a.order.compareTo(b.order);
    });
    _pending = list;
  }

  /// Moves game time forward by [deltaMs] and returns every spawn that became
  /// due, in time order (across waves if the step is big enough). A delta of
  /// 0 returns an empty list; a negative delta throws [ArgumentError]. After
  /// the schedule finishes, it always returns an empty list.
  List<Spawn> advance(int deltaMs) {
    if (deltaMs < 0) {
      throw ArgumentError.value(deltaMs, 'deltaMs', 'must not be negative');
    }
    final due = <Spawn>[];
    var remaining = deltaMs;
    while (!_finished) {
      final wave = waves[_waveIndex];
      final waveEnd = wave.durationMs;
      final target = _waveElapsedMs + remaining;
      while (_pending.isNotEmpty && _pending.first.atMs <= target) {
        final p = _pending.removeAt(0);
        due.add(Spawn(kind: p.kind, waveIndex: _waveIndex, atMs: p.atMs));
      }
      if (target < waveEnd) {
        _waveElapsedMs = target;
        break;
      }
      // The wave's last spawn is due: carry leftover time into the next wave.
      remaining = target - waveEnd;
      if (_waveIndex + 1 >= waves.length) {
        _waveElapsedMs = waveEnd;
        _finished = true;
      } else {
        _startWave(_waveIndex + 1);
      }
    }
    return due;
  }

  /// Ends the current wave now and starts the next one; its pending spawns
  /// are dropped. Returns `false` (and does nothing) when already on the last
  /// wave or finished.
  bool nextWave() {
    if (_waveIndex + 1 >= waves.length) return false;
    _startWave(_waveIndex + 1);
    return true;
  }

  /// Saves the position, enough to resume with [restoreFrom] on a schedule
  /// built from the same waves and seed.
  Map<String, Object?> toJson() => {
    'seed': _seed,
    'wave': _waveIndex,
    'elapsedMs': _waveElapsedMs,
    'finished': _finished,
    'random': _random.snapshot().toJson(),
    'pending': [for (final p in _pending) p.toJson()],
  };

  /// Resumes from [json]. The schedule must have been built from the same
  /// waves and seed as the one that was saved. Returns a failure (and leaves
  /// this schedule untouched) for anything missing, malformed, from another
  /// seed or not matching the waves; never throws.
  SdkResult<void> restoreFrom(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final seed = json['seed'];
    final wave = json['wave'];
    final elapsed = json['elapsedMs'];
    final finished = json['finished'];
    final random = json['random'];
    final pending = json['pending'];
    if (seed is! int || wave is! int || elapsed is! int || finished is! bool) {
      return bad('saved position has missing or wrong-typed fields');
    }
    if (seed != _seed) return bad('saved position belongs to another seed');
    if (wave < 0 || wave >= waves.length) {
      return bad('saved wave is out of range');
    }
    if (elapsed < 0) return bad('saved elapsed time is negative');
    if (finished && wave != waves.length - 1) {
      return bad('cannot be finished before the last wave');
    }
    if (random is! Map || pending is! List) {
      return bad('saved random state or pending list is malformed');
    }
    final SeededRandom restoredRandom;
    try {
      restoredRandom = SeededRandom.fromSnapshot(
        RandomSnapshot.fromJson(Map<String, Object?>.from(random)),
      );
    } on Object {
      return bad('saved random state is invalid');
    }
    final restored = <_Pending>[];
    for (final item in pending) {
      final p = item is Map
          ? _Pending.tryFromJson(Map<String, Object?>.from(item))
          : null;
      if (p == null) return bad('a saved pending spawn is malformed');
      restored.add(p);
    }
    final knownKinds = {for (final e in waves[wave].entries) e.kind};
    if (restored.any((p) => !knownKinds.contains(p.kind))) {
      return bad('a saved spawn is not part of this wave');
    }
    var last = -1;
    for (final p in restored) {
      if (p.atMs < last) return bad('saved pending spawns are out of order');
      last = p.atMs;
    }
    _random = restoredRandom;
    if (finished && restored.isNotEmpty) {
      return bad('finished schedule cannot have pending spawns');
    }
    _waveIndex = wave;
    _waveElapsedMs = elapsed;
    _finished = finished;
    _pending = restored;
    return const SdkSuccess<void>(null);
  }
}

class _Pending {
  _Pending(this.atMs, this.order, this.kind);

  final int atMs;
  final int order;
  final String kind;

  Map<String, Object?> toJson() => {'at': atMs, 'order': order, 'kind': kind};

  static _Pending? tryFromJson(Map<String, Object?> j) {
    final at = j['at'];
    final order = j['order'];
    final kind = j['kind'];
    if (at is! int || order is! int || kind is! String || at < 0) return null;
    return _Pending(at, order, kind);
  }
}
