import 'dart:math';
import 'dart:typed_data';

import 'grid_pathfinding.dart';
import 'sdk_result.dart';

/// Builds a random perfect maze (every open spot connects to every other by
/// exactly one route: no loops and no sealed-off rooms) as a [Grid] of
/// booleans: `true` is a floor you can stand on, `false` is a wall. Pass the
/// result to `findPathBfs` or `findPathAStar` with `isWalkable: (c) => c`.
///
/// The maze has [cellsWide] x [cellsHigh] rooms. The grid is
/// `(2 * cellsWide + 1)` x `(2 * cellsHigh + 1)` because walls take cells of
/// their own: room `(i, j)` is the grid cell `(2 * i + 1, 2 * j + 1)`, the
/// passage between two neighbouring rooms is the cell between them, and the
/// outer border is all wall. The top-left room is where carving starts.
///
/// The same [random] state gives the same maze (use a `SeededRandom`). The
/// carving uses a loop with an explicit stack, not recursion, so very large
/// mazes do not overflow the call stack.
///
/// Returns a `validation` failure (and never throws) when a size is below 1 or
/// the grid would be larger than [Grid.maxCells].
SdkResult<Grid<bool>> generateMaze({
  required int cellsWide,
  required int cellsHigh,
  required Random random,
}) {
  SdkResult<Grid<bool>> bad(String why) =>
      SdkFailure<Grid<bool>>(kind: SdkErrorKind.validation, message: why);
  if (cellsWide < 1 || cellsHigh < 1) {
    return bad('maze size must be at least 1 x 1 rooms');
  }
  if (cellsWide > Grid.maxCells || cellsHigh > Grid.maxCells) {
    return bad('maze is too large');
  }
  final w = 2 * cellsWide + 1;
  final h = 2 * cellsHigh + 1;
  if (w > Grid.maxCells ~/ h) {
    return bad('maze grid would have more than ${Grid.maxCells} cells');
  }
  final grid = Grid<bool>.filled(w, h, false);
  final visited = Uint8List(cellsWide * cellsHigh);
  final stack = <int>[0];
  visited[0] = 1;
  grid[const GridPoint(1, 1)] = true;
  const dirs = <(int, int)>[(0, -1), (1, 0), (0, 1), (-1, 0)];
  final options = List<int>.filled(4, 0);
  while (stack.isNotEmpty) {
    final room = stack.last;
    final cx = room % cellsWide;
    final cy = room ~/ cellsWide;
    var n = 0;
    for (var d = 0; d < 4; d++) {
      final nx = cx + dirs[d].$1;
      final ny = cy + dirs[d].$2;
      if (nx < 0 || ny < 0 || nx >= cellsWide || ny >= cellsHigh) continue;
      if (visited[ny * cellsWide + nx] == 1) continue;
      options[n++] = d;
    }
    if (n == 0) {
      stack.removeLast();
      continue;
    }
    final d = options[random.nextInt(n)];
    final nx = cx + dirs[d].$1;
    final ny = cy + dirs[d].$2;
    // The passage cell sits between the two rooms in grid coordinates.
    grid[GridPoint(2 * cx + 1 + dirs[d].$1, 2 * cy + 1 + dirs[d].$2)] = true;
    grid[GridPoint(2 * nx + 1, 2 * ny + 1)] = true;
    visited[ny * cellsWide + nx] = 1;
    stack.add(ny * cellsWide + nx);
  }
  return SdkSuccess(grid);
}

class _Reach {
  _Reach(this.order, this.distance);

  /// Reachable cells in the order they were first reached (nearest first).
  final List<int> order;

  /// Steps from the start for every cell index, or -1 when unreachable.
  final Int32List distance;
}

// Same neighbour order and corner rule as `findPathBfs`.
const _four = <(int, int)>[(0, -1), (1, 0), (0, 1), (-1, 0)];
const _eight = <(int, int)>[
  (0, -1),
  (1, 0),
  (0, 1),
  (-1, 0),
  (1, -1),
  (1, 1),
  (-1, 1),
  (-1, -1),
];

_Reach _reach<T>(
  Grid<T> grid,
  GridPoint start,
  bool Function(T cell) isWalkable,
  GridNeighbors neighbors,
) {
  final w = grid.width;
  final h = grid.height;
  final distance = Int32List(w * h)..fillRange(0, w * h, -1);
  final order = <int>[];
  if (!isWalkable(grid[start])) return _Reach(order, distance);
  final moves = neighbors == GridNeighbors.four ? _four : _eight;
  bool open(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && isWalkable(grid[GridPoint(x, y)]);
  final first = start.y * w + start.x;
  distance[first] = 0;
  order.add(first);
  for (var head = 0; head < order.length; head++) {
    final idx = order[head];
    final x = idx % w;
    final y = idx ~/ w;
    for (final (dx, dy) in moves) {
      final nx = x + dx;
      final ny = y + dy;
      if (!open(nx, ny)) continue;
      if (dx != 0 && dy != 0 && !(open(x + dx, y) && open(x, y + dy))) continue;
      final ni = ny * w + nx;
      if (distance[ni] != -1) continue;
      distance[ni] = distance[idx] + 1;
      order.add(ni);
    }
  }
  return _Reach(order, distance);
}

SdkFailure<R>? _checkStart<T, R>(Grid<T> grid, GridPoint start) =>
    grid.contains(start)
    ? null
    : SdkFailure<R>(
        kind: SdkErrorKind.validation,
        message:
            'start $start is outside the ${grid.width} x ${grid.height} grid',
      );

/// Every cell reachable from [start] through walkable cells, nearest first
/// (cells at the same distance come in the fixed neighbour order, so the list
/// is the same on every run). An unwalkable [start] gives an empty list. A
/// [start] outside the grid is a `validation` failure. Diagonal steps with
/// [GridNeighbors.eight] cannot cut a wall corner, as in `findPathBfs`; because
/// of that rule, [neighbors] changes the ORDER of the result (diagonal cells
/// are reached sooner) but never WHICH cells are reachable.
SdkResult<List<GridPoint>> floodFill<T>(
  Grid<T> grid,
  GridPoint start, {
  required bool Function(T cell) isWalkable,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final bad = _checkStart<T, List<GridPoint>>(grid, start);
  if (bad != null) return bad;
  final r = _reach(grid, start, isWalkable, neighbors);
  final w = grid.width;
  return SdkSuccess([for (final i in r.order) GridPoint(i % w, i ~/ w)]);
}

/// Splits the walkable cells into groups that can reach each other. Groups
/// are listed in the order of their first cell in row-by-row scan order, and
/// each group is in [floodFill] order. [neighbors] only affects the order
/// inside a group, not which cells it holds (see [floodFill]).
List<List<GridPoint>> connectedRegions<T>(
  Grid<T> grid, {
  required bool Function(T cell) isWalkable,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final w = grid.width;
  final seen = Uint8List(w * grid.height);
  final regions = <List<GridPoint>>[];
  for (var i = 0; i < seen.length; i++) {
    if (seen[i] == 1) continue;
    final p = GridPoint(i % w, i ~/ w);
    if (!isWalkable(grid[p])) continue;
    final r = _reach(grid, p, isWalkable, neighbors);
    for (final c in r.order) {
      seen[c] = 1;
    }
    regions.add([for (final c in r.order) GridPoint(c % w, c ~/ w)]);
  }
  return regions;
}

/// The walkable cell furthest from [from] by number of steps through walkable
/// cells (not a straight line), with that distance. When several cells tie,
/// the one reached first (fixed neighbour order) is returned. A [from] outside
/// the grid, or one that is not walkable, is a `validation` failure. Handy for
/// placing an exit far from the start.
SdkResult<({GridPoint cell, int distance})> farthestCell<T>(
  Grid<T> grid,
  GridPoint from, {
  required bool Function(T cell) isWalkable,
  GridNeighbors neighbors = GridNeighbors.four,
}) {
  final bad = _checkStart<T, ({GridPoint cell, int distance})>(grid, from);
  if (bad != null) return bad;
  if (!isWalkable(grid[from])) {
    return SdkFailure<({GridPoint cell, int distance})>(
      kind: SdkErrorKind.validation,
      message: 'start $from is not walkable',
    );
  }
  final r = _reach(grid, from, isWalkable, neighbors);
  final w = grid.width;
  var best = r.order.first;
  for (final i in r.order) {
    if (r.distance[i] > r.distance[best]) best = i;
  }
  return SdkSuccess((
    cell: GridPoint(best % w, best ~/ w),
    distance: r.distance[best],
  ));
}
