import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';
import 'swipe_classifier.dart';

/// A sliding puzzle that is guaranteed to have a solution. [board] contains
/// every tile exactly once: `0` is the empty cell, and 1..N²-1 are the tiles.
/// [scramble] is the sequence of legal moves used to get here from the solved
/// board; [solution] is the reverse sequence and replays this board back to the
/// goal. It is a valid certificate, NOT promised to be the shortest solution.
class SlidingPuzzle {
  const SlidingPuzzle._({
    required this.board,
    required this.empty,
    required this.scramble,
    required this.solution,
  });

  /// The square board, with 0 marking the empty cell.
  final Grid<int> board;

  /// The empty cell's position in [board].
  final GridPoint empty;

  /// Legal moves of the empty cell from the solved board to this puzzle.
  final List<SwipeDirection> scramble;

  /// A valid move sequence from this puzzle back to the solved board.
  final List<SwipeDirection> solution;

  /// The width and height of [board].
  int get size => board.width;

  /// The actual move count, possibly one above the requested count when the
  /// shuffle would otherwise finish at the goal.
  int get scrambleMoves => scramble.length;
}

/// Makes a sliding puzzle by walking backwards from its solved state, so every
/// returned board is solvable WITHOUT running a potentially expensive solver
/// over all board permutations.
///
/// The solved board reads 1, 2, ..., N²-1, 0 in row order. Each scramble move
/// slides the empty cell one square; an immediate reversal is skipped if any
/// other move is legal. The returned [SlidingPuzzle.solution] reverses the
/// scramble; it is not necessarily shortest. A positive shuffle that finishes
/// at the goal gets one extra legal move, so it always returns an unsolved
/// board. Zero moves deliberately returns the solved board.
///
/// `size` is 2..5 and the requested `scrambleMoves` is 0..10000; actual work is
/// bounded by 10001 moves. The default count is `size * size * 10`. Invalid
/// runtime values return a `validation` failure. The same seed and parameters
/// reproduce the same puzzle. Mutating the returned grid invalidates its
/// recorded solution.
abstract final class SlidingPuzzleGenerator {
  /// The largest board edge accepted.
  static const int maxSize = 5;

  /// The largest number of shuffle moves accepted.
  static const int maxScrambleMoves = 10000;

  /// Generates a solvable square puzzle. [seed] may be any integer. Invalid
  /// [size] or [scrambleMoves] returns `SdkFailure.validation`; the generator
  /// never throws for those values.
  static SdkResult<SlidingPuzzle> generate({
    required int size,
    required int seed,
    int? scrambleMoves,
  }) {
    if (size < 2 || size > maxSize) {
      return _bad('size must be 2..$maxSize');
    }
    final count = scrambleMoves ?? size * size * 10;
    if (count < 0 || count > maxScrambleMoves) {
      return _bad('scrambleMoves must be 0..$maxScrambleMoves');
    }

    final board = Grid<int>.generate(size, size, (p) => p.y * size + p.x + 1);
    final empty = GridPoint(size - 1, size - 1);
    board[empty] = 0;
    final random = SeededRandom(seed);
    final scramble = <SwipeDirection>[];
    var blank = empty;
    SwipeDirection? previous;

    bool solved() {
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          if (board[GridPoint(x, y)] != (y * size + x + 1) % (size * size)) {
            return false;
          }
        }
      }
      return true;
    }

    for (var i = 0; i <= count; i++) {
      if (i == count && (count == 0 || !solved())) break;
      final choices = _legalMoves(blank, size);
      if (previous != null) choices.remove(_opposite(previous));
      final move = choices[random.nextInt(choices.length)];
      final next = _destination(blank, move);
      final tile = board[next];
      board[blank] = tile;
      board[next] = 0;
      blank = next;
      scramble.add(move);
      previous = move;
    }

    return SdkSuccess(
      SlidingPuzzle._(
        board: board,
        empty: blank,
        scramble: List<SwipeDirection>.unmodifiable(scramble),
        solution: List<SwipeDirection>.unmodifiable(
          scramble.reversed.map(_opposite),
        ),
      ),
    );
  }

  static SdkFailure<SlidingPuzzle> _bad(String why) =>
      SdkFailure<SlidingPuzzle>(kind: SdkErrorKind.validation, message: why);

  static List<SwipeDirection> _legalMoves(GridPoint empty, int size) => [
    if (empty.x > 0) SwipeDirection.left,
    if (empty.x < size - 1) SwipeDirection.right,
    if (empty.y > 0) SwipeDirection.up,
    if (empty.y < size - 1) SwipeDirection.down,
  ];

  static GridPoint _destination(GridPoint empty, SwipeDirection move) =>
      switch (move) {
        SwipeDirection.left => GridPoint(empty.x - 1, empty.y),
        SwipeDirection.right => GridPoint(empty.x + 1, empty.y),
        SwipeDirection.up => GridPoint(empty.x, empty.y - 1),
        SwipeDirection.down => GridPoint(empty.x, empty.y + 1),
      };

  static SwipeDirection _opposite(SwipeDirection move) => switch (move) {
    SwipeDirection.left => SwipeDirection.right,
    SwipeDirection.right => SwipeDirection.left,
    SwipeDirection.up => SwipeDirection.down,
    SwipeDirection.down => SwipeDirection.up,
  };
}
