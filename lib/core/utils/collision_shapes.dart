/// Plain-Dart shapes and overlap tests for games that do not use Flame's
/// collision system (a `CustomPainter` game, or logic that must run in a host
/// test). Only "do these overlap, and by how much" lives here: no velocity,
/// bouncing or physics.
///
/// **Convention used everywhere:** touching is not overlapping. Two shapes
/// intersect only when they share some area, so a box resting exactly on a
/// floor, or two boxes side by side with a shared edge, do not collide. A
/// point is inside a [CollisionBox] when `left <= x < right` and
/// `top <= y < bottom` (so a point on a shared edge belongs to exactly one of
/// two neighbouring boxes) and inside a [CollisionCircle] when it is strictly
/// closer than the radius. Y grows downward, like Flutter's canvas, but the
/// maths does not depend on it.
///
/// Every constructor and function throws [ArgumentError] for a NaN or
/// infinite number.
library;

import 'dart:math' as math;

void _finite(String name, num v) {
  if (v.isNaN || v.isInfinite) {
    throw ArgumentError.value(v, name, 'must be finite');
  }
}

/// How far, and in which direction, to move a shape to stop overlapping
/// another one.
class CollisionPush {
  const CollisionPush(this.dx, this.dy);

  final double dx;
  final double dy;

  @override
  bool operator ==(Object other) =>
      other is CollisionPush && other.dx == dx && other.dy == dy;

  @override
  int get hashCode => Object.hash(dx, dy);

  @override
  String toString() => 'CollisionPush($dx, $dy)';
}

/// An axis-aligned rectangle. [right] must not be below [left] and [bottom]
/// must not be above [top]; a box with zero width or height is allowed but
/// never intersects anything (it has no area).
class CollisionBox {
  CollisionBox(this.left, this.top, this.right, this.bottom) {
    _finite('left', left);
    _finite('top', top);
    _finite('right', right);
    _finite('bottom', bottom);
    if (right < left) {
      throw ArgumentError.value(right, 'right', 'must be >= left');
    }
    if (bottom < top) {
      throw ArgumentError.value(bottom, 'bottom', 'must be >= top');
    }
  }

  /// A box from its top-left corner and size.
  CollisionBox.fromLTWH(double left, double top, double width, double height)
    : this(left, top, left + width, top + height);

  /// A box around a centre point with the given full width and height.
  CollisionBox.fromCenter(double cx, double cy, double width, double height)
    : this(cx - width / 2, cy - height / 2, cx + width / 2, cy + height / 2);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  /// This box moved by ([dx], [dy]).
  CollisionBox shifted(double dx, double dy) {
    _finite('dx', dx);
    _finite('dy', dy);
    return CollisionBox(left + dx, top + dy, right + dx, bottom + dy);
  }

  /// Whether the point is inside: `left <= x < right` and `top <= y < bottom`.
  bool contains(double x, double y) {
    _finite('x', x);
    _finite('y', y);
    return x >= left && x < right && y >= top && y < bottom;
  }

  /// Whether the two boxes share some area (touching edges do not count).
  bool intersects(CollisionBox o) =>
      width > 0 &&
      height > 0 &&
      o.width > 0 &&
      o.height > 0 &&
      left < o.right &&
      o.left < right &&
      top < o.bottom &&
      o.top < bottom;

  /// The smallest move of THIS box that separates it from [o], or `null` when
  /// they do not overlap. It is along one axis, whichever needs the shorter
  /// move (ties go to the horizontal axis). Move the other box by the
  /// negated value to push that one instead.
  CollisionPush? pushOutOf(CollisionBox o) {
    if (!intersects(o)) return null;
    final moveLeft = right - o.left; // push this box to the left
    final moveRight = o.right - left;
    final moveUp = bottom - o.top;
    final moveDown = o.bottom - top;
    final dx = moveLeft < moveRight ? -moveLeft : moveRight;
    final dy = moveUp < moveDown ? -moveUp : moveDown;
    return dx.abs() <= dy.abs() ? CollisionPush(dx, 0) : CollisionPush(0, dy);
  }

  @override
  bool operator ==(Object other) =>
      other is CollisionBox &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'CollisionBox($left, $top, $right, $bottom)';
}

/// A circle with a positive [radius].
class CollisionCircle {
  CollisionCircle(this.cx, this.cy, this.radius) {
    _finite('cx', cx);
    _finite('cy', cy);
    _finite('radius', radius);
    if (radius <= 0) {
      throw ArgumentError.value(radius, 'radius', 'must be positive');
    }
  }

  final double cx;
  final double cy;
  final double radius;

  /// Whether the point is strictly inside the circle.
  bool contains(double x, double y) {
    _finite('x', x);
    _finite('y', y);
    final dx = x - cx;
    final dy = y - cy;
    return dx * dx + dy * dy < radius * radius;
  }

  /// Whether the two circles share some area (just touching does not count).
  bool intersectsCircle(CollisionCircle o) {
    final dx = o.cx - cx;
    final dy = o.cy - cy;
    final r = radius + o.radius;
    return dx * dx + dy * dy < r * r;
  }

  /// Whether the circle and the box share some area.
  bool intersectsBox(CollisionBox b) {
    // Distance from the centre to the nearest point of the box.
    final nx = math.max(b.left, math.min(cx, b.right));
    final ny = math.max(b.top, math.min(cy, b.bottom));
    final dx = cx - nx;
    final dy = cy - ny;
    if (b.width == 0 || b.height == 0) return false;
    return dx * dx + dy * dy < radius * radius;
  }

  @override
  bool operator ==(Object other) =>
      other is CollisionCircle &&
      other.cx == cx &&
      other.cy == cy &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(cx, cy, radius);

  @override
  String toString() => 'CollisionCircle($cx, $cy, r $radius)';
}

/// A straight line from ([x1], [y1]) to ([x2], [y2]); a zero-length segment is
/// a single point and never hits anything.
class CollisionSegment {
  CollisionSegment(this.x1, this.y1, this.x2, this.y2) {
    _finite('x1', x1);
    _finite('y1', y1);
    _finite('x2', x2);
    _finite('y2', y2);
  }

  final double x1;
  final double y1;
  final double x2;
  final double y2;

  /// How far along the segment it first enters [box]: `0` is the start, `1`
  /// the end. Returns `0` when it starts inside, and `null` when it never
  /// gets inside (grazing an edge or a corner does not count).
  double? firstHit(CollisionBox box) =>
      _entryTime(x1, y1, x2 - x1, y2 - y1, box);

  @override
  String toString() => 'CollisionSegment($x1, $y1 -> $x2, $y2)';
}

/// Slab test: the fraction `t` in `[0, 1]` at which the ray from ([ox], [oy])
/// along ([dx], [dy]) first enters the open interior of [box], or null.
double? _entryTime(
  double ox,
  double oy,
  double dx,
  double dy,
  CollisionBox box,
) {
  // A box with no area is never hit: its slab enters and exits at the same
  // time, so `enter < exit` below fails.
  var enter = double.negativeInfinity;
  var exit = double.infinity;
  bool slab(double o, double d, double lo, double hi) {
    if (d == 0) return o > lo && o < hi; // parallel: must be strictly inside
    var t0 = (lo - o) / d;
    var t1 = (hi - o) / d;
    if (t0 > t1) {
      final t = t0;
      t0 = t1;
      t1 = t;
    }
    if (t0 > enter) enter = t0;
    if (t1 < exit) exit = t1;
    return true;
  }

  if (!slab(ox, dx, box.left, box.right)) return null;
  if (!slab(oy, dy, box.top, box.bottom)) return null;
  // Need some length of the segment strictly inside the box.
  if (!(enter < exit) || exit <= 0 || enter >= 1) return null;
  return enter < 0 ? 0 : enter;
}

/// Moves [moving] by ([dx], [dy]) and reports how far it gets before it would
/// start overlapping [obstacle]: a fraction `t` from 0 to 1 of the move, or
/// `null` when the whole move is free. Use it to stop a fast object at a thin
/// wall instead of letting it jump through. Position after the safe part of
/// the move is the start plus `t` times the move.
///
/// If [moving] already overlaps [obstacle] the result is `0` (no free
/// movement). Sliding along a surface, or moving away from one it only
/// touches, is free (`null`); moving into a touching surface returns `0`.
double? sweepBox(
  CollisionBox moving,
  double dx,
  double dy,
  CollisionBox obstacle,
) {
  _finite('dx', dx);
  _finite('dy', dy);
  final hw = moving.width / 2;
  final hh = moving.height / 2;
  final grown = CollisionBox(
    obstacle.left - hw,
    obstacle.top - hh,
    obstacle.right + hw,
    obstacle.bottom + hh,
  );
  if (obstacle.width == 0 || obstacle.height == 0) return null;
  return _entryTime(moving.centerX, moving.centerY, dx, dy, grown);
}
