import 'dart:math' as math;

import 'sdk_result.dart';

final double _sqrt3 = math.sqrt(3);

/// One cell of a hexagonal grid, in AXIAL coordinates: [q] runs along a row
/// and [r] along the next row down. Only the maths lives here (neighbours,
/// distance, straight lines, and the pixel conversion in [HexLayout]); where
/// cells are stored and how they are drawn is up to the game.
///
/// Conventions, so nothing is left to guess:
/// - Screen style: `+q` goes right and `+r` goes DOWN, like a screen's x and y.
/// - The six neighbours always come in the same order, clockwise on screen
///   starting from `(+1, 0)`: `(+1, 0)`, `(0, +1)`, `(-1, +1)`, `(-1, 0)`,
///   `(0, -1)`, `(+1, -1)` (see [directions]).
/// - Two cells are equal when [q] and [r] are equal.
///
/// The constructor throws [ArgumentError] for a coordinate beyond +/-[maxCoordinate].
/// Points made by [neighbors] or [lineTo] next to that edge may go a little
/// past it; every method still works with them.
class HexPoint {
  HexPoint(this.q, this.r) {
    if (q.abs() > maxCoordinate) {
      throw ArgumentError.value(q, 'q', 'must be within +/-$maxCoordinate');
    }
    if (r.abs() > maxCoordinate) {
      throw ArgumentError.value(r, 'r', 'must be within +/-$maxCoordinate');
    }
  }

  const HexPoint._(this.q, this.r);

  final int q;
  final int r;

  /// The largest coordinate (in size) the constructor accepts.
  static const int maxCoordinate = 1 << 30;

  /// The most cells [lineTo] will list.
  static const int maxLineLength = 1 << 20;

  /// The six steps to a neighbour, as `(dq, dr)`, clockwise on screen from
  /// `(+1, 0)`.
  static const List<(int, int)> directions = [
    (1, 0),
    (0, 1),
    (-1, 1),
    (-1, 0),
    (0, -1),
    (1, -1),
  ];

  /// The six cells next to this one, in the order of [directions].
  List<HexPoint> neighbors() => [
    for (final (dq, dr) in directions) HexPoint._(q + dq, r + dr),
  ];

  /// How many steps from this cell to [other] when moving to neighbours.
  int distanceTo(HexPoint other) {
    final dq = other.q - q;
    final dr = other.r - r;
    return (dq.abs() + (dq + dr).abs() + dr.abs()) ~/ 2;
  }

  /// The cells on a straight line from this cell to [other], both included,
  /// one per step (so `distanceTo(other) + 1` cells, each next to the one
  /// before). The line back may choose a different cell where the true line
  /// runs exactly along an edge between two cells; symmetry is not promised.
  /// A line longer than [maxLineLength] cells is a `validation` failure.
  SdkResult<List<HexPoint>> lineTo(HexPoint other) {
    final steps = distanceTo(other);
    if (steps + 1 > maxLineLength) {
      return SdkFailure<List<HexPoint>>(
        kind: SdkErrorKind.validation,
        message: 'line is longer than $maxLineLength cells',
      );
    }
    if (steps == 0) return SdkSuccess(List.unmodifiable([this]));
    // A tiny nudge so a line along an edge always breaks the same way.
    const nudge = 1e-6;
    final aq = q + nudge, ar = r + 2 * nudge;
    final bq = other.q + nudge, br = other.r + 2 * nudge;
    return SdkSuccess(
      List<HexPoint>.unmodifiable([
        for (var i = 0; i <= steps; i++)
          _round(aq + (bq - aq) * i / steps, ar + (br - ar) * i / steps),
      ]),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HexPoint && other.q == q && other.r == r;

  @override
  int get hashCode => Object.hash(q, r);

  @override
  String toString() => 'HexPoint($q, $r)';
}

// The cell containing the fractional axial point (q, r): round the three cube
// coordinates, then fix the one that was rounded the furthest so they add up.
HexPoint _round(double q, double r) {
  final s = -q - r;
  var rq = q.roundToDouble();
  var rr = r.roundToDouble();
  final rs = s.roundToDouble();
  final dq = (rq - q).abs();
  final dr = (rr - r).abs();
  final ds = (rs - s).abs();
  if (dq > dr && dq > ds) {
    rq = -rr - rs;
  } else if (dr > ds) {
    rr = -rq - rs;
  }
  return HexPoint._(rq.toInt(), rr.toInt());
}

/// Turns hexagon cells into pixels and back for one drawing style. Cell
/// `(0, 0)` has its CENTRE at pixel `(0, 0)`; `+x` is right and `+y` is down.
///
/// With [pointy] true the hexagons have a corner at the top and bottom (rows
/// are offset); with false they have a flat top and bottom (columns are
/// offset). [size] is the distance from a cell's centre to any of its corners.
/// The constructor throws [ArgumentError] for a [size] that is not a positive
/// finite number.
class HexLayout {
  HexLayout({required this.pointy, required this.size}) {
    if (!(size > 0) || size.isInfinite) {
      throw ArgumentError.value(
        size,
        'size',
        'must be a positive finite number',
      );
    }
  }

  final bool pointy;
  final double size;

  /// The pixel position of the centre of [cell].
  (double, double) toPixel(HexPoint cell) {
    final q = cell.q.toDouble();
    final r = cell.r.toDouble();
    return pointy
        ? (size * _sqrt3 * (q + r / 2), size * 1.5 * r)
        : (size * 1.5 * q, size * _sqrt3 * (q / 2 + r));
  }

  /// The cell the pixel ([x], [y]) is in (the one whose centre is nearest). A
  /// point exactly on an edge goes to one of the two cells, always the same one.
  /// A coordinate that is not finite, or so far away that the cell would be
  /// beyond [HexPoint.maxCoordinate], is a `validation` failure.
  SdkResult<HexPoint> fromPixel(double x, double y) {
    SdkResult<HexPoint> bad() => const SdkFailure<HexPoint>(
      kind: SdkErrorKind.validation,
      message: 'pixel is not finite or is too far from the origin',
    );
    // NaN and infinity fail the comparisons below, so no separate check.
    final q = pointy ? (_sqrt3 / 3 * x - y / 3) / size : (2 / 3 * x) / size;
    final r = pointy ? (2 / 3 * y) / size : (-x / 3 + _sqrt3 / 3 * y) / size;
    if (!(q.abs() <= HexPoint.maxCoordinate) ||
        !(r.abs() <= HexPoint.maxCoordinate)) {
      return bad();
    }
    return SdkSuccess(_round(q, r));
  }
}
