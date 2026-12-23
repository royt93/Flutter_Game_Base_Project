import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// A generated Sudoku: [puzzle] has `0` for an empty cell, [solution] is the
/// one and only way to complete it. Both are 9 x 9 and mutable, like any
/// [Grid]; copy before editing if you need the originals.
class SudokuPuzzle {
  const SudokuPuzzle._(this.puzzle, this.solution, this.givens);

  /// The starting board, digits 1..9 and `0` for an empty cell.
  final Grid<int> puzzle;

  /// The unique completed board.
  final Grid<int> solution;

  /// How many cells of [puzzle] are filled in.
  final int givens;
}

/// The outcome of [Sudoku.solve].
class SudokuSolveResult {
  const SudokuSolveResult._(this.solutions, this.complete);

  /// The completed boards found, at most `maxSolutions` of them.
  final List<Grid<int>> solutions;

  /// Whether the search reached a verdict. `true` means it either ran out of
  /// possibilities (so [solutions] holds every solution) or stopped because it
  /// found `maxSolutions`. `false` means it hit `maxNodes` first, so
  /// [solutions] is only a lower bound.
  final bool complete;
}

/// How a [SudokuHint] was worked out.
enum SudokuHintKind {
  /// The cell has exactly one digit that fits.
  nakedSingle,

  /// A digit fits in exactly one cell of a row, column or box.
  hiddenSingle,
}

/// One cell the player can fill in with certainty, from [Sudoku.nextHint].
class SudokuHint {
  const SudokuHint._(this.cell, this.value, this.kind);

  /// The cell to fill.
  final GridPoint cell;

  /// The digit that goes there, 1..9.
  final int value;

  /// The reasoning that proves it.
  final SudokuHintKind kind;
}

const _rows = <List<int>>[
  [0, 1, 2, 3, 4, 5, 6, 7, 8],
  [9, 10, 11, 12, 13, 14, 15, 16, 17],
  [18, 19, 20, 21, 22, 23, 24, 25, 26],
  [27, 28, 29, 30, 31, 32, 33, 34, 35],
  [36, 37, 38, 39, 40, 41, 42, 43, 44],
  [45, 46, 47, 48, 49, 50, 51, 52, 53],
  [54, 55, 56, 57, 58, 59, 60, 61, 62],
  [63, 64, 65, 66, 67, 68, 69, 70, 71],
  [72, 73, 74, 75, 76, 77, 78, 79, 80],
];

final List<List<int>> _units = [
  ..._rows,
  for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c],
  for (var b = 0; b < 9; b++)
    [
      for (var k = 0; k < 9; k++)
        ((b ~/ 3) * 3 + k ~/ 3) * 9 + (b % 3) * 3 + k % 3,
    ],
];

int _rowOf(int i) => i ~/ 9;
int _colOf(int i) => i % 9;
int _boxOf(int i) => (i ~/ 27) * 3 + (i % 9) ~/ 3;

int _bitCount(int mask) {
  var n = 0;
  while (mask != 0) {
    mask &= mask - 1;
    n++;
  }
  return n;
}

// Fisher-Yates from the end, drawing from [random]; the exact draw order is
// part of the seeded behaviour, so it does not use List.shuffle.
void _shuffle(List<int> items, SeededRandom random) {
  for (var i = items.length - 1; i > 0; i--) {
    final j = random.nextInt(i + 1);
    final t = items[i];
    items[i] = items[j];
    items[j] = t;
  }
}

// Depth-first search: always fills the empty cell with the fewest candidates
// (the first one on a tie), counting every tentative placement against a budget.
class _Search {
  _Search(
    List<int> start, {
    required this.maxSolutions,
    required this.maxNodes,
    this.random,
  }) : cells = Uint8List.fromList(start) {
    for (var i = 0; i < 81; i++) {
      final v = cells[i];
      if (v == 0) continue;
      final bit = 1 << (v - 1);
      if ((_rowMask[_rowOf(i)] | _colMask[_colOf(i)] | _boxMask[_boxOf(i)]) &
              bit !=
          0) {
        consistent = false;
      }
      _rowMask[_rowOf(i)] |= bit;
      _colMask[_colOf(i)] |= bit;
      _boxMask[_boxOf(i)] |= bit;
    }
  }

  final Uint8List cells;
  final int maxSolutions;
  final int maxNodes;
  final SeededRandom? random;
  final _rowMask = List<int>.filled(9, 0);
  final _colMask = List<int>.filled(9, 0);
  final _boxMask = List<int>.filled(9, 0);
  final solutions = <Uint8List>[];
  bool consistent = true;
  bool aborted = false;
  int _nodes = 0;

  void run() {
    if (consistent) _dfs();
  }

  // Returns true to stop the whole search.
  bool _dfs() {
    var best = -1, bestMask = 0, bestCount = 10;
    for (var i = 0; i < 81; i++) {
      if (cells[i] != 0) continue;
      final mask =
          ~(_rowMask[_rowOf(i)] | _colMask[_colOf(i)] | _boxMask[_boxOf(i)]) &
          0x1FF;
      final count = _bitCount(mask);
      if (count < bestCount) {
        best = i;
        bestMask = mask;
        bestCount = count;
      }
    }
    if (best == -1) {
      solutions.add(Uint8List.fromList(cells));
      return solutions.length >= maxSolutions;
    }
    final digits = [
      for (var d = 1; d <= 9; d++)
        if ((bestMask >> (d - 1)) & 1 == 1) d,
    ];
    if (random != null) _shuffle(digits, random!);
    final r = _rowOf(best), c = _colOf(best), b = _boxOf(best);
    for (final d in digits) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      final bit = 1 << (d - 1);
      cells[best] = d;
      _rowMask[r] |= bit;
      _colMask[c] |= bit;
      _boxMask[b] |= bit;
      if (_dfs()) return true;
      cells[best] = 0;
      _rowMask[r] &= ~bit;
      _colMask[c] &= ~bit;
      _boxMask[b] &= ~bit;
    }
    return false;
  }
}

/// Reading, checking and solving 9 x 9 Sudoku boards. A board is a [Grid] of
/// `int`, exactly 9 x 9, with `0` for an empty cell and 1..9 for a digit; any
/// other size or value is a `validation` failure.
abstract final class Sudoku {
  /// The board side.
  static const int size = 9;

  /// Most solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Largest search budget [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(Grid<int> board) {
    if (board.width != size || board.height != size) {
      return 'a Sudoku board must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = board[GridPoint(x, y)];
        if (v < 0 || v > 9) return 'cells must hold 0..9';
      }
    }
    return null;
  }

  static List<int> _flatten(Grid<int> board) => [
    for (var y = 0; y < size; y++)
      for (var x = 0; x < size; x++) board[GridPoint(x, y)],
  ];

  static Grid<int> _toGrid(List<int> cells) =>
      Grid<int>.generate(size, size, (p) => cells[p.y * size + p.x]);

  /// Looks for up to [maxSolutions] (1..100) completions of [board], trying at
  /// most [maxNodes] (1..10,000,000) tentative digits so that a hard board
  /// cannot hang the caller. A board that breaks the rules already (a repeated
  /// digit in a row, column or box) simply has no solutions. See
  /// [SudokuSolveResult.complete] for what to conclude when the budget ran out.
  static SdkResult<SudokuSolveResult> solve(
    Grid<int> board, {
    int maxSolutions = 2,
    int maxNodes = 100000,
  }) {
    SdkResult<SudokuSolveResult> bad(String why) =>
        SdkFailure<SudokuSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(board);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(
      _flatten(board),
      maxSolutions: maxSolutions,
      maxNodes: maxNodes,
    )..run();
    return SdkSuccess(
      SudokuSolveResult._([
        for (final s in search.solutions) _toGrid(s),
      ], !search.aborted),
    );
  }

  /// The cells of [board] that share a digit with another cell in their row,
  /// column or box, each listed once, in reading order (top row first).
  static SdkResult<List<GridPoint>> conflicts(Grid<int> board) {
    final problem = _problem(board);
    if (problem != null) {
      return SdkFailure<List<GridPoint>>(
        kind: SdkErrorKind.validation,
        message: problem,
      );
    }
    final cells = _flatten(board);
    final clash = List<bool>.filled(81, false);
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) continue;
      for (var j = i + 1; j < 81; j++) {
        if (cells[j] != cells[i]) continue;
        if (_rowOf(i) == _rowOf(j) ||
            _colOf(i) == _colOf(j) ||
            _boxOf(i) == _boxOf(j)) {
          clash[i] = clash[j] = true;
        }
      }
    }
    return SdkSuccess([
      for (var i = 0; i < 81; i++)
        if (clash[i]) GridPoint(_colOf(i), _rowOf(i)),
    ]);
  }

  /// A cell that can be filled in for certain, or `null` when no single can be
  /// found (including an empty board, a full board, and a board that has
  /// already hit a dead end). Naked singles are tried first, scanning cells in
  /// reading order; then hidden singles, scanning the rows top to bottom, then
  /// the columns left to right, then the boxes in reading order, and within each
  /// unit the digits 1 to 9. It never guesses and does no deeper reasoning, so
  /// it can say `null` for a board that is still solvable. A board with a
  /// [conflicts] entry is a `validation` failure.
  static SdkResult<SudokuHint?> nextHint(Grid<int> board) {
    SdkResult<SudokuHint?> bad(String why) =>
        SdkFailure<SudokuHint?>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(board);
    if (problem != null) return bad(problem);
    final cells = _flatten(board);
    final used = List<int>.filled(81, 0);
    final rowMask = List<int>.filled(9, 0);
    final colMask = List<int>.filled(9, 0);
    final boxMask = List<int>.filled(9, 0);
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) continue;
      final bit = 1 << (cells[i] - 1);
      if ((rowMask[_rowOf(i)] | colMask[_colOf(i)] | boxMask[_boxOf(i)]) &
              bit !=
          0) {
        return bad('the board has conflicting digits');
      }
      rowMask[_rowOf(i)] |= bit;
      colMask[_colOf(i)] |= bit;
      boxMask[_boxOf(i)] |= bit;
    }
    for (var i = 0; i < 81; i++) {
      used[i] = rowMask[_rowOf(i)] | colMask[_colOf(i)] | boxMask[_boxOf(i)];
    }
    for (var i = 0; i < 81; i++) {
      if (cells[i] != 0) continue;
      final free = ~used[i] & 0x1FF;
      if (_bitCount(free) == 1) {
        return SdkSuccess(
          SudokuHint._(
            GridPoint(_colOf(i), _rowOf(i)),
            _bitCount(free - 1) + 1,
            SudokuHintKind.nakedSingle,
          ),
        );
      }
    }
    for (final unit in _units) {
      for (var d = 1; d <= 9; d++) {
        final bit = 1 << (d - 1);
        int? only;
        var count = 0;
        for (final i in unit) {
          if (cells[i] == 0 && used[i] & bit == 0) {
            only = i;
            count++;
          }
        }
        if (count == 1) {
          return SdkSuccess(
            SudokuHint._(
              GridPoint(_colOf(only!), _rowOf(only)),
              d,
              SudokuHintKind.hiddenSingle,
            ),
          );
        }
      }
    }
    return const SdkSuccess(null);
  }
}

/// Makes Sudoku puzzles that have exactly one solution, from a seed.
///
/// It fills a board at random, then removes clues in a random order, keeping
/// each removal only if the puzzle still has a single solution. The same seed
/// and settings always give the same puzzle.
abstract final class SudokuGenerator {
  /// Fewest and most clues that can be requested.
  static const int minGivens = 22;
  static const int maxGivens = 60;

  /// Largest search budget per uniqueness check accepted.
  static const int maxNodesLimit = 1000000;

  /// Makes a puzzle aiming for [givens] filled cells (22..60, default 30).
  ///
  /// [givens] is a target, not a promise: no clue is removed unless the puzzle
  /// stays unique, so when no further clue can go the puzzle keeps more than
  /// requested (a very low target such as 22 is often not reachable). Read the
  /// real count from [SudokuPuzzle.givens]. A uniqueness check that does not
  /// finish within [maxNodesPerCheck] (1..1,000,000) tentative digits counts as
  /// "not removable", so a hard check can never produce a puzzle with several
  /// solutions. No difficulty rating is made: the clue count is the only knob.
  static SdkResult<SudokuPuzzle> generate({
    required int seed,
    int givens = 30,
    int maxNodesPerCheck = 100000,
  }) {
    SdkResult<SudokuPuzzle> bad(String why) =>
        SdkFailure<SudokuPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (givens < minGivens || givens > maxGivens) {
      return bad('givens must be $minGivens..$maxGivens');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..$maxNodesLimit');
    }
    final random = SeededRandom(seed);
    final fill = _Search(
      Uint8List(81),
      maxSolutions: 1,
      maxNodes: 1 << 30,
      random: random,
    )..run();
    final solution = fill.solutions.first;
    final puzzle = Uint8List.fromList(solution);
    final order = [for (var i = 0; i < 81; i++) i];
    _shuffle(order, random);
    var clues = 81;
    for (final cell in order) {
      if (clues <= givens) break;
      final keep = puzzle[cell];
      puzzle[cell] = 0;
      final check = _Search(puzzle, maxSolutions: 2, maxNodes: maxNodesPerCheck)
        ..run();
      if (!check.aborted && check.solutions.length == 1) {
        clues--;
      } else {
        puzzle[cell] = keep;
      }
    }
    return SdkSuccess(
      SudokuPuzzle._(Sudoku._toGrid(puzzle), Sudoku._toGrid(solution), clues),
    );
  }
}
