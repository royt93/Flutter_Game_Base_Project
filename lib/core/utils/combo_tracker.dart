import 'sdk_result.dart';

/// Counts a streak of hits that must each land within [windowMs] of the
/// previous one, and turns the streak into a score multiplier.
///
/// Only the counting lives here. What a hit is worth, and how the number is
/// shown (`ComboMeterBar`, `FloatingComboText`), is up to the game.
///
/// Time is an integer number of milliseconds the game passes in (for example
/// from `GameTimeController`); nothing here reads a clock, so the same calls
/// always give the same result. A `hit` at exactly `windowMs` after the last
/// one still continues the streak; one millisecond later starts a new streak
/// at 1.
///
/// [multiplier] is 1 for an empty streak, otherwise
/// `1 + (count - 1) ~/ stepEvery`, never above [maxMultiplier]. With
/// `stepEvery: 3`, hits 1-3 give 1x, hits 4-6 give 2x, and so on.
///
/// The constructor throws [ArgumentError] for a non-positive [windowMs] or
/// [stepEvery], or a [maxMultiplier] below 1. [hit] and [expireIfIdle] throw
/// [ArgumentError] for a negative time or one earlier than the last hit
/// (a programming error); [restore] reads untrusted data and never throws.
class ComboTracker {
  ComboTracker({
    required this.windowMs,
    this.maxMultiplier = 5,
    this.stepEvery = 1,
  }) {
    if (windowMs <= 0) {
      throw ArgumentError.value(windowMs, 'windowMs', 'must be positive');
    }
    if (maxMultiplier < 1) {
      throw ArgumentError.value(maxMultiplier, 'maxMultiplier', 'must be >= 1');
    }
    if (stepEvery < 1) {
      throw ArgumentError.value(stepEvery, 'stepEvery', 'must be >= 1');
    }
  }

  /// Longest allowed gap between two hits of one streak, in milliseconds.
  final int windowMs;

  /// Highest value [multiplier] can reach.
  final int maxMultiplier;

  /// Hits needed to raise [multiplier] by one.
  final int stepEvery;

  int _count = 0;
  int _best = 0;
  int? _lastHitMs;

  /// Hits in the current streak (0 when there is none).
  int get count => _count;

  /// Longest streak seen so far; reset and expiry never lower it.
  int get best => _best;

  /// Time of the latest hit, or `null` when there is no streak.
  int? get lastHitMs => _lastHitMs;

  /// Current multiplier, from 1 to [maxMultiplier].
  int get multiplier {
    if (_count == 0) return 1;
    final m = 1 + (_count - 1) ~/ stepEvery;
    return m > maxMultiplier ? maxMultiplier : m;
  }

  void _checkTime(int nowMs) {
    if (nowMs < 0) {
      throw ArgumentError.value(nowMs, 'nowMs', 'must not be negative');
    }
    final last = _lastHitMs;
    if (last != null && nowMs < last) {
      throw ArgumentError.value(
        nowMs,
        'nowMs',
        'must not be earlier than the last hit ($last)',
      );
    }
  }

  /// Registers a hit at [nowMs] and returns the new [count].
  int hit(int nowMs) {
    _checkTime(nowMs);
    final last = _lastHitMs;
    _count = (last != null && nowMs - last <= windowMs) ? _count + 1 : 1;
    _lastHitMs = nowMs;
    if (_count > _best) _best = _count;
    return _count;
  }

  /// Ends the streak now (a missed shot, a wrong tile). [best] is kept.
  void miss() {
    _count = 0;
    _lastHitMs = null;
  }

  /// Ends the streak if no hit landed within [windowMs] before [nowMs].
  /// Returns whether it ended one.
  bool expireIfIdle(int nowMs) {
    _checkTime(nowMs);
    final last = _lastHitMs;
    if (last == null || nowMs - last <= windowMs) return false;
    miss();
    return true;
  }

  /// The streak and best, for saving. [windowMs] and the other settings are
  /// code, not saved data.
  Map<String, Object?> toJson() => {
    'count': _count,
    'best': _best,
    'lastHitMs': _lastHitMs,
  };

  /// Loads a saved streak. Anything missing, mistyped or inconsistent returns
  /// a failure and leaves this tracker unchanged; never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final count = json['count'];
    final best = json['best'];
    final last = json['lastHitMs'];
    if (count is! int || best is! int) {
      return bad('saved count and best must be integers');
    }
    if (last != null && last is! int) {
      return bad('saved lastHitMs is not an integer');
    }
    if (count < 0 || best < count) {
      return bad('saved count must be >= 0 and not above best');
    }
    if (count == 0 && last != null) {
      return bad('an empty streak has no last hit');
    }
    if (count > 0 && last == null) return bad('a streak needs a last hit time');
    if (last is int && last < 0) return bad('saved lastHitMs is negative');
    _count = count;
    _best = best;
    _lastHitMs = last as int?;
    return const SdkSuccess<void>(null);
  }
}
