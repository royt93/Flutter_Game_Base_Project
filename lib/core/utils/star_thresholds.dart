import 'sdk_result.dart';

/// Turns a result (a score, a number of moves, a time) into 0 to 5 stars by
/// comparing it with a table of thresholds.
///
/// With `lowerIsBetter: false` (scores) the [thresholds] must strictly rise,
/// and a value earns a star for every threshold it reaches or passes
/// (`value >= threshold`). With `lowerIsBetter: true` (moves, seconds) they
/// must strictly fall, and a value earns a star for every threshold it
/// reaches or beats (`value <= threshold`). Landing exactly on a threshold
/// earns the star.
///
/// Example: `StarThresholds(thresholds: [100, 250, 500])` gives 0 stars below
/// 100, 1 star from 100, 2 from 250 and 3 from 500.
///
/// Only the mapping lives here; what the value means and how it is scored is
/// up to the game. Use `StarRating` or `ProgressBarStars` to show the result.
///
/// The constructor throws [ArgumentError] for an empty table, more than five
/// thresholds, a NaN or infinite threshold, or thresholds that are not strictly
/// ordered. [fromJson] reads untrusted data (for example remote config) and
/// never throws.
class StarThresholds {
  StarThresholds({required List<num> thresholds, this.lowerIsBetter = false})
    : thresholds = List<num>.unmodifiable(thresholds) {
    if (thresholds.isEmpty || thresholds.length > 5) {
      throw ArgumentError.value(
        thresholds.length,
        'thresholds.length',
        'must be between 1 and 5',
      );
    }
    for (final t in thresholds) {
      if (t.isNaN || t.isInfinite) {
        throw ArgumentError.value(t, 'thresholds', 'must be finite');
      }
    }
    for (var i = 1; i < thresholds.length; i++) {
      final ok = lowerIsBetter
          ? thresholds[i] < thresholds[i - 1]
          : thresholds[i] > thresholds[i - 1];
      if (!ok) {
        throw ArgumentError.value(
          thresholds,
          'thresholds',
          lowerIsBetter
              ? 'must strictly decrease when lowerIsBetter is true'
              : 'must strictly increase',
        );
      }
    }
  }

  /// The table, one entry per star, in the order the stars are earned.
  final List<num> thresholds;

  /// True when a smaller value is better (moves, time).
  final bool lowerIsBetter;

  /// The most stars this table can give.
  int get maxStars => thresholds.length;

  bool _reaches(num value, num threshold) =>
      lowerIsBetter ? value <= threshold : value >= threshold;

  /// Stars earned by [value], from 0 to [maxStars]. A NaN value earns 0
  /// (every comparison with NaN is false).
  int starsFor(num value) {
    var stars = 0;
    for (final t in thresholds) {
      if (!_reaches(value, t)) break;
      stars++;
    }
    return stars;
  }

  /// The next threshold [value] has not reached yet, or `null` when it already
  /// has the maximum stars. Handy for "N more to get another star".
  num? nextThreshold(num value) {
    final stars = starsFor(value);
    return stars >= thresholds.length ? null : thresholds[stars];
  }

  /// The table for saving or sending.
  Map<String, Object?> toJson() => {
    'thresholds': thresholds,
    'lowerIsBetter': lowerIsBetter,
  };

  /// Reads a table from untrusted data. Any missing, mistyped or invalid
  /// field returns a failure; never throws.
  static SdkResult<StarThresholds> fromJson(Object? json) {
    SdkResult<StarThresholds> bad(String why) =>
        SdkFailure<StarThresholds>(kind: SdkErrorKind.validation, message: why);
    if (json is! Map) return bad('star table must be an object');
    final raw = json['thresholds'];
    final lower = json['lowerIsBetter'] ?? false;
    if (raw is! List || raw.any((e) => e is! num)) {
      return bad('thresholds must be a list of numbers');
    }
    if (lower is! bool) return bad('lowerIsBetter must be true or false');
    try {
      return SdkSuccess(
        StarThresholds(
          thresholds: [for (final e in raw) e as num],
          lowerIsBetter: lower,
        ),
      );
    } on ArgumentError catch (e) {
      return bad('star table is invalid: ${e.name}');
    }
  }
}
