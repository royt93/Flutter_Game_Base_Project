import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';
import 'seeded_random.dart';

/// The outcome of [TentsAndTrees.solve].
class TentsAndTreesSolveResult {
  const TentsAndTreesSolveResult._(this.solutions, this.complete);

  /// The tent placements found (`true` = a tent), at most `maxSolutions`.
  final List<Grid<bool>> solutions;

  /// Whether the search finished within its budget (`true`) or hit `maxNodes`
  /// first (`false`).
  final bool complete;
}

/// How a player's tents stand against the rules, from [TentsAndTrees.check].
class TentsAndTreesCheck {
  const TentsAndTreesCheck._(
    this.touching,
    this.wrongRows,
    this.wrongColumns,
    this.unmatchedTrees,
    this.unmatchedTents,
  );

  /// Tents that touch another tent by a side or a corner.
  final List<GridPoint> touching;

  /// Row indexes (`0..size-1`) whose tent count differs from the row number.
  final List<int> wrongRows;

  /// Column indexes (`0..size-1`) whose tent count differs from the column
  /// number.
  final List<int> wrongColumns;

  /// Trees left without a tent when tents are paired to side-adjacent trees as
  /// well as possible.
  final List<GridPoint> unmatchedTrees;

  /// Tents left without a tree in that same pairing.
  final List<GridPoint> unmatchedTents;

  /// Whether the placement satisfies every rule.
  bool get isSolved =>
      touching.isEmpty &&
      wrongRows.isEmpty &&
      wrongColumns.isEmpty &&
      unmatchedTrees.isEmpty;
}

/// A generated Tents and Trees puzzle with its proven unique [solution].
class TentsAndTreesPuzzle {
  const TentsAndTreesPuzzle._(
    this.size,
    this.trees,
    this.rowCounts,
    this.columnCounts,
    this.solution,
    this.attempts,
  );

  /// The board side (`4..7`).
  final int size;

  /// Tree cells.
  final Grid<bool> trees;

  /// Tents wanted in each row.
  final List<int> rowCounts;

  /// Tents wanted in each column.
  final List<int> columnCounts;

  /// The one and only valid placement (`true` = a tent).
  final Grid<bool> solution;

  /// Random layouts drawn before this unique puzzle was accepted.
  final int attempts;
}

/// Solving and checking Tents and Trees boards: put one tent beside every tree
/// (by a side, never a corner), so tents and trees pair off one to one. No two
/// tents touch, even at a corner, and each row and column holds the stated
/// number of tents.
abstract final class TentsAndTrees {
  /// Smallest allowed board side.
  static const int minSize = 4;

  /// Largest allowed board side.
  static const int maxSize = 7;

  /// Maximum solutions [solve] may be asked for.
  static const int maxSolutionsLimit = 100;

  /// Maximum search nodes [solve] accepts.
  static const int maxNodesLimit = 10000000;

  static String? _problem(
    int size,
    Grid<bool> trees,
    List<int> rows,
    List<int> columns,
  ) {
    if (size < minSize || size > maxSize) {
      return 'board size must be $minSize..$maxSize';
    }
    if (trees.width != size || trees.height != size) {
      return 'the tree grid size must be $size x $size';
    }
    if (rows.length != size || columns.length != size) {
      return 'row and column counts need $size entries each';
    }
    if (rows.any((c) => c < 0 || c > size) ||
        columns.any((c) => c < 0 || c > size)) {
      return 'counts must be 0..$size';
    }
    var count = 0;
    for (var i = 0; i < size * size; i++) {
      if (trees[GridPoint(i % size, i ~/ size)]) count++;
    }
    if (rows.fold<int>(0, (a, b) => a + b) != count ||
        columns.fold<int>(0, (a, b) => a + b) != count) {
      return 'row and column counts must each add up to the $count trees';
    }
    return null;
  }

  /// Finds up to [maxSolutions] (1..100) tent placements, trying at most
  /// [maxNodes] (1..10,000,000) decisions. Never throws.
  static SdkResult<TentsAndTreesSolveResult> solve({
    required int size,
    required Grid<bool> trees,
    required List<int> rowCounts,
    required List<int> columnCounts,
    int maxSolutions = 2,
    int maxNodes = 200000,
  }) {
    SdkResult<TentsAndTreesSolveResult> bad(String why) =>
        SdkFailure<TentsAndTreesSolveResult>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, trees, rowCounts, columnCounts);
    if (problem != null) return bad(problem);
    if (maxSolutions < 1 || maxSolutions > maxSolutionsLimit) {
      return bad('maxSolutions must be 1..$maxSolutionsLimit');
    }
    if (maxNodes < 1 || maxNodes > maxNodesLimit) {
      return bad('maxNodes must be 1..$maxNodesLimit');
    }
    final search = _Search(
      size,
      trees,
      rowCounts,
      columnCounts,
      maxSolutions,
      maxNodes,
    )..dfs(0);
    return SdkSuccess(
      TentsAndTreesSolveResult._([
        for (final s in search.solutions)
          Grid<bool>.generate(size, size, (p) => s[p.y * size + p.x] == 1),
      ], !search.aborted),
    );
  }

  /// Evaluates [tents] against the board. A tent on a tree is a validation
  /// failure. Never throws.
  static SdkResult<TentsAndTreesCheck> check({
    required int size,
    required Grid<bool> trees,
    required List<int> rowCounts,
    required List<int> columnCounts,
    required Grid<bool> tents,
  }) {
    SdkResult<TentsAndTreesCheck> bad(String why) =>
        SdkFailure<TentsAndTreesCheck>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    final problem = _problem(size, trees, rowCounts, columnCounts);
    if (problem != null) return bad(problem);
    if (tents.width != size || tents.height != size) {
      return bad('the tent grid size must be $size x $size');
    }
    final n = size * size;
    final tree = [
      for (var i = 0; i < n; i++) trees[GridPoint(i % size, i ~/ size)],
    ];
    final tent = [
      for (var i = 0; i < n; i++) tents[GridPoint(i % size, i ~/ size)],
    ];
    for (var i = 0; i < n; i++) {
      if (tent[i] && tree[i]) return bad('a tent cannot stand on a tree');
    }
    final touching = <GridPoint>[];
    for (var i = 0; i < n; i++) {
      if (!tent[i]) continue;
      final x = i % size, y = i ~/ size;
      var clash = false;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx, ny = y + dy;
          if ((dx == 0 && dy == 0) ||
              nx < 0 ||
              ny < 0 ||
              nx >= size ||
              ny >= size) {
            continue;
          }
          if (tent[ny * size + nx]) clash = true;
        }
      }
      if (clash) touching.add(GridPoint(x, y));
    }
    final wrongRows = [
      for (var y = 0; y < size; y++)
        if ([
              for (var x = 0; x < size; x++)
                if (tent[y * size + x]) 1,
            ].length !=
            rowCounts[y])
          y,
    ];
    final wrongCols = [
      for (var x = 0; x < size; x++)
        if ([
              for (var y = 0; y < size; y++)
                if (tent[y * size + x]) 1,
            ].length !=
            columnCounts[x])
          x,
    ];
    // Pair tents with side-adjacent trees (Kuhn's augmenting paths).
    final tentIds = [
      for (var i = 0; i < n; i++)
        if (tent[i]) i,
    ];
    final treeOwner = <int, int>{};
    List<int> beside(int c) => [
      if (c % size > 0 && tree[c - 1]) c - 1,
      if (c % size < size - 1 && tree[c + 1]) c + 1,
      if (c ~/ size > 0 && tree[c - size]) c - size,
      if (c ~/ size < size - 1 && tree[c + size]) c + size,
    ];
    bool augment(int t, Set<int> seen) {
      for (final r in beside(t)) {
        if (!seen.add(r)) continue;
        final owner = treeOwner[r];
        if (owner == null || augment(owner, seen)) {
          treeOwner[r] = t;
          return true;
        }
      }
      return false;
    }

    final matchedTents = <int>{};
    for (final t in tentIds) {
      if (augment(t, <int>{})) matchedTents.add(t);
    }
    GridPoint at(int i) => GridPoint(i % size, i ~/ size);
    return SdkSuccess(
      TentsAndTreesCheck._(
        touching,
        wrongRows,
        wrongCols,
        [
          for (var i = 0; i < n; i++)
            if (tree[i] && !treeOwner.containsKey(i)) at(i),
        ],
        [
          for (final t in tentIds)
            if (!treeOwner.values.contains(t)) at(t),
        ],
      ),
    );
  }
}

class _Search {
  _Search(
    this.size,
    Grid<bool> treeGrid,
    List<int> rows,
    List<int> columns,
    this.maxSolutions,
    this.maxNodes,
  ) : n = size * size,
      tree = Uint8List(size * size),
      rowTarget = List<int>.of(rows),
      colTarget = List<int>.of(columns),
      rowHave = Uint8List(size),
      colHave = Uint8List(size),
      tent = Uint8List(size * size),
      canHold = Uint8List(size * size) {
    for (var i = 0; i < n; i++) {
      tree[i] = treeGrid[GridPoint(i % size, i ~/ size)] ? 1 : 0;
    }
    for (var i = 0; i < n; i++) {
      if (tree[i] == 1) continue;
      final x = i % size, y = i ~/ size;
      if ((x > 0 && tree[i - 1] == 1) ||
          (x < size - 1 && tree[i + 1] == 1) ||
          (y > 0 && tree[i - size] == 1) ||
          (y < size - 1 && tree[i + size] == 1)) {
        canHold[i] = 1;
      }
    }
  }

  final int size;
  final int n;
  final int maxSolutions;
  final int maxNodes;
  final Uint8List tree;
  final List<int> rowTarget;
  final List<int> colTarget;
  final Uint8List rowHave;
  final Uint8List colHave;
  final Uint8List tent;

  /// 1 for a cell that is not a tree and touches a tree by a side.
  final Uint8List canHold;
  final solutions = <Uint8List>[];
  bool aborted = false;
  int _nodes = 0;

  /// Cells in the rest of row [y] from [fromX] on (inclusive) that can still
  /// hold a tent.
  int _roomInRow(int y, int fromX) {
    var room = 0;
    for (var x = fromX; x < size; x++) {
      room += canHold[y * size + x];
    }
    return room;
  }

  int _roomInColumn(int x, int fromY) {
    var room = 0;
    for (var y = fromY; y < size; y++) {
      room += canHold[y * size + x];
    }
    return room;
  }

  bool _touchesEarlier(int x, int y) {
    bool at(int a, int b) =>
        a >= 0 && b >= 0 && a < size && tent[b * size + a] == 1;
    return at(x - 1, y - 1) || at(x, y - 1) || at(x + 1, y - 1) || at(x - 1, y);
  }

  /// A perfect pairing between tents and side-adjacent trees exists.
  bool _paired() {
    final tents = [
      for (var i = 0; i < n; i++)
        if (tent[i] == 1) i,
    ];
    final owner = <int, int>{};
    bool augment(int t, Set<int> seen) {
      final x = t % size, y = t ~/ size;
      for (final r in [
        if (x > 0) t - 1,
        if (x < size - 1) t + 1,
        if (y > 0) t - size,
        if (y < size - 1) t + size,
      ]) {
        if (tree[r] == 0 || !seen.add(r)) continue;
        final other = owner[r];
        if (other == null || augment(other, seen)) {
          owner[r] = t;
          return true;
        }
      }
      return false;
    }

    for (final t in tents) {
      if (!augment(t, <int>{})) return false;
    }
    return true;
  }

  /// Returns `true` to stop the whole search.
  bool dfs(int i) {
    if (i == n) {
      // Row limits and _reachable make every row and column count exact: each
      // column reaches its total, and the totals add up to the tent count.
      if (!_paired()) return false;
      solutions.add(Uint8List.fromList(tent));
      return solutions.length >= maxSolutions;
    }
    final x = i % size, y = i ~/ size;
    if (canHold[i] == 1 &&
        rowHave[y] < rowTarget[y] &&
        !_touchesEarlier(x, y)) {
      if (++_nodes > maxNodes) {
        aborted = true;
        return true;
      }
      tent[i] = 1;
      rowHave[y]++;
      colHave[x]++;
      final stop = _reachable(x, y) && dfs(i + 1);
      tent[i] = 0;
      rowHave[y]--;
      colHave[x]--;
      if (stop) return true;
    }
    if (++_nodes > maxNodes) {
      aborted = true;
      return true;
    }
    return _reachable(x, y) && dfs(i + 1);
  }

  /// After deciding cell (x, y): its row and column can still reach their
  /// totals with the cells that remain after it.
  bool _reachable(int x, int y) {
    if (rowHave[y] + _roomInRow(y, x + 1) < rowTarget[y]) return false;
    if (colHave[x] + _roomInColumn(x, y + 1) < colTarget[x]) return false;
    return true;
  }
}

/// Makes deterministic Tents and Trees puzzles with one proven solution.
abstract final class TentsAndTreesGenerator {
  /// Most attempts [generate] accepts.
  static const int maxAttemptsLimit = 1000;

  /// Generates a [TentsAndTreesPuzzle] of [size] (`4..7`) from [seed].
  ///
  /// It places random tents that do not touch, gives each one a tree on a free
  /// side-adjacent cell, counts tents per row and column, and keeps the layout
  /// only when [TentsAndTrees.solve] proves one placement fits. Bad inputs
  /// return `SdkErrorKind.validation`; running out of [maxAttempts] returns a
  /// retryable `SdkErrorKind.unknown` failure. Never throws.
  static SdkResult<TentsAndTreesPuzzle> generate({
    required int size,
    required int seed,
    int maxAttempts = 200,
    int maxNodesPerCheck = 200000,
  }) {
    SdkResult<TentsAndTreesPuzzle> bad(String why) =>
        SdkFailure<TentsAndTreesPuzzle>(
          kind: SdkErrorKind.validation,
          message: why,
        );
    if (size < TentsAndTrees.minSize || size > TentsAndTrees.maxSize) {
      return bad(
        'board size must be ${TentsAndTrees.minSize}..${TentsAndTrees.maxSize}',
      );
    }
    if (maxAttempts < 1 || maxAttempts > maxAttemptsLimit) {
      return bad('maxAttempts must be 1..$maxAttemptsLimit');
    }
    if (maxNodesPerCheck < 1 ||
        maxNodesPerCheck > TentsAndTrees.maxNodesLimit) {
      return bad('maxNodesPerCheck must be 1..${TentsAndTrees.maxNodesLimit}');
    }
    final random = SeededRandom(seed);
    final n = size * size;
    final wanted = (n * 0.22).round().clamp(2, n);
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final tent = List<bool>.filled(n, false);
      final tree = List<bool>.filled(n, false);
      final order = List<int>.generate(n, (i) => i);
      for (var i = n - 1; i > 0; i--) {
        final j = random.nextInt(i + 1);
        final t = order[i];
        order[i] = order[j];
        order[j] = t;
      }
      var placed = 0;
      for (final c in order) {
        if (placed >= wanted) break;
        if (tent[c] || tree[c]) continue;
        final x = c % size, y = c ~/ size;
        var touches = false;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx, ny = y + dy;
            if (nx >= 0 && ny >= 0 && nx < size && ny < size) {
              if (tent[ny * size + nx]) touches = true;
            }
          }
        }
        if (touches) continue;
        final homes = [
          for (final j in [
            if (x > 0) c - 1,
            if (x < size - 1) c + 1,
            if (y > 0) c - size,
            if (y < size - 1) c + size,
          ])
            if (!tent[j] && !tree[j]) j,
        ];
        if (homes.isEmpty) continue;
        tent[c] = true;
        tree[homes[random.nextInt(homes.length)]] = true;
        placed++;
      }
      if (placed < 2) continue;
      final rows = [
        for (var y = 0; y < size; y++)
          [
            for (var x = 0; x < size; x++) tent[y * size + x] ? 1 : 0,
          ].fold<int>(0, (a, b) => a + b),
      ];
      final cols = [
        for (var x = 0; x < size; x++)
          [
            for (var y = 0; y < size; y++) tent[y * size + x] ? 1 : 0,
          ].fold<int>(0, (a, b) => a + b),
      ];
      final treeGrid = Grid<bool>.generate(
        size,
        size,
        (p) => tree[p.y * size + p.x],
      );
      final res = TentsAndTrees.solve(
        size: size,
        trees: treeGrid,
        rowCounts: rows,
        columnCounts: cols,
        maxSolutions: 2,
        maxNodes: maxNodesPerCheck,
      );
      if (res is! SdkSuccess<TentsAndTreesSolveResult>) continue;
      if (!res.value.complete || res.value.solutions.length != 1) continue;
      return SdkSuccess(
        TentsAndTreesPuzzle._(
          size,
          treeGrid,
          List.unmodifiable(rows),
          List.unmodifiable(cols),
          Grid<bool>.generate(size, size, (p) => tent[p.y * size + p.x]),
          attempt,
        ),
      );
    }
    return SdkFailure<TentsAndTreesPuzzle>(
      kind: SdkErrorKind.unknown,
      retryable: true,
      message:
          'no board with a single solution in $maxAttempts attempts; try '
          'another seed or more attempts',
    );
  }
}
