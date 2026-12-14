import 'grid_pathfinding.dart';
import 'sdk_result.dart';

// Bit order of the 8-neighbour mask, clockwise from north (y grows downwards):
// north 1, north-east 2, east 4, south-east 8, south 16, south-west 32,
// west 64, north-west 128. The 4-neighbour mask keeps the usual 4-bit layout:
// north 1, east 2, south 4, west 8.
const _dirs8 = <(int, int)>[
  (0, -1),
  (1, -1),
  (1, 0),
  (1, 1),
  (0, 1),
  (-1, 1),
  (-1, 0),
  (-1, -1),
];

const _dirs4 = <(int, int)>[(0, -1), (1, 0), (0, 1), (-1, 0)];

int _mask<T>(
  Grid<T> grid,
  GridPoint at,
  List<(int, int)> dirs,
  bool Function(T cell) isSolid,
  bool outside,
) {
  var mask = 0;
  for (var i = 0; i < dirs.length; i++) {
    final n = GridPoint(at.x + dirs[i].$1, at.y + dirs[i].$2);
    final solid = grid.contains(n) ? isSolid(grid[n]) : outside;
    if (solid) mask |= 1 << i;
  }
  return mask;
}

SdkFailure<int> _outside(GridPoint p) => SdkFailure<int>(
  kind: SdkErrorKind.validation,
  message: '$p is outside the grid',
);

/// Which of the four sides of [at] touch a solid cell, as a number 0 to 15:
/// north 1, east 2, south 4, west 8 (add them up). It looks only at the
/// neighbours; whether [at] itself is solid does not matter. Use it to pick a
/// wall or path tile that joins its neighbours (for example the 16-tile
/// "blob-free" set).
///
/// [isSolid] says whether a cell's value counts as solid. [outside] says
/// whether a cell beyond the grid edge counts as solid, so the map edge can be
/// treated as a wall (`true`) or as open ground (`false`); it is required so
/// that the game decides. An [at] outside the grid is a `validation` failure;
/// never throws.
SdkResult<int> autotileMask4<T>(
  Grid<T> grid,
  GridPoint at, {
  required bool Function(T cell) isSolid,
  required bool outside,
}) {
  if (!grid.contains(at)) return _outside(at);
  return SdkSuccess(_mask(grid, at, _dirs4, isSolid, outside));
}

/// Like [autotileMask4] but with the four diagonal neighbours too, as a number
/// 0 to 255, bits clockwise from north: north 1, north-east 2, east 4,
/// south-east 8, south 16, south-west 32, west 64, north-west 128. Pass it to
/// [reduceMask8] to get the standard 47 tile cases.
SdkResult<int> autotileMask8<T>(
  Grid<T> grid,
  GridPoint at, {
  required bool Function(T cell) isSolid,
  required bool outside,
}) {
  if (!grid.contains(at)) return _outside(at);
  return SdkSuccess(_mask(grid, at, _dirs8, isSolid, outside));
}

/// Cuts an 8-neighbour [mask] down to the cases that actually look different:
/// a diagonal bit only matters when BOTH sides next to it are solid (a corner
/// tile is drawn only if the corner is filled in), so the other diagonal bits
/// are cleared. All 256 masks reduce to exactly 47 different values, the
/// well-known 47-tile set. Throws [ArgumentError] unless [mask] is 0 to 255.
int reduceMask8(int mask) {
  if (mask < 0 || mask > 255) {
    throw ArgumentError.value(mask, 'mask', 'must be 0..255');
  }
  var out = mask & 0x55; // keep north, east, south, west
  bool has(int bit) => mask & bit != 0;
  if (has(2) && has(1) && has(4)) out |= 2;
  if (has(8) && has(4) && has(16)) out |= 8;
  if (has(32) && has(16) && has(64)) out |= 32;
  if (has(128) && has(64) && has(1)) out |= 128;
  return out;
}

/// The [autotileMask4] of every cell, in a new grid of the same size.
Grid<int> autotileGrid4<T>(
  Grid<T> grid, {
  required bool Function(T cell) isSolid,
  required bool outside,
}) => Grid<int>.generate(
  grid.width,
  grid.height,
  (p) => _mask(grid, p, _dirs4, isSolid, outside),
);

/// The [autotileMask8] of every cell, in a new grid of the same size. Apply
/// [reduceMask8] to each value for the 47-tile set.
Grid<int> autotileGrid8<T>(
  Grid<T> grid, {
  required bool Function(T cell) isSolid,
  required bool outside,
}) => Grid<int>.generate(
  grid.width,
  grid.height,
  (p) => _mask(grid, p, _dirs8, isSolid, outside),
);
