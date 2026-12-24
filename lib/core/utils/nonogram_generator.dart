import 'grid_pathfinding.dart';
import 'nonogram.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// A generated nonogram: the [picture] (`true` is filled), its [clues] and how
/// many pictures were drawn before this one was accepted.
class NonogramPuzzle {
  const NonogramPuzzle._(this.picture, this.clues, this.attempts);

  /// The hidden picture. It is mutable, like any [Grid]; copy it before editing.
  final Grid<bool> picture;

  /// The row and column runs of [picture].
  final NonogramClues clues;

  /// Pictures drawn up to and including this one (1 when the first was good).
  final int attempts;
}

/// Makes nonogram puzzles that line-by-line reasoning can always finish.
///
/// It draws random pictures from one seeded stream and keeps the first that
/// [NonogramSolver] solves without guessing. A picture with no filled cell or
/// only filled cells is skipped (it is no puzzle). The same arguments always
/// give the same puzzle.
///
/// This promises a puzzle you can solve by logic alone, not a picture that
/// looks like anything, and it does not promise to succeed: on a large board or
/// with an extreme density most random pictures need a guess, so the attempts
/// can run out. That is reported as a retryable failure; try another seed, a
/// smaller board, a density near 0.5 or more attempts. As a rough guide, from
/// 10 x 10 up almost no picture below density 0.4 is solvable by line logic,
/// while 0.5 to 0.7 usually succeeds within a few attempts.
abstract final class NonogramGenerator {
  /// Lowest and highest accepted density (the chance a cell is filled).
  static const double minDensity = 0.2;
  static const double maxDensity = 0.8;

  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Makes a [width] x [height] puzzle (each side 5..30). [density] is the
  /// chance a cell is filled, 0.2..0.8; [maxAttempts] is how many random
  /// pictures to try, 1..1000. Bad arguments are `validation` failures. When no
  /// picture within the attempts can be solved by line reasoning, the result is
  /// a retryable failure (not a validation one). Never throws.
  static SdkResult<NonogramPuzzle> generate({
    required int width,
    required int height,
    required int seed,
    double density = 0.5,
    int maxAttempts = 100,
  }) {
    SdkResult<NonogramPuzzle> bad(String why) =>
        SdkFailure<NonogramPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (width < NonogramClues.minSide || width > NonogramClues.maxSide) {
      return bad(
        'width must be ${NonogramClues.minSide}..${NonogramClues.maxSide}',
      );
    }
    if (height < NonogramClues.minSide || height > NonogramClues.maxSide) {
      return bad(
        'height must be ${NonogramClues.minSide}..${NonogramClues.maxSide}',
      );
    }
    // Written so that NaN fails it.
    if (!(density >= minDensity && density <= maxDensity)) {
      return bad('density must be $minDensity..$maxDensity');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    final random = SeededRandom(seed);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final cells = [
        for (var i = 0; i < width * height; i++) random.nextDouble() < density,
      ];
      final filled = cells.where((c) => c).length;
      if (filled == 0 || filled == cells.length) continue;
      final picture = Grid<bool>.generate(
        width,
        height,
        (p) => cells[p.y * width + p.x],
      );
      final clues =
          (NonogramClues.fromGrid(picture) as SdkSuccess<NonogramClues>).value;
      if (NonogramSolver.solve(clues).status == NonogramStatus.solved) {
        return SdkSuccess(NonogramPuzzle._(picture, clues, attempt));
      }
    }
    return SdkFailure<NonogramPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no picture solvable by line reasoning in $maxAttempts attempts; '
          'try another seed, a smaller board, a density nearer 0.5, or more '
          'attempts',
    );
  }
}
