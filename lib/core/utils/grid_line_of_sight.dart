import 'grid_pathfinding.dart';
import 'sdk_result.dart';

/// The largest coordinate (in either direction) [lineBetween] accepts; keeps
/// the integer maths far from overflow.
const int _maxCoordinate = 1 << 30;

/// The most cells [lineBetween] will list.
const int maxLineLength = 1 << 20;

/// The largest `radius` [visibleCells] accepts. The work grows with the square
/// of the radius times its length, so a bigger area should be cut up by the
/// game instead.
const int maxVisibleRadius = 128;

SdkFailure<T> _invalid<T>(String why) =>
    SdkFailure<T>(kind: SdkErrorKind.validation, message: why);

// Integer Bresenham from [a] to [b], both ends included. All eight directions
// share one loop; when the true line passes exactly between two cells, the
// choice depends only on the direction of travel.
Iterable<GridPoint> _line(GridPoint a, GridPoint b) sync* {
  final dx = (b.x - a.x).abs();
  final dy = -(b.y - a.y).abs();
  final sx = a.x < b.x ? 1 : -1;
  final sy = a.y < b.y ? 1 : -1;
  var err = dx + dy;
  var x = a.x;
  var y = a.y;
  while (true) {
    yield GridPoint(x, y);
    if (x == b.x && y == b.y) return;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y += sy;
    }
  }
}

/// The cells on a straight line from [a] to [b], both included, in order from
/// [a] (Bresenham's algorithm: one cell per step along the longer axis, so
/// consecutive cells touch, even diagonally). When [a] equals [b] it is that one
/// cell.
///
/// The line from [b] to [a] may pick a different cell where the true line
/// passes exactly between two; symmetry is NOT promised (see [hasLineOfSight]).
///
/// Never throws: a coordinate beyond +/-2^30, or a line longer than
/// [maxLineLength] cells, is a `validation` failure.
SdkResult<List<GridPoint>> lineBetween(GridPoint a, GridPoint b) {
  for (final v in [a.x, a.y, b.x, b.y]) {
    if (v.abs() > _maxCoordinate) {
      return _invalid('coordinates must be within +/-$_maxCoordinate');
    }
  }
  final dx = (b.x - a.x).abs();
  final dy = (b.y - a.y).abs();
  if ((dx > dy ? dx : dy) + 1 > maxLineLength) {
    return _invalid('line is longer than $maxLineLength cells');
  }
  return SdkSuccess(List<GridPoint>.unmodifiable(_line(a, b)));
}

bool _clear<T>(
  Grid<T> grid,
  GridPoint from,
  GridPoint to,
  bool Function(T cell) isOpaque,
) {
  // The ends never block; the line never visits a cell twice.
  for (final cell in _line(from, to)) {
    if (cell == from || cell == to) continue;
    if (isOpaque(grid[cell])) return false;
  }
  return true;
}

/// Whether someone standing on [from] can see [to] across [grid]: no cell
/// strictly BETWEEN them (on [lineBetween]'s line) is opaque. The two end cells
/// never block, so you can always see an opaque cell you are looking at (a wall
/// is visible, what is behind it is not) and standing inside an opaque cell
/// does not blind you. A cell sees itself.
///
/// Conventions: [isOpaque] is asked about a cell's value. Lines run through
/// cell centres, so a line that grazes the corner of a wall may or may not be
/// blocked depending on which cell Bresenham picks; this is one common
/// convention, not a standard. Symmetry is NOT promised: `from` seeing `to`
/// does not guarantee the reverse. A game that needs both to agree can require
/// both directions.
///
/// A [from] or [to] outside the grid is a `validation` failure; never throws
/// for it.
SdkResult<bool> hasLineOfSight<T>(
  Grid<T> grid,
  GridPoint from,
  GridPoint to, {
  required bool Function(T cell) isOpaque,
}) {
  if (!grid.contains(from) || !grid.contains(to)) {
    return _invalid('from and to must be inside the grid');
  }
  return SdkSuccess(_clear(grid, from, to, isOpaque));
}

/// Every cell [origin] can see within [radius], as a set. It is the square of
/// cells at most [radius] away in both directions (cut off at the grid edge),
/// keeping each one for which [hasLineOfSight] is true, so the two always
/// agree. [origin] always sees itself; the first opaque cell on a line is
/// visible, the cells behind it are not. With `radius: 0` the result is just
/// [origin].
///
/// The area is a square, not a circle: filter by distance if you want a round
/// view. The cost is about the number of cells in the square times their
/// distance, so [radius] is limited to 0..[maxVisibleRadius].
///
/// An [origin] outside the grid, or a [radius] out of range, is a `validation`
/// failure; never throws for them.
SdkResult<Set<GridPoint>> visibleCells<T>(
  Grid<T> grid,
  GridPoint origin, {
  required int radius,
  required bool Function(T cell) isOpaque,
}) {
  if (!grid.contains(origin)) {
    return _invalid('origin must be inside the grid');
  }
  if (radius < 0 || radius > maxVisibleRadius) {
    return _invalid('radius must be 0..$maxVisibleRadius');
  }
  final minX = origin.x - radius < 0 ? 0 : origin.x - radius;
  final maxX = origin.x + radius >= grid.width
      ? grid.width - 1
      : origin.x + radius;
  final minY = origin.y - radius < 0 ? 0 : origin.y - radius;
  final maxY = origin.y + radius >= grid.height
      ? grid.height - 1
      : origin.y + radius;
  final seen = <GridPoint>{};
  for (var y = minY; y <= maxY; y++) {
    for (var x = minX; x <= maxX; x++) {
      final cell = GridPoint(x, y);
      if (_clear(grid, origin, cell, isOpaque)) seen.add(cell);
    }
  }
  return SdkSuccess(seen);
}
