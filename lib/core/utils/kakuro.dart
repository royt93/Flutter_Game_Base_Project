import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The outcome of [Kakuro.solve].
class KakuroSolveResult {
  const KakuroSolveResult._(this.solutions, this.complete);

  /// The completed boards found, at most `maxSolutions` of them.
  final List<Grid<int>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's board stands against the Kakuro-lite rules, from
/// [Kakuro.check].
class KakuroCheck {
  const KakuroCheck._(
    this.conflicts,
    this.wrongRows,
    this.wrongCols,
    this.givenMismatches,
    this.isFilled,
  );

  /// Cells that share a digit (`1..9`) with another cell in their row or column.
  final List<GridPoint> conflicts;

  /// Indexes of completely filled rows whose sum differs from `rowSums`.
  final List<int> wrongRows;

  /// Indexes of completely filled columns whose sum differs from `colSums`.
  final List<int> wrongCols;

  /// Cells where the board changed a non-zero starting clue.
  final List<GridPoint> givenMismatches;

  /// Whether every cell holds a digit in `1..9`.
  final bool isFilled;

  /// Whether the board is full and satisfies all sums, uniqueness and givens.
  bool get isSolved =>
      isFilled &&
      conflicts.isEmpty &&
      wrongRows.isEmpty &&
      wrongCols.isEmpty &&
      givenMismatches.isEmpty;
}

/// A generated Kakuro-lite puzzle with a proven unique [solution].
class KakuroPuzzle {
  const KakuroPuzzle._(
    this.size,
    this.rowSums,
    this.colSums,
    this.givens,
    this.solution,
    this.attempts,
  );

  /// The board side (`3..5`).
  final int size;

  /// Target sum for each row (`0..size - 1`).
  final List<int> rowSums;

  /// Target sum for each column (`0..size - 1`).
  final List<int> colSums;

  /// Starting board: `0` for empty, `1..9` for a given clue.
  final Grid<int> givens;

  /// The one and only valid completion.
  final Grid<int> solution;

  /// Random boards tried before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Kakuro-lite boards: an `n x n` grid (`3..5`) of digits
/// `1..9` with no repeated digits within any row or column, matching the row
/// and column target sums. This variant has no internal blocked cells and may
/// include given digits; it is not the segmented black-cell Kakuro format.
abstract final class Kakuro {
  /// Smallest allowed board side.
  static const int minSize = 3;

  /// Largest allowed board side.
  static const int maxSize = 5;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static int _minSum(int count) => count * (count + 1) ~/ 2;
  static int _maxSum(int count) => count * (19 - count) ~/ 2;

  static String? _problem(
    int size,
    List<int> rowSums,
    List<int> colSums,
    Grid<int> board,
  ) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (rowSums.length != size) {
      return 'rowSums must have length $size';
    }
    if (colSums.length != size) {
      return 'colSums must have length $size';
    }
    final lo = _minSum(size);
    final hi = _maxSum(size);
    for (final s in rowSums) {
      if (s < lo || s > hi) {
        return 'each row sum for size $size must be $lo..$hi';
      }
    }
    for (final s in colSums) {
      if (s < lo || s > hi) {
        return 'each col sum for size $size must be $lo..$hi';
      }
    }
    if (board.width != size || board.height != size) {
      return 'the board size must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = board[GridPoint(x, y)];
        if (v < 0 || v > 9) return 'cells must hold 0..9';
      }
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) completions of [givens] matching
  /// [rowSums] and [colSums] within [maxNodes] placements. Never throws.
  static SdkResult<KakuroSolveResult> solve({
    required int size,
    required List<int> rowSums,
    required List<int> colSums,
    required Grid<int> givens,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<KakuroSolveResult> bad(String why) =>
        SdkFailure<KakuroSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, rowSums, colSums, givens);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(
      size,
      rowSums,
      colSums,
      givens,
      maxSolutions,
      maxNodes,
    )..run();
    return SdkSuccess(
      KakuroSolveResult._([
        for (final s in search.solutions)
          Grid<int>.generate(size, size, (p) => s[p.y * size + p.x]),
      ], !search.aborted),
    );
  }

  /// Evaluates [board] against [rowSums], [colSums] and [givens]. Never throws.
  static SdkResult<KakuroCheck> check({
    required int size,
    required List<int> rowSums,
    required List<int> colSums,
    required Grid<int> givens,
    required Grid<int> board,
  }) {
    SdkResult<KakuroCheck> bad(String why) =>
        SdkFailure<KakuroCheck>(kind: SdkErrorKind.validation, message: why);
    final gProblem = _problem(size, rowSums, colSums, givens);
    if (gProblem != null) return bad(gProblem);
    if (board.width != size || board.height != size) {
      return bad('the board size must be $size x $size');
    }
    final cells = List<int>.filled(size * size, 0);
    final mismatches = <GridPoint>[];
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final p = GridPoint(x, y);
        final v = board[p];
        if (v < 0 || v > 9) return bad('cells must hold 0..9');
        cells[y * size + x] = v;
        final g = givens[p];
        if (g != 0 && v != g) mismatches.add(p);
      }
    }
    final clash = List<bool>.filled(size * size, false);
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] == 0) continue;
      for (var j = i + 1; j < cells.length; j++) {
        if (cells[j] != cells[i]) continue;
        if (i % size == j % size || i ~/ size == j ~/ size) {
          clash[i] = clash[j] = true;
        }
      }
    }
    final wrongRows = <int>[];
    for (var y = 0; y < size; y++) {
      var full = true;
      var sum = 0;
      for (var x = 0; x < size; x++) {
        final v = cells[y * size + x];
        if (v == 0) {
          full = false;
          break;
        }
        sum += v;
      }
      if (full && sum != rowSums[y]) wrongRows.add(y);
    }
    final wrongCols = <int>[];
    for (var x = 0; x < size; x++) {
      var full = true;
      var sum = 0;
      for (var y = 0; y < size; y++) {
        final v = cells[y * size + x];
        if (v == 0) {
          full = false;
          break;
        }
        sum += v;
      }
      if (full && sum != colSums[x]) wrongCols.add(x);
    }
    return SdkSuccess(
      KakuroCheck._(
        [
          for (var i = 0; i < cells.length; i++)
            if (clash[i]) GridPoint(i % size, i ~/ size),
        ],
        wrongRows,
        wrongCols,
        mismatches,
        !cells.contains(0),
      ),
    );
  }
}

class _Search {
  _Search(
    this.size,
    this.rowSums,
    this.colSums,
    Grid<int> givens,
    this.maxSolutions,
    this.maxNodes,
  ) : cells = Uint8List(size * size),
      rowUsed = Uint16List(size),
      colUsed = Uint16List(size),
      rowCur = Int32List(size),
      colCur = Int32List(size),
      rowRem = Int32List(size)..fillRange(0, size, size),
      colRem = Int32List(size)..fillRange(0, size, size) {
    var totalR = 0;
    var totalC = 0;
    for (var i = 0; i < size; i++) {
      totalR += rowSums[i];
      totalC += colSums[i];
    }
    if (totalR != totalC) {
      invalidStart = true;
      return;
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = givens[GridPoint(x, y)];
        if (v == 0) continue;
        final bit = 1 << v;
        if ((rowUsed[y] & bit) != 0 || (colUsed[x] & bit) != 0) {
          invalidStart = true;
          return;
        }
        cells[y * size + x] = v;
        rowUsed[y] |= bit;
        colUsed[x] |= bit;
        rowCur[y] += v;
        colCur[x] += v;
        rowRem[y]--;
        colRem[x]--;
      }
    }
    for (var i = 0; i < size; i++) {
      if (!_sumFeasible(rowCur[i], rowRem[i], rowSums[i], rowUsed[i]) ||
          !_sumFeasible(colCur[i], colRem[i], colSums[i], colUsed[i])) {
        invalidStart = true;
        return;
      }
    }
  }

  final int size;
  final List<int> rowSums;
  final List<int> colSums;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List cells;
  final Uint16List rowUsed;
  final Uint16List colUsed;
  final Int32List rowCur;
  final Int32List colCur;
  final Int32List rowRem;
  final Int32List colRem;
  final solutions = <Uint8List>[];
  bool invalidStart = false;
  bool aborted = false;
  int _nodes = 0;

  static bool _sumFeasible(int cur, int rem, int target, int usedMask) {
    final need = target - cur;
    if (rem == 0) return need == 0;
    if (need < 1) return false;
    var minPossible = 0;
    var picked = 0;
    for (var d = 1; d <= 9 && picked < rem; d++) {
      if ((usedMask & (1 << d)) == 0) {
        minPossible += d;
        picked++;
      }
    }
    if (picked < rem || need < minPossible) return false;
    var maxPossible = 0;
    picked = 0;
    for (var d = 9; d >= 1 && picked < rem; d--) {
      if ((usedMask & (1 << d)) == 0) {
        maxPossible += d;
        picked++;
      }
    }
    return need <= maxPossible;
  }

  void run() {
    if (!invalidStart) _dfs();
  }

  int _candidateMask(int i) {
    final x = i % size, y = i ~/ size;
    final used = rowUsed[y] | colUsed[x];
    final rr = rowRem[y] - 1;
    final cr = colRem[x] - 1;
    var mask = 0;
    for (var d = 1; d <= 9; d++) {
      final bit = 1 << d;
      if ((used & bit) != 0) continue;
      if (!_sumFeasible(rowCur[y] + d, rr, rowSums[y], rowUsed[y] | bit)) {
        continue;
      }
      if (!_sumFeasible(colCur[x] + d, cr, colSums[x], colUsed[x] | bit)) {
        continue;
      }
      mask |= bit;
    }
    return mask;
  }

  int _bitCount(int m) {
    var n = 0;
    while (m != 0) {
      m &= m - 1;
      n++;
    }
    return n;
  }

  bool _dfs() {
    var bestCell = -1;
    var bestMask = 0;
    var bestCount = 10;
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != 0) continue;
      final mask = _candidateMask(i);
      final count = _bitCount(mask);
      if (count == 0) return false;
      if (count < bestCount) {
        bestCount = count;
        bestMask = mask;
        bestCell = i;
        if (count == 1) break;
      }
    }
    if (bestCell == -1) {
      solutions.add(Uint8List.fromList(cells));
      return solutions.length >= maxSolutions;
    }
    final x = bestCell % size, y = bestCell ~/ size;
    for (var d = 1; d <= 9; d++) {
      final bit = 1 << d;
      if ((bestMask & bit) == 0) continue;
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      cells[bestCell] = d;
      rowUsed[y] |= bit;
      colUsed[x] |= bit;
      rowCur[y] += d;
      colCur[x] += d;
      rowRem[y]--;
      colRem[x]--;
      final stop = _dfs();
      rowUsed[y] &= ~bit;
      colUsed[x] &= ~bit;
      rowCur[y] -= d;
      colCur[x] -= d;
      rowRem[y]++;
      colRem[x]++;
      cells[bestCell] = 0;
      if (stop) return true;
    }
    return false;
  }
}

/// Makes deterministic Kakuro-lite puzzles with one proven solution.
abstract final class KakuroGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [KakuroPuzzle] of [size] (`3..5`) from [seed].
  ///
  /// Builds a valid non-repeating `1..9` board, extracts row/column target
  /// sums, picks minimal givens so [Kakuro.solve] proves a unique solution,
  /// and trims redundant clues. Never throws.
  static SdkResult<KakuroPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 100,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<KakuroPuzzle> bad(String why) =>
        SdkFailure<KakuroPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < Kakuro.minSize || size > Kakuro.maxSize) {
      return bad('board size must be ${Kakuro.minSize}..${Kakuro.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Kakuro.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Kakuro.maxNodesLimit}');
    }

    final random = SeededRandom(seed);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final board = _fillBoard(size, random);
      final rowSums = List<int>.generate(
        size,
        (y) => [
          for (var x = 0; x < size; x++) board[y * size + x],
        ].reduce((a, b) => a + b),
      );
      final colSums = List<int>.generate(
        size,
        (x) => [
          for (var y = 0; y < size; y++) board[y * size + x],
        ].reduce((a, b) => a + b),
      );
      final order = List<int>.generate(size * size, (i) => i);
      _shuffleList(order, random);

      final givenCells = List<int>.filled(size * size, 0);
      var unique = false;
      for (final idx in order) {
        givenCells[idx] = board[idx];
        if (_isUnique(size, rowSums, colSums, givenCells, maxNodesPerCheck)) {
          unique = true;
          break;
        }
      }
      if (!unique) continue;

      for (final idx in order) {
        if (givenCells[idx] == 0) continue;
        final saved = givenCells[idx];
        givenCells[idx] = 0;
        if (!_isUnique(size, rowSums, colSums, givenCells, maxNodesPerCheck)) {
          givenCells[idx] = saved;
        }
      }

      return SdkSuccess(
        KakuroPuzzle._(
          size,
          List.unmodifiable(rowSums),
          List.unmodifiable(colSums),
          Grid<int>.generate(size, size, (p) => givenCells[p.y * size + p.x]),
          Grid<int>.generate(size, size, (p) => board[p.y * size + p.x]),
          attempt,
        ),
      );
    }

    return SdkFailure<KakuroPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static bool _isUnique(
    int size,
    List<int> rowSums,
    List<int> colSums,
    List<int> givenCells,
    int maxNodes,
  ) {
    final givens = Grid<int>.generate(
      size,
      size,
      (p) => givenCells[p.y * size + p.x],
    );
    final res = Kakuro.solve(
      size: size,
      rowSums: rowSums,
      colSums: colSums,
      givens: givens,
      maxSolutions: 2,
      maxNodes: maxNodes,
    );
    if (res is! SdkSuccess<KakuroSolveResult>) return false;
    return res.value.complete && res.value.solutions.length == 1;
  }

  static void _shuffleList<T>(List<T> items, SeededRandom random) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final t = items[i];
      items[i] = items[j];
      items[j] = t;
    }
  }

  static List<int> _fillBoard(int n, SeededRandom random) {
    final g = List<int>.filled(n * n, 0);
    bool fill(int i) {
      if (i == n * n) return true;
      final x = i % n, y = i ~/ n;
      final used = <int>{
        for (var k = 0; k < x; k++) g[y * n + k],
        for (var k = 0; k < y; k++) g[k * n + x],
      };
      final options = [
        for (var d = 1; d <= 9; d++)
          if (!used.contains(d)) d,
      ];
      _shuffleList(options, random);
      for (final d in options) {
        g[i] = d;
        if (fill(i + 1)) return true;
      }
      g[i] = 0;
      return false;
    }

    fill(0);
    return g;
  }
}
