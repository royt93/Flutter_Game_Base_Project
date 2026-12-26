import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// An inequality between two side-adjacent Futoshiki cells: the digit in
/// [greater] must be strictly larger than the digit in [lesser].
class FutoshikiConstraint {
  /// Creates an inequality requiring `board[greater] > board[lesser]`.
  const FutoshikiConstraint(this.greater, this.lesser);

  /// Cell that must hold the larger digit.
  final GridPoint greater;

  /// Cell that must hold the smaller digit.
  final GridPoint lesser;

  @override
  bool operator ==(Object other) =>
      other is FutoshikiConstraint &&
      other.greater == greater &&
      other.lesser == lesser;

  @override
  int get hashCode => Object.hash(greater, lesser);

  @override
  String toString() => 'FutoshikiConstraint($greater > $lesser)';
}

/// The outcome of [Futoshiki.solve].
class FutoshikiSolveResult {
  const FutoshikiSolveResult._(this.solutions, this.complete);

  /// The completed boards found, at most `maxSolutions` of them.
  final List<Grid<int>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's board stands against the Futoshiki rules, from
/// [Futoshiki.check].
class FutoshikiCheck {
  const FutoshikiCheck._(
    this.conflicts,
    this.brokenConstraints,
    this.givenMismatches,
    this.isFilled,
  );

  /// Cells that share a digit with another cell of their row or column.
  final List<GridPoint> conflicts;

  /// Indexes into the constraint list whose cells are both filled and break
  /// `greater > lesser`, ascending.
  final List<int> brokenConstraints;

  /// Cells where the board changed a non-zero starting clue.
  final List<GridPoint> givenMismatches;

  /// Whether every cell has a digit in `1..size`.
  final bool isFilled;

  /// Whether the board is full and satisfies every rule.
  bool get isSolved =>
      isFilled &&
      conflicts.isEmpty &&
      brokenConstraints.isEmpty &&
      givenMismatches.isEmpty;
}

/// A generated Futoshiki puzzle with its proven unique [solution].
class FutoshikiPuzzle {
  const FutoshikiPuzzle._(
    this.size,
    this.givens,
    this.constraints,
    this.solution,
    this.attempts,
  );

  /// The board side (`3..6`).
  final int size;

  /// Starting board: `0` for an empty cell, `1..size` for a given digit.
  final Grid<int> givens;

  /// Inequality rules (`greater > lesser`) between adjacent cells.
  final List<FutoshikiConstraint> constraints;

  /// The one and only valid completion.
  final Grid<int> solution;

  /// Random boards drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Futoshiki boards (a Latin square with adjacent
/// greater-than inequalities).
abstract final class Futoshiki {
  /// Smallest allowed board side.
  static const int minSize = 3;

  /// Largest allowed board side.
  static const int maxSize = 6;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(
    int size,
    Grid<int> board,
    List<FutoshikiConstraint> constraints,
  ) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (board.width != size || board.height != size) {
      return 'the board size must be $size x $size';
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = board[GridPoint(x, y)];
        if (v < 0 || v > size) return 'cells must hold 0..$size';
      }
    }
    final pairs = <(int, int), bool>{};
    for (final c in constraints) {
      if (c.greater.x < 0 ||
          c.greater.y < 0 ||
          c.greater.x >= size ||
          c.greater.y >= size ||
          c.lesser.x < 0 ||
          c.lesser.y < 0 ||
          c.lesser.x >= size ||
          c.lesser.y >= size) {
        return 'constraint $c is outside the $size x $size board';
      }
      final dist =
          (c.greater.x - c.lesser.x).abs() + (c.greater.y - c.lesser.y).abs();
      if (dist != 1) {
        return 'constraint $c cells must be adjacent';
      }
      final a = c.greater.y * size + c.greater.x;
      final b = c.lesser.y * size + c.lesser.x;
      final key = a < b ? (a, b) : (b, a);
      final dir = a < b;
      final prev = pairs[key];
      if (prev != null) {
        if (prev == dir) return 'duplicate constraint $c';
        return 'contradictory constraints on $c';
      }
      pairs[key] = dir;
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) completions of [givens] satisfying
  /// [constraints], trying at most [maxNodes] (1..10,000,000) placements.
  /// Never throws.
  static SdkResult<FutoshikiSolveResult> solve({
    required int size,
    required Grid<int> givens,
    required List<FutoshikiConstraint> constraints,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<FutoshikiSolveResult> bad(String why) =>
        SdkFailure<FutoshikiSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, givens, constraints);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, givens, constraints, maxSolutions, maxNodes)
      ..run();
    return SdkSuccess(
      FutoshikiSolveResult._([
        for (final s in search.solutions)
          Grid<int>.generate(size, size, (p) => s[p.y * size + p.x]),
      ], !search.aborted),
    );
  }

  /// Evaluates [board] against [givens] and [constraints]. Never throws.
  static SdkResult<FutoshikiCheck> check({
    required int size,
    required Grid<int> givens,
    required List<FutoshikiConstraint> constraints,
    required Grid<int> board,
  }) {
    SdkResult<FutoshikiCheck> bad(String why) =>
        SdkFailure<FutoshikiCheck>(kind: SdkErrorKind.validation, message: why);
    final gProblem = _problem(size, givens, constraints);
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
        if (v < 0 || v > size) return bad('cells must hold 0..$size');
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
    final broken = <int>[];
    for (var k = 0; k < constraints.length; k++) {
      final c = constraints[k];
      final hi = cells[c.greater.y * size + c.greater.x];
      final lo = cells[c.lesser.y * size + c.lesser.x];
      if (hi != 0 && lo != 0 && hi <= lo) broken.add(k);
    }
    return SdkSuccess(
      FutoshikiCheck._(
        [
          for (var i = 0; i < cells.length; i++)
            if (clash[i]) GridPoint(i % size, i ~/ size),
        ],
        broken,
        mismatches,
        !cells.contains(0),
      ),
    );
  }
}

class _Search {
  _Search(
    this.size,
    Grid<int> givens,
    List<FutoshikiConstraint> constraints,
    this.maxSolutions,
    this.maxNodes,
  ) : cells = Uint8List(size * size),
      rowUsed = Uint16List(size),
      colUsed = Uint16List(size),
      gtPeers = List<List<int>>.generate(size * size, (_) => []),
      ltPeers = List<List<int>>.generate(size * size, (_) => []) {
    for (final c in constraints) {
      final hi = c.greater.y * size + c.greater.x;
      final lo = c.lesser.y * size + c.lesser.x;
      gtPeers[hi].add(lo);
      ltPeers[lo].add(hi);
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = givens[GridPoint(x, y)];
        if (v == 0) continue;
        final i = y * size + x;
        final bit = 1 << v;
        if ((rowUsed[y] & bit) != 0 || (colUsed[x] & bit) != 0) {
          invalidStart = true;
          return;
        }
        cells[i] = v;
        rowUsed[y] |= bit;
        colUsed[x] |= bit;
      }
    }
    for (final c in constraints) {
      final hi = cells[c.greater.y * size + c.greater.x];
      final lo = cells[c.lesser.y * size + c.lesser.x];
      if (hi != 0 && lo != 0 && hi <= lo) {
        invalidStart = true;
        return;
      }
      if (hi == 1 || lo == size) {
        invalidStart = true;
        return;
      }
    }
  }

  final int size;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List cells;
  final Uint16List rowUsed;
  final Uint16List colUsed;
  final List<List<int>> gtPeers;
  final List<List<int>> ltPeers;
  final solutions = <Uint8List>[];
  bool invalidStart = false;
  bool aborted = false;
  int _nodes = 0;

  void run() {
    if (!invalidStart) _dfs();
  }

  int _candidateMask(int i) {
    final x = i % size, y = i ~/ size;
    final used = rowUsed[y] | colUsed[x];
    var lo = 1;
    var hi = size;
    for (final p in gtPeers[i]) {
      final pv = cells[p];
      final minSelf = pv == 0 ? 2 : pv + 1;
      if (minSelf > lo) lo = minSelf;
    }
    for (final p in ltPeers[i]) {
      final pv = cells[p];
      final maxSelf = pv == 0 ? size - 1 : pv - 1;
      if (maxSelf < hi) hi = maxSelf;
    }
    var mask = 0;
    for (var d = lo; d <= hi; d++) {
      final bit = 1 << d;
      if ((used & bit) == 0) mask |= bit;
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
    var bestCount = size + 1;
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
    for (var d = 1; d <= size; d++) {
      final bit = 1 << d;
      if ((bestMask & bit) == 0) continue;
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      cells[bestCell] = d;
      rowUsed[y] |= bit;
      colUsed[x] |= bit;
      final stop = _dfs();
      rowUsed[y] &= ~bit;
      colUsed[x] &= ~bit;
      cells[bestCell] = 0;
      if (stop) return true;
    }
    return false;
  }
}

/// Makes deterministic Futoshiki puzzles with one proven solution.
abstract final class FutoshikiGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [FutoshikiPuzzle] of [size] (`3..6`) from [seed].
  ///
  /// The puzzle keeps a balanced set of inequality constraints and minimal
  /// given digits, then verifies uniqueness with [Futoshiki.solve]. Bad inputs
  /// return `SdkErrorKind.validation`; running out of [maxAttempts] returns a
  /// retryable `SdkErrorKind.unknown` failure. Never throws.
  static SdkResult<FutoshikiPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 100,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<FutoshikiPuzzle> bad(String why) => SdkFailure<FutoshikiPuzzle>(
      kind: SdkErrorKind.validation,
      message: why,
    );
    if (size < Futoshiki.minSize || size > Futoshiki.maxSize) {
      return bad(
        'board size must be ${Futoshiki.minSize}..${Futoshiki.maxSize}',
      );
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > Futoshiki.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${Futoshiki.maxNodesLimit}');
    }

    final random = SeededRandom(seed);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final square = _latinSquare(size, random);
      final allConstraints = <FutoshikiConstraint>[];
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          if (x + 1 < size) {
            final a = square[y * size + x];
            final b = square[y * size + x + 1];
            allConstraints.add(
              a > b
                  ? FutoshikiConstraint(GridPoint(x, y), GridPoint(x + 1, y))
                  : FutoshikiConstraint(GridPoint(x + 1, y), GridPoint(x, y)),
            );
          }
          if (y + 1 < size) {
            final a = square[y * size + x];
            final b = square[(y + 1) * size + x];
            allConstraints.add(
              a > b
                  ? FutoshikiConstraint(GridPoint(x, y), GridPoint(x, y + 1))
                  : FutoshikiConstraint(GridPoint(x, y + 1), GridPoint(x, y)),
            );
          }
        }
      }
      _shuffleList(allConstraints, random);

      final targetConstraints = (size * 1.8).round().clamp(
        2,
        allConstraints.length,
      );
      final constraints = allConstraints.take(targetConstraints).toList();
      final cellOrder = List<int>.generate(size * size, (i) => i);
      _shuffleList(cellOrder, random);

      final givenCells = List<int>.filled(size * size, 0);
      for (final idx in cellOrder.take(size)) {
        givenCells[idx] = square[idx];
      }

      var unique = _isUnique(size, givenCells, constraints, maxNodesPerCheck);
      // Add remaining constraints first, then givens, until unique.
      var cCursor = targetConstraints;
      while (!unique && cCursor < allConstraints.length) {
        constraints.add(allConstraints[cCursor++]);
        unique = _isUnique(size, givenCells, constraints, maxNodesPerCheck);
      }
      var gCursor = size;
      while (!unique && gCursor < cellOrder.length) {
        final idx = cellOrder[gCursor++];
        givenCells[idx] = square[idx];
        unique = _isUnique(size, givenCells, constraints, maxNodesPerCheck);
      }
      if (!unique) continue;

      // Trim redundant givens while preserving uniqueness for cleaner puzzles.
      for (final idx in cellOrder) {
        if (givenCells[idx] == 0) continue;
        final saved = givenCells[idx];
        givenCells[idx] = 0;
        if (!_isUnique(size, givenCells, constraints, maxNodesPerCheck)) {
          givenCells[idx] = saved;
        }
      }

      return SdkSuccess(
        FutoshikiPuzzle._(
          size,
          Grid<int>.generate(size, size, (p) => givenCells[p.y * size + p.x]),
          List.unmodifiable(constraints),
          Grid<int>.generate(size, size, (p) => square[p.y * size + p.x]),
          attempt,
        ),
      );
    }

    return SdkFailure<FutoshikiPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  static bool _isUnique(
    int size,
    List<int> givenCells,
    List<FutoshikiConstraint> constraints,
    int maxNodes,
  ) {
    final givens = Grid<int>.generate(
      size,
      size,
      (p) => givenCells[p.y * size + p.x],
    );
    final res = Futoshiki.solve(
      size: size,
      givens: givens,
      constraints: constraints,
      maxSolutions: 2,
      maxNodes: maxNodes,
    );
    if (res is! SdkSuccess<FutoshikiSolveResult>) return false;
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

  static List<int> _latinSquare(int n, SeededRandom random) {
    final g = List<int>.filled(n * n, 0);
    bool fill(int i) {
      if (i == n * n) return true;
      final x = i % n, y = i ~/ n;
      final used = <int>{
        for (var k = 0; k < x; k++) g[y * n + k],
        for (var k = 0; k < y; k++) g[k * n + x],
      };
      final options = [
        for (var d = 1; d <= n; d++)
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
