import 'package:flutter/foundation.dart';

import 'clamped_clock.dart';

/// A controllable clock for tests of time-gated systems (energy refill, daily
/// login, quests, season events, offline earnings). `advance` moves forward
/// what [nowMsClamped] and [todayEpochDayClamped] see, with no real waiting.
///
/// It only moves those two readers. A system that calls `DateTime.now()`
/// directly is not affected; every time-gated service in this kit reads time
/// through them. The clamp never goes backward, so time only moves forward
/// with [advance]; [reset] puts the offset back to zero but does not undo what
/// the clamp has already recorded, so use fresh storage in the next test.
///
/// It works only in debug and profile builds, the same as
/// [setDebugTimeOffsetMs]. In a release build [advance] and [reset] throw a
/// [StateError] instead of silently doing nothing, so a test that would not
/// really move time fails loudly. Tests run in debug, so this never shows up in
/// normal use.
///
/// Only one clock can be active at a time (they would overwrite each other's
/// offset): creating a second while the first is not disposed throws a
/// [StateError]. Call [dispose] (for example `addTearDown(clock.dispose)`) so
/// the offset returns to zero and cannot leak into the next test. After
/// [dispose], [advance] and [reset] throw [StateError].
class FakeClock {
  FakeClock() {
    if (_active) {
      throw StateError(
        'A FakeClock is already active; call dispose() on it before creating '
        'another.',
      );
    }
    _requireDebugBuild();
    _active = true;
    setDebugTimeOffsetMs(0);
  }

  static bool _active = false;

  Duration _elapsed = Duration.zero;
  bool _disposed = false;

  /// How far this clock has been advanced since it was created or last [reset].
  Duration get elapsed => _elapsed;

  /// Moves time forward by [by]. A zero duration does nothing. A negative
  /// duration throws [ArgumentError] and changes nothing, because the clamp
  /// cannot go backward.
  void advance(Duration by) {
    _requireUsable();
    if (by.isNegative) {
      throw ArgumentError.value(by, 'by', 'must not be negative');
    }
    _elapsed += by;
    setDebugTimeOffsetMs(_elapsed.inMilliseconds);
  }

  /// Sets the offset back to zero.
  void reset() {
    _requireUsable();
    _elapsed = Duration.zero;
    setDebugTimeOffsetMs(0);
  }

  /// Sets the offset back to zero and frees the single clock slot. Safe to call
  /// more than once.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _active = false;
    setDebugTimeOffsetMs(0);
  }

  void _requireUsable() {
    if (_disposed) {
      throw StateError('This FakeClock was disposed.');
    }
    _requireDebugBuild();
  }

  static void _requireDebugBuild() {
    if (!kDebugMode && !kProfileMode) {
      throw StateError(
        'FakeClock only works in debug and profile builds; setDebugTimeOffsetMs '
        'does nothing in release.',
      );
    }
  }
}
