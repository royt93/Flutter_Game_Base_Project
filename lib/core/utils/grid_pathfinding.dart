import 'dart:collection';
import 'dart:typed_data';

import 'sdk_result.dart';

/// A cell position on a [Grid]: column [x] (0 is the left edge) and row [y]
/// (0 is the top edge). Two points with the same coordinates are equal.
class GridPoint {
  const GridPoint(this.x, this.y);

  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is GridPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// A fixed-size rectangular board of cells holding a value of type [T] each
/// (a tile kind, a terrain type, a plain walkable flag). Pure Dart: no Flutter
/// import. The size cannot change after creation; the cells can.
///
/// Create one with [Grid.generate], [Grid.filled] or [Grid.fromRows]. All three
/// throw [ArgumentError] for a width or height below 1, or for more than
/// [maxCells] cells in total, so a bad size from a config file fails at the
/// call that built the grid instead of exhausting memory later.
class Grid<T> {
  /// Builds a grid of [width] x [height] cells, asking [build] for each cell's
  /// value (cells are asked in row order, left to right, top to bottom).
  Grid.generate(int width, int height, T Function(GridPoint point) build)
    : this._(width, height, _buildCells<T>(width, height, build));

  /// A grid where every cell starts as [value].
  Grid.filled(int width, int height, T value)
    : this._(width, height, _buildCells<T>(width, height, (_) => value));

  /// A grid from [rows] (each inner list is one row). Every row must have the
  /// same length and there must be at least one row and one column, otherwise
  /// [ArgumentError].
  factory Grid.fromRows(List<List<T>> rows) {
    if (rows.isEmpty || rows.first.isEmpty) {
      throw ArgumentError.value(rows, 'rows', 'must have at least one cell');
    }
    final width = rows.first.length;
    for (final row in rows) {
      if (row.length != width) {
        throw ArgumentError.value(
          rows,
          'rows',
          'every row must have the same length ($width)',
        );
      }
    }
    return Grid.generate(width, rows.length, (p) => rows[p.y][p.x]);
  }

  Grid._(this.width, this.height, this._cells);

  /// The largest allowed number of cells (width times height).
  static const int maxCells = 4000000;

  final int width;
  final int height;
  final List<T> _cells;

  static List<E> _buildCells<E>(
    int width,
    int height,
    E Function(GridPoint point) build,
  ) {
    if (width < 1) {
      throw ArgumentError.value(width, 'width', 'must be >= 1');
    }
    if (height < 1) {
      throw ArgumentError.value(height, 'height', 'must be >= 1');
    }
    if (width > maxCells ~/ height) {
      throw ArgumentError.value(
        '$width x $height',
        'size',
        'must have at most $maxCells cells',
      );
    }
    return List<E>.generate(
      width * height,
      (i) => build(GridPoint(i % width, i ~/ width)),
      growable: false,
    );
  }

  /// Whether [point] is inside the grid.
  bool contains(GridPoint point) =>
      point.x >= 0 && point.x < width && point.y >= 0 && point.y < height;

  /// The value at [point]. Throws [RangeError] when [point] is outside.
  T operator [](GridPoint point) => _cells[_indexOf(point)];

  /// Sets the value at [point]. Throws [RangeError] when [point] is outside.
  void operator []=(GridPoint point, T value) {
    _cells[_indexOf(point)] = value;
  }

  int _indexOf(GridPoint point) {
    if (!contains(point)) {
      throw RangeError('$point is outside a $width x $height grid');
    }
    return point.y * width + point.x;
  }
}

/// Which moves a path may use: [four] is up, right, down and left; [eight]
/// adds the four diagonals. A diagonal move is only allowed when both cells it
/// passes between are walkable, so a path never cuts the corner of a wall.
enum GridNeighbors { four, eight }

// Fixed neighbour order: this is what makes ties resolve the same way on every
// run and every platform. Orthogonal moves come first (up, right, down, left),
// then the diagonals (up-right, down-right, down-left, up-left).
const _moves = <(int, int)>[
  (0, -1),
  (1, 0),
  (0, 1),
  (-1, 0),
  (1, -1),
  (1, 1),
  (-1, 1),
  (-1, -1),
];

/// Shortest path from [start] to [goal] by breadth-first search, counting every
/// step (diagonals included, when [neighbors] is [GridNeighbors.eight]) as 1.
///
/// The path lists every cell from [start] to [goal] inclusive; when they are the
/// same cell it is just that cell. A cell is passable when [isWalkable] says so
/// for its value. When several shortest paths exist, the one found first is
/// returned, which depends only on the fixed neighbour order (up, right, down,
/// left, then diagonals), so the same grid always gives the same path.
///
/// The result is a [SdkSuccess] holding the path, or holding null when no path
/// exists (including a [start] or [goal] on a blocked cell: that is a game
/// situation, not a mistake). A [start] or [goal] outside the grid is a
/// [SdkFailure] with `validation`, because it means bad input. Never throws
/// for those cases. See [findPathAStar] for a faster search on large grids.
SdkResult<List<GridPoint>?> findPathBfs<T>(
  Grid<T> grid,
  GridPoint start,
  GridPoint goal, {
  required bool Function(T cell) isWalkable,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final invalid = _validate(grid, start, goal);
  if (invalid != null) return invalid;
  if (!isWalkable(grid[start]) || !isWalkable(grid[goal])) {
    return const SdkSuccess(null);
  }
  final startIndex = start.y * grid.width + start.x;
  final goalIndex = goal.y * grid.width + goal.x;
  final parent = Int32List(grid.width * grid.height)
    ..fillRange(0, grid.width * grid.height, _unseen);
  parent[startIndex] = _root;
  final queue = Queue<int>()..add(startIndex);
  while (queue.isNotEmpty) {
    final current = queue.removeFirst();
    if (current == goalIndex) return SdkSuccess(_trace(grid, parent, current));
    for (final next in _neighborsOf(grid, current, isWalkable, neighbors)) {
      if (parent[next] != _unseen) continue;
      parent[next] = current;
      queue.add(next);
    }
  }
  return const SdkSuccess(null);
}

/// Shortest path from [start] to [goal] by A* search with a Manhattan distance
/// guide for [GridNeighbors.four] and a Chebyshev distance guide for
/// [GridNeighbors.eight]. It returns a path of the same length as
/// [findPathBfs] but looks at far fewer cells when the goal is far away.
///
/// Every step costs 1 (no terrain costs). Ties are broken by the order cells
/// were added to the search, then by the fixed neighbour order, so the same grid
/// always gives the same path. The path, the null "no path" result and the
/// handling of a blocked or out-of-grid [start] or [goal] match [findPathBfs].
SdkResult<List<GridPoint>?> findPathAStar<T>(
  Grid<T> grid,
  GridPoint start,
  GridPoint goal, {
  required bool Function(T cell) isWalkable,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final invalid = _validate(grid, start, goal);
  if (invalid != null) return invalid;
  if (!isWalkable(grid[start]) || !isWalkable(grid[goal])) {
    return const SdkSuccess(null);
  }
  final width = grid.width;
  final cellCount = width * grid.height;
  final startIndex = start.y * width + start.x;
  final goalIndex = goal.y * width + goal.x;
  final parent = Int32List(cellCount)..fillRange(0, cellCount, _unseen);
  final cost = Int32List(cellCount)..fillRange(0, cellCount, _infinity);
  final done = Uint8List(cellCount);

  int guess(int index) {
    final dx = (index % width - goal.x).abs();
    final dy = (index ~/ width - goal.y).abs();
    return neighbors == GridNeighbors.four ? dx + dy : (dx > dy ? dx : dy);
  }

  final open = _MinHeap();
  var order = 0;
  cost[startIndex] = 0;
  parent[startIndex] = _root;
  open.add(guess(startIndex), order++, startIndex);
  while (open.isNotEmpty) {
    final current = open.removeMin();
    // Defensive: with unit step costs and a consistent guide a settled cell is
    // never reached more cheaply, so this and the `>=` test below never change
    // a result today; they keep the search correct if step costs are added.
    if (done[current] == 1) continue;
    if (current == goalIndex) return SdkSuccess(_trace(grid, parent, current));
    done[current] = 1;
    for (final next in _neighborsOf(grid, current, isWalkable, neighbors)) {
      if (done[next] == 1) continue;
      final through = cost[current] + 1;
      if (through >= cost[next]) continue;
      cost[next] = through;
      parent[next] = current;
      open.add(through + guess(next), order++, next);
    }
  }
  return const SdkSuccess(null);
}

/// The biggest cost one cell may have in [findPathWeighted]. With at most
/// [Grid.maxCells] cells on a path, a total can never overflow.
const int maxStepCost = 1000000;

/// A path found by [findPathWeighted]: the [cells] from start to goal and the
/// [totalCost] of walking it.
class WeightedPath {
  const WeightedPath({required this.cells, required this.totalCost});

  /// Every cell from the start to the goal inclusive.
  final List<GridPoint> cells;

  /// The sum of the cost of every cell entered, so the start cell is NOT
  /// counted (a path of one cell costs 0).
  final int totalCost;

  @override
  String toString() => 'WeightedPath(${cells.length} cells, cost $totalCost)';
}

/// The cheapest path from [start] to [goal] when cells cost different amounts
/// to walk on (mud, water, a road), by A* search. [findPathBfs] and
/// [findPathAStar] count every step as 1; use this when terrain matters.
///
/// [costOf] says what it costs to ENTER a cell, from its value: a whole number
/// from 1 to [maxStepCost], or `null` for a cell that cannot be entered (a
/// wall). It is asked exactly once for every cell and must give the same answer
/// each time. The start cell's own cost is never paid. Moves, the "a diagonal
/// may not cut a wall corner" rule and the fixed move order are the same as in
/// [findPathBfs]; a diagonal step costs the same as a straight one (the cost of
/// the cell it enters), so with [GridNeighbors.eight] diagonals are cheaper
/// ways across than two straight steps.
///
/// The result is an [SdkSuccess] holding the cheapest [WeightedPath], or
/// holding `null` when there is none (a blocked start or goal, or no way
/// through). Of several equally cheap paths, the same one is returned every
/// time for the same grid (it depends only on the fixed move order). [start] or
/// [goal] outside the grid, or any cell with a cost below 1 or above
/// [maxStepCost] (checked on every cell, even far from the path), is a
/// `validation` failure. Never throws for those.
SdkResult<WeightedPath?> findPathWeighted<T>(
  Grid<T> grid,
  GridPoint start,
  GridPoint goal, {
  required int? Function(T cell) costOf,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final invalid = _validate(grid, start, goal);
  if (invalid != null) {
    return SdkFailure<WeightedPath?>(
      kind: invalid.kind,
      message: invalid.message,
    );
  }
  String? problem;
  var cheapest = maxStepCost;
  // 0 marks a cell that cannot be entered; every other value is its cost.
  final costs = Grid<int>.generate(grid.width, grid.height, (p) {
    final c = costOf(grid[p]);
    if (c == null) return 0;
    if (c < 1 || c > maxStepCost) {
      problem ??= 'cost $c at $p is not between 1 and $maxStepCost';
      return 0;
    }
    if (c < cheapest) cheapest = c;
    return c;
  });
  if (problem != null) {
    return SdkFailure<WeightedPath?>(
      kind: SdkErrorKind.validation,
      message: problem!,
    );
  }
  // A blocked goal could never be entered, but saying so now spares a search
  // of the whole reachable board.
  if (costs[start] == 0 || costs[goal] == 0) return const SdkSuccess(null);

  final width = grid.width;
  final cellCount = width * grid.height;
  final startIndex = start.y * width + start.x;
  final goalIndex = goal.y * width + goal.x;
  final parent = Int32List(cellCount)..fillRange(0, cellCount, _unseen);
  final cost = Int64List(cellCount)..fillRange(0, cellCount, _infinity64);

  // Every step costs at least [cheapest], so the fewest steps still needed
  // times it never over-estimates, and one step can lower it by at most
  // [cheapest] (the guide is consistent). So the first time the goal comes off
  // the queue its cost is the cheapest, and a cell reached again only matters
  // if it is cheaper (a stale queue entry changes nothing).
  int guess(int index) {
    final dx = (index % width - goal.x).abs();
    final dy = (index ~/ width - goal.y).abs();
    final steps = neighbors == GridNeighbors.four
        ? dx + dy
        : (dx > dy ? dx : dy);
    return steps * cheapest;
  }

  final open = _MinHeap();
  var order = 0;
  cost[startIndex] = 0;
  parent[startIndex] = _root;
  open.add(guess(startIndex), order++, startIndex);
  while (open.isNotEmpty) {
    final current = open.removeMin();
    if (current == goalIndex) {
      return SdkSuccess(
        WeightedPath(
          cells: _trace(grid, parent, current),
          totalCost: cost[current],
        ),
      );
    }
    for (final next in _neighborsOf(costs, current, (c) => c > 0, neighbors)) {
      final through =
          cost[current] + costs[GridPoint(next % width, next ~/ width)];
      if (through >= cost[next]) continue;
      cost[next] = through;
      parent[next] = current;
      open.add(through + guess(next), order++, next);
    }
  }
  return const SdkSuccess(null);
}

const _unseen = -2;
const _root = -1;
const _infinity = 0x7fffffff;
const _infinity64 = 0x7fffffffffffffff;

SdkFailure<List<GridPoint>?>? _validate<T>(
  Grid<T> grid,
  GridPoint start,
  GridPoint goal,
) {
  for (final entry in {'start': start, 'goal': goal}.entries) {
    if (!grid.contains(entry.value)) {
      return SdkFailure(
        kind: SdkErrorKind.validation,
        message:
            '${entry.key} ${entry.value} is outside the ${grid.width} x ${grid.height} grid',
      );
    }
  }
  return null;
}

/// Indexes of the walkable cells next to [index], in the fixed move order.
Iterable<int> _neighborsOf<T>(
  Grid<T> grid,
  int index,
  bool Function(T cell) isWalkable,
  GridNeighbors mode,
) sync* {
  final width = grid.width;
  final x = index % width;
  final y = index ~/ width;
  bool open(int cx, int cy) =>
      cx >= 0 &&
      cx < width &&
      cy >= 0 &&
      cy < grid.height &&
      isWalkable(grid[GridPoint(cx, cy)]);
  final count = mode == GridNeighbors.four ? 4 : _moves.length;
  for (var i = 0; i < count; i++) {
    final (dx, dy) = _moves[i];
    final nx = x + dx;
    final ny = y + dy;
    if (!open(nx, ny)) continue;
    // A diagonal may not squeeze between two blocked cells or past one.
    if (dx != 0 && dy != 0 && !(open(x + dx, y) && open(x, y + dy))) continue;
    yield ny * width + nx;
  }
}

List<GridPoint> _trace<T>(Grid<T> grid, Int32List parent, int goalIndex) {
  final path = <GridPoint>[];
  for (var i = goalIndex; i != _root; i = parent[i]) {
    path.add(GridPoint(i % grid.width, i ~/ grid.width));
  }
  return path.reversed.toList(growable: false);
}

/// A small binary min-heap of (priority, order, value). Equal priorities come
/// out in the order they went in, which keeps A* deterministic.
class _MinHeap {
  final List<int> _priority = [];
  final List<int> _order = [];
  final List<int> _value = [];

  bool get isNotEmpty => _value.isNotEmpty;

  bool _less(int a, int b) => _priority[a] != _priority[b]
      ? _priority[a] < _priority[b]
      : _order[a] < _order[b];

  void _swap(int a, int b) {
    final p = _priority[a];
    final o = _order[a];
    final v = _value[a];
    _priority[a] = _priority[b];
    _order[a] = _order[b];
    _value[a] = _value[b];
    _priority[b] = p;
    _order[b] = o;
    _value[b] = v;
  }

  void add(int priority, int order, int value) {
    _priority.add(priority);
    _order.add(order);
    _value.add(value);
    var i = _value.length - 1;
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (!_less(i, parent)) break;
      _swap(i, parent);
      i = parent;
    }
  }

  int removeMin() {
    final top = _value.first;
    final last = _value.length - 1;
    _swap(0, last);
    _priority.removeLast();
    _order.removeLast();
    _value.removeLast();
    var i = 0;
    while (true) {
      final left = 2 * i + 1;
      final right = left + 1;
      var smallest = i;
      if (left < _value.length && _less(left, smallest)) smallest = left;
      if (right < _value.length && _less(right, smallest)) smallest = right;
      if (smallest == i) break;
      _swap(i, smallest);
      i = smallest;
    }
    return top;
  }
}
