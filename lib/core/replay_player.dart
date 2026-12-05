import 'replay_recorder.dart';
import 'utils/sdk_result.dart';

/// Plays a [ReplayCapsule]'s events back in time order. Pure Dart: it holds no
/// clock of its own, so a game drives it with the same delta it feeds its game
/// loop (e.g. `GameTimeController.tick`'s `dtSeconds`) and the same input
/// always yields the same events.
///
/// The player only hands out recorded EVENTS at the right moment. It does not
/// know the game's state, so it cannot make a replay deterministic: that is up
/// to the game (see the determinism note on [ReplayCapsule]). [seek] therefore
/// restarts from the beginning and returns every event up to the target for the
/// game to re-apply, instead of jumping.
///
/// Events with the same `offsetMs` keep their recorded order. [advance] never
/// returns an event twice and never skips one, however large the step is.
class ReplayPlayer {
  ReplayPlayer._(List<ReplayEvent> events) : _events = _sortedStable(events);

  // Dart's List.sort is not guaranteed stable, so equal offsets are tied by
  // their original index to keep the recorded order.
  static List<ReplayEvent> _sortedStable(List<ReplayEvent> events) {
    final indexed =
        [for (var i = 0; i < events.length; i++) (index: i, event: events[i])]
          ..sort((a, b) {
            final byOffset = a.event.offsetMs.compareTo(b.event.offsetMs);
            return byOffset != 0 ? byOffset : a.index.compareTo(b.index);
          });
    return List.unmodifiable([for (final e in indexed) e.event]);
  }

  /// Loads [capsule]. Fails with `validation` when an event has a negative
  /// offset (a corrupt or hand-edited capsule); never throws.
  static SdkResult<ReplayPlayer> load(ReplayCapsule capsule) {
    for (final e in capsule.events) {
      if (e.offsetMs < 0) {
        return const SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'Replay capsule has an event with a negative offset',
        );
      }
    }
    return SdkSuccess(ReplayPlayer._(capsule.events));
  }

  /// Loads a capsule received from outside (a file, a bug report): checks the
  /// signature against [secret] and the schema first, then [load]s it. Fails
  /// with `validation` for a missing/wrong checksum, a tampered or unsupported
  /// capsule; never throws.
  static SdkResult<ReplayPlayer> loadSigned(
    Map<String, Object?> signedJson,
    String secret,
  ) {
    final capsule = ReplayCapsule.importSigned(signedJson, secret);
    if (capsule == null) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'Replay capsule is missing, tampered or unsupported',
      );
    }
    return load(capsule);
  }

  final List<ReplayEvent> _events;
  int _next = 0;
  int _positionMicros = 0;
  bool _paused = false;
  double _speed = 1;

  /// Events in play order (time, then recorded order).
  List<ReplayEvent> get events => _events;

  /// How far playback has got, in whole milliseconds.
  int get positionMs => _positionMicros ~/ 1000;

  /// Offset of the last event, or 0 for an empty capsule.
  int get durationMs => _events.isEmpty ? 0 : _events.last.offsetMs;

  bool get isPaused => _paused;
  double get speed => _speed;

  /// True once every event has been returned. An empty capsule is finished
  /// from the start.
  bool get isFinished => _next >= _events.length;

  void pause() => _paused = true;
  void resume() => _paused = false;

  /// Sets the playback speed (1 = as recorded, 0.5 = half, 2 = double). Rejects
  /// a non-finite or non-positive [value] and keeps the old speed.
  SdkResult<double> setSpeed(double value) {
    if (!value.isFinite || value <= 0) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'Replay speed must be finite and > 0',
      );
    }
    _speed = value;
    return SdkSuccess(value);
  }

  /// Moves playback forward by [dtSeconds] (times [speed]) and returns the
  /// events that fell due, in order. Does nothing while paused. Fails with
  /// `validation` for a negative, NaN or infinite [dtSeconds] and leaves the
  /// position unchanged.
  SdkResult<List<ReplayEvent>> advance(double dtSeconds) {
    if (!dtSeconds.isFinite || dtSeconds < 0) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'dtSeconds must be finite and >= 0',
      );
    }
    if (_paused || isFinished) return const SdkSuccess(<ReplayEvent>[]);
    _positionMicros += (dtSeconds * _speed * Duration.microsecondsPerSecond)
        .round();
    return SdkSuccess(_takeDue());
  }

  /// Restarts from the beginning and returns every event with an offset up to
  /// [offsetMs] (inclusive) so the game can re-apply them to a fresh state.
  /// Playback then continues from [offsetMs]. Fails with `validation` for a
  /// negative [offsetMs]. Seeking past the end returns all events.
  SdkResult<List<ReplayEvent>> seek(int offsetMs) {
    if (offsetMs < 0) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'offsetMs must be >= 0',
      );
    }
    _next = 0;
    _positionMicros = offsetMs * 1000;
    return SdkSuccess(_takeDue());
  }

  /// Rewinds to the start without returning anything.
  void reset() {
    _next = 0;
    _positionMicros = 0;
  }

  List<ReplayEvent> _takeDue() {
    final due = <ReplayEvent>[];
    final limitMs = _positionMicros ~/ 1000;
    while (_next < _events.length && _events[_next].offsetMs <= limitMs) {
      due.add(_events[_next++]);
    }
    return due;
  }
}
