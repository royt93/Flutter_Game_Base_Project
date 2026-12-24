import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The rule a [KenKenCage] puts on its cells.
enum KenKenOperation {
  /// One cell that holds exactly [KenKenCage.target].
  given,

  /// The cells add up to the target (2 to 8 cells).
  add,

  /// The larger cell minus the smaller equals the target (exactly 2 cells).
  subtract,

  /// The cells multiply to the target (2 to 8 cells).
  multiply,

  /// The larger cell divided by the smaller equals the target, with no
  /// remainder (exactly 2 cells).
  divide,
}

/// A group of touching cells of a KenKen board and the rule they must satisfy.
/// The board is checked when it is used (see [KenKen.solve]), not here.
class KenKenCage {
  /// Creates a cage.
  const KenKenCage({
    required this.cells,
    required this.operation,
    required this.target,
  });

  /// The cells, as `GridPoint(column, row)`.
  final List<GridPoint> cells;

  /// What the cells must do.
  final KenKenOperation operation;

  /// The number the rule must produce.
  final int target;

  /// Whether [values] (one per cell, in [cells] order) satisfy the rule.
  bool _holds(List<int> values) {
    switch (operation) {
      case KenKenOperation.given:
        return values.single == target;
      case KenKenOperation.add:
        var sum = 0;
        for (final v in values) {
          sum += v;
        }
        return sum == target;
      case KenKenOperation.multiply:
        var product = 1;
        for (final v in values) {
          product *= v;
        }
        return product == target;
      case KenKenOperation.subtract:
        return (values[0] - values[1]).abs() == target;
      case KenKenOperation.divide:
        final hi = values[0] > values[1] ? values[0] : values[1];
        final lo = values[0] > values[1] ? values[1] : values[0];
        return hi % lo == 0 && hi ~/ lo == target;
    }
  }
}

/// The outcome of [KenKen.solve].
class KenKenSolveResult {
  const KenKenSolveResult._(this.solutions, this.complete);

  /// The completed boards found, at most `maxSolutions` of them.
  final List<Grid<int>> solutions;

  /// Whether the search reached a verdict: `true` when it ran out of
  /// possibilities or stopped on finding `maxSolutions`, `false` when it hit
  /// `maxNodes` first (so [solutions] is only a lower bound).
  final bool complete;
}

/// How a player's board stands against the rules, from [KenKen.check].
class KenKenCheck {
  const KenKenCheck._(this.conflicts, this.brokenCages, this.isFilled);

  /// Cells that share a digit with another cell of their row or column, each
  /// once, in reading order.
  final List<GridPoint> conflicts;

  /// Indexes (into the cage list) of cages that are completely filled in and
  /// break their rule, ascending. A cage with an empty cell is not judged yet.
  final List<int> brokenCages;

  /// Whether every cell has a digit.
  final bool isFilled;

  /// Whether the board is complete and breaks nothing.
  bool get isSolved => isFilled && conflicts.isEmpty && brokenCages.isEmpty;
}

/// A generated KenKen: the [cages], the [solution] that is the only one, and
/// how many random boards were drawn before this one was accepted.
class KenKenPuzzle {
  const KenKenPuzzle._(this.size, this.cages, this.solution, this.attempts);

  /// The board side, 3..6.
  final int size;

  /// The cages, which together cover the board once.
  final List<KenKenCage> cages;

  /// The one and only solution.
  final Grid<int> solution;

  /// Boards drawn up to and including this one (1 when the first was unique).
  final int attempts;
}

/// Solving and checking KenKen boards (a Latin square with arithmetic cages).
///
/// A board of side `n` (3..6) holds digits 1..n, each once per row and column.
/// The cages split it into groups of touching cells that each carry a rule. A
/// cage list is valid when it covers every cell exactly once, each cage is
/// connected through shared sides, and its operation, cell count and target fit
/// together: `given` is one cell with a target of 1..n, `add` and `multiply` are
/// 2 to 8 cells with a target of 1..100000, `subtract` is two cells with a target
/// of 1..n-1 and `divide` is two cells with a target of 2..n. Anything else is
/// a `validation` failure. A valid list may still have no solution or several.
abstract final class KenKen {
  /// Smallest and largest board side.
  static const int minSize = 3;
  static const int maxSize = 6;

  /// Most cells in an `add` or `multiply` cage.
  static const int maxCageCells = 8;

  /// Largest target of an `add` or `multiply` cage.
  static const int maxTarget = 100000;

  /// Most solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Largest search budget accepted.
  static const int maxNodesLimit = 10000000;

  static String? _problem(int size, List<KenKenCage> cages) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    final owner = List<int>.filled(size * size, -1);
    for (var i = 0; i < cages.length; i++) {
      final cage = cages[i];
      final n = cage.cells.length;
      switch (cage.operation) {
        case KenKenOperation.given:
          if (n != 1) return 'a given cage must have exactly one cell';
          if (cage.target < 1 || cage.target > size) {
            return 'a given target must be 1..$size';
          }
        case KenKenOperation.subtract:
          if (n != 2) return 'a subtract cage needs exactly two cells';
          if (cage.target < 1 || cage.target > size - 1) {
            return 'a subtract target must be 1..${size - 1}';
          }
        case KenKenOperation.divide:
          if (n != 2) return 'a divide cage needs exactly two cells';
          if (cage.target < 2 || cage.target > size) {
            return 'a divide target must be 2..$size';
          }
        case KenKenOperation.add:
        case KenKenOperation.multiply:
          if (n < 2 || n > maxCageCells) {
            return 'an ${cage.operation.name} cage needs 2..$maxCageCells cells';
          }
          if (cage.target < 1 || cage.target > maxTarget) {
            return 'an ${cage.operation.name} target must be 1..$maxTarget';
          }
      }
      final inCage = <int>{};
      for (final p in cage.cells) {
        if (p.x < 0 || p.y < 0 || p.x >= size || p.y >= size) {
          return '$p is outside the $size x $size board';
        }
        final c = p.y * size + p.x;
        if (!inCage.add(c)) return '$p appears twice in one cage';
        if (owner[c] != -1) return '$p belongs to more than one cage';
        owner[c] = i;
      }
      // Connected through shared sides: flood from the first cell.
      final seen = <int>{inCage.first};
      final pending = [inCage.first];
      while (pending.isNotEmpty) {
        final c = pending.removeLast();
        final x = c % size, y = c ~/ size;
        for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
          final nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= size || ny >= size) continue;
          final next = ny * size + nx;
          if (inCage.contains(next) && seen.add(next)) pending.add(next);
        }
      }
      if (seen.length != inCage.length) {
        return 'the cells of a cage must be connected through shared sides';
      }
    }
    if (owner.contains(-1)) return 'the cages must cover every cell';
    return null;
  }

  /// Looks for up to [maxSolutions] (1..100) completions of the board described
  /// by [cages], trying at most [maxNodes] (1..10,000,000) digits in total so a
  /// hard board cannot hang the caller. See [KenKenSolveResult.complete] for
  /// what to conclude when the budget ran out.
  static SdkResult<KenKenSolveResult> solve({
    required int size,
    required List<KenKenCage> cages,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<KenKenSolveResult> bad(String why) =>
        SdkFailure<KenKenSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, cages);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(size, cages, maxSolutions, maxNodes)..run();
    return SdkSuccess(
      KenKenSolveResult._([
        for (final s in search.solutions)
          Grid<int>.generate(size, size, (p) => s[p.y * size + p.x]),
      ], !search.aborted),
    );
  }

  /// Compares a player's [board] with the rules. Empty cells are `0`; digits
  /// must be 0..size and the board `size` x `size`. A cage is judged only once
  /// all its cells are filled.
  static SdkResult<KenKenCheck> check({
    required int size,
    required List<KenKenCage> cages,
    required Grid<int> board,
  }) {
    SdkResult<KenKenCheck> bad(String why) =>
        SdkFailure<KenKenCheck>(kind: SdkErrorKind.validation, message: why);
    final problem = _problem(size, cages);
    if (problem != null) return bad(problem);
    if (board.width != size || board.height != size) {
      return bad('the board size must be $size x $size');
    }
    final cells = List<int>.filled(size * size, 0);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = board[GridPoint(x, y)];
        if (v < 0 || v > size) return bad('cells must hold 0..$size');
        cells[y * size + x] = v;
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
    for (var k = 0; k < cages.length; k++) {
      final values = [for (final p in cages[k].cells) cells[p.y * size + p.x]];
      if (values.contains(0)) continue;
      if (!cages[k]._holds(values)) broken.add(k);
    }
    return SdkSuccess(
      KenKenCheck._(
        [
          for (var i = 0; i < cells.length; i++)
            if (clash[i]) GridPoint(i % size, i ~/ size),
        ],
        broken,
        !cells.contains(0),
      ),
    );
  }
}

// Depth-first search in reading order. A cage is judged at the moment its last
// cell (the highest index) is filled; every digit tried counts as a node.
class _Search {
  _Search(this.size, this.cages, this.maxSolutions, this.maxNodes)
    : cageOf = Int32List(size * size),
      lastCell = List<int>.filled(cages.length, 0),
      cells = Uint8List(size * size) {
    for (var k = 0; k < cages.length; k++) {
      for (final p in cages[k].cells) {
        final c = p.y * size + p.x;
        cageOf[c] = k;
        if (c > lastCell[k]) lastCell[k] = c;
      }
    }
  }

  final int size;
  final List<KenKenCage> cages;
  final int maxSolutions;
  final int maxNodes;
  final Int32List cageOf;
  final List<int> lastCell;
  final Uint8List cells;
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;

  void run() => _dfs(0);

  // Returns true to stop the whole search.
  bool _dfs(int i) {
    if (i == cells.length) {
      solutions.add(Uint8List.fromList(cells));
      return solutions.length >= maxSolutions;
    }
    final x = i % size, y = i ~/ size;
    var used = 0;
    for (var k = 0; k < x; k++) {
      used |= 1 << cells[y * size + k];
    }
    for (var k = 0; k < y; k++) {
      used |= 1 << cells[k * size + x];
    }
    final k = cageOf[i];
    for (var d = 1; d <= size; d++) {
      if (used & (1 << d) != 0) continue;
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      cells[i] = d;
      if (lastCell[k] == i &&
          !cages[k]._holds([
            for (final p in cages[k].cells) cells[p.y * size + p.x],
          ])) {
        continue;
      }
      if (_dfs(i + 1)) return true;
    }
    return false;
  }
}

/// Makes KenKen puzzles that have exactly one solution, from a seed.
///
/// Each attempt draws a random Latin square, splits the board into random
/// cages of one to three cells (a one-cell cage is a `given`; a two-cell cage
/// may use any operation the digits allow; a three-cell cage adds or
/// multiplies) and keeps the board only if [KenKen.solve] proves it has a single
/// solution. The same arguments give the same puzzle.
abstract final class KenKenGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Makes a puzzle of the given [size] (3..6). [maxAttempts] (1..1000) is how
  /// many random boards to try and [maxNodesPerCheck] (1..10,000,000) the search
  /// budget for proving each one unique; a check that runs out counts as not
  /// unique. Bad arguments are `validation` failures; running out of attempts is
  /// a retryable failure of another kind (try another seed or more attempts).
  /// Never throws.
  static SdkResult<KenKenPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 100,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<KenKenPuzzle> bad(String why) =>
        SdkFailure<KenKenPuzzle>(kind: SdkErrorKind.validation, message: why);
    if (size < KenKen.minSize || size > KenKen.maxSize) {
      return bad('board size must be ${KenKen.minSize}..${KenKen.maxSize}');
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 || maxNodesPerCheck > KenKen.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${KenKen.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final square = _latinSquare(size, random);
      final cages = _cages(size, square, random);
      final r =
          (KenKen.solve(
                    size: size,
                    cages: cages,
                    maxSolutions: 2,
                    maxNodes: maxNodesPerCheck,
                  )
                  as SdkSuccess<KenKenSolveResult>)
              .value;
      if (r.complete && r.solutions.length == 1) {
        return SdkSuccess(
          KenKenPuzzle._(
            size,
            List.unmodifiable(cages),
            Grid<int>.generate(size, size, (p) => square[p.y * size + p.x]),
            attempt,
          ),
        );
      }
    }
    return SdkFailure<KenKenPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }

  // Fisher-Yates from the end; the draw order is part of the seeded behaviour.
  static void _shuffle(List<int> items, SeededRandom random) {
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
      _shuffle(options, random);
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

  static List<KenKenCage> _cages(int n, List<int> square, SeededRandom random) {
    final owner = List<int>.filled(n * n, -1);
    final groups = <List<int>>[];
    final order = List<int>.generate(n * n, (i) => i);
    _shuffle(order, random);
    for (final start in order) {
      if (owner[start] != -1) continue;
      final t = random.nextInt(10);
      final size = t < 1
          ? 1
          : t < 6
          ? 2
          : 3;
      final cells = [start];
      owner[start] = groups.length;
      while (cells.length < size) {
        final candidates = <int>{};
        for (final c in cells) {
          final x = c % n, y = c ~/ n;
          for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
            final nx = x + dx, ny = y + dy;
            if (nx >= 0 && ny >= 0 && nx < n && ny < n) {
              if (owner[ny * n + nx] == -1) candidates.add(ny * n + nx);
            }
          }
        }
        if (candidates.isEmpty) break;
        final sorted = candidates.toList()..sort();
        final next = sorted[random.nextInt(sorted.length)];
        cells.add(next);
        owner[next] = groups.length;
      }
      groups.add(cells);
    }
    return [
      for (final cells in groups)
        () {
          final values = [for (final c in cells) square[c]];
          final points = [for (final c in cells) GridPoint(c % n, c ~/ n)];
          if (cells.length == 1) {
            return KenKenCage(
              cells: points,
              operation: KenKenOperation.given,
              target: values.single,
            );
          }
          final options = [KenKenOperation.add, KenKenOperation.multiply];
          if (cells.length == 2) {
            options.add(KenKenOperation.subtract);
            final hi = values[0] > values[1] ? values[0] : values[1];
            final lo = values[0] > values[1] ? values[1] : values[0];
            if (hi % lo == 0 && hi != lo) options.add(KenKenOperation.divide);
          }
          final op = options[random.nextInt(options.length)];
          final target = switch (op) {
            KenKenOperation.add => values.reduce((a, b) => a + b),
            KenKenOperation.multiply => values.reduce((a, b) => a * b),
            KenKenOperation.subtract => (values[0] - values[1]).abs(),
            _ =>
              (values[0] > values[1] ? values[0] : values[1]) ~/
                  (values[0] > values[1] ? values[1] : values[0]),
          };
          return KenKenCage(cells: points, operation: op, target: target);
        }(),
    ];
  }
}
