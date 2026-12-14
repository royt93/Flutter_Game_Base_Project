import 'dart:math' as math;

import 'sdk_result.dart';

/// The new ratings of the two sides after a match, from [EloRating.update].
class EloResult {
  const EloResult({required this.ratingA, required this.ratingB});

  final int ratingA;
  final int ratingB;

  @override
  bool operator ==(Object other) =>
      other is EloResult &&
      other.ratingA == ratingA &&
      other.ratingB == ratingB;

  @override
  int get hashCode => Object.hash(ratingA, ratingB);

  @override
  String toString() => 'EloResult(A $ratingA, B $ratingB)';
}

/// The Elo rating arithmetic for a two-sided match (a duel, a ranked game
/// against a ghost, an asynchronous PvP result). Only the maths: matchmaking,
/// networking and storing the ratings are up to the game. Not Glicko, not
/// TrueSkill, and not for teams.
///
/// A rating is a whole number from [minRating] to [maxRating]. [expectedScore]
/// is the chance the first side is expected to score against the second: 0.5
/// when equal, about 0.76 when 200 points ahead, about 0.91 when 400 ahead.
///
/// [update] moves points from the side that did worse than expected to the one
/// that did better: A's change is `k * (scoreA - expected)`, rounded ONCE to a
/// whole number (halves away from zero) and then added to A and taken from B,
/// so the total of the two ratings stays exactly the same. The only things that
/// break that are the limits: a rating is kept between [minRating] (or the
/// `floor` you give, so nobody drops below a rank) and [maxRating].
///
/// Everything is validated and reported as a `validation` failure instead of
/// throwing, because ratings, `k` and results often come from saved or remote
/// data: a rating outside the range, a `k` outside [minK] to [maxK], a `scoreA`
/// other than exactly 0, 0.5 or 1, or a `floor` outside the range.
abstract final class EloRating {
  /// The lowest rating allowed.
  static const int minRating = 0;

  /// The highest rating allowed.
  static const int maxRating = 10000;

  /// The smallest `k` (how far one match can move a rating).
  static const int minK = 1;

  /// The largest `k`.
  static const int maxK = 100;

  static SdkFailure<T> _bad<T>(String why) =>
      SdkFailure<T>(kind: SdkErrorKind.validation, message: why);

  static bool _okRating(int r) => r >= minRating && r <= maxRating;

  /// The expected score of side A against side B, from 0 to 1:
  /// `1 / (1 + 10^((ratingB - ratingA) / 400))`. It is strictly between 0 and
  /// 1 for any realistic gap; at a gap of several thousand points the number
  /// rounds to exactly 0 or 1 (a sure win moves no points).
  static SdkResult<double> expectedScore(int ratingA, int ratingB) {
    if (!_okRating(ratingA) || !_okRating(ratingB)) {
      return _bad('ratings must be $minRating..$maxRating');
    }
    return SdkSuccess(_expected(ratingA, ratingB));
  }

  static double _expected(int a, int b) =>
      1 / (1 + math.pow(10, (b - a) / 400));

  /// The ratings after a match. [scoreA] is A's result: `1` a win, `0.5` a draw,
  /// `0` a loss (B's is the opposite). [k] is how big the swings are (32 is the
  /// common default; use a larger number for new players). With [floor], no
  /// rating goes below it, which can make the total grow by the points the floor
  /// refused to take.
  static SdkResult<EloResult> update({
    required int ratingA,
    required int ratingB,
    required double scoreA,
    int k = 32,
    int? floor,
  }) {
    if (!_okRating(ratingA) || !_okRating(ratingB)) {
      return _bad('ratings must be $minRating..$maxRating');
    }
    if (k < minK || k > maxK) return _bad('k must be $minK..$maxK');
    if (scoreA != 0 && scoreA != 0.5 && scoreA != 1) {
      return _bad('scoreA must be exactly 0, 0.5 or 1');
    }
    if (floor != null && !_okRating(floor)) {
      return _bad('floor must be $minRating..$maxRating');
    }
    final low = floor ?? minRating;
    final change = (k * (scoreA - _expected(ratingA, ratingB))).round();
    int keep(int r) => r < low ? low : (r > maxRating ? maxRating : r);
    return SdkSuccess(
      EloResult(
        ratingA: keep(ratingA + change),
        ratingB: keep(ratingB - change),
      ),
    );
  }
}
