import 'dart:math' as math;

/// A point in 2D space. Use Flutter's `Offset` at the UI boundary; these points
/// keep the curve maths usable in a pure-Dart game engine and in headless tests.
class CurvePoint {
  const CurvePoint(this.x, this.y);

  final double x;
  final double y;

  CurvePoint operator +(CurvePoint other) =>
      CurvePoint(x + other.x, y + other.y);
  CurvePoint operator -(CurvePoint other) =>
      CurvePoint(x - other.x, y - other.y);
  CurvePoint operator *(double scale) => CurvePoint(x * scale, y * scale);

  double get length => math.sqrt(x * x + y * y);

  @override
  bool operator ==(Object other) =>
      other is CurvePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'CurvePoint($x, $y)';
}

/// A quadratic Bézier curve through start and end, pulled toward [control].
/// Pure Dart (no `dart:ui`). A [CubicBezier] gives finer control when needed.
class QuadraticBezier {
  QuadraticBezier(this.p0, this.p1, this.p2) {
    _validate([p0, p1, p2]);
  }

  /// Start point.
  final CurvePoint p0;

  /// The control point, not normally on the curve.
  final CurvePoint p1;

  /// End point.
  final CurvePoint p2;

  /// The curve at [t], clamped to the start at/below 0 and the end at/above 1.
  CurvePoint pointAt(double t) {
    final u = 1 - t.clamp(0.0, 1.0);
    final v = 1 - u;
    return p0 * (u * u) + p1 * (2 * u * v) + p2 * (v * v);
  }

  /// The (not normalised) direction the curve is heading at [t].
  CurvePoint tangentAt(double t) {
    final u = t.clamp(0.0, 1.0);
    return (p1 - p0) * (2 * (1 - u)) + (p2 - p1) * (2 * u);
  }

  /// An estimate of the curve length, summing [segments] straight chords.
  /// More segments mean a closer answer (1..1000); a straight line is exact
  /// even with one segment. A bad segment count is an `ArgumentError`.
  double approxLength({int segments = 100}) =>
      _length(pointAt, segments: segments);

  /// The point at distance [distance] from the start, found from a bounded
  /// chord-length table and binary search, not evenly spaced in [t]. Distance
  /// clamps to the start/end. A bad segment count is an `ArgumentError`.
  CurvePoint pointAtDistance(double distance, {int segments = 100}) {
    _checkSegments(segments);
    if (distance.isNaN) {
      throw ArgumentError.value(distance, 'distance', 'must not be NaN');
    }
    return _atDistance(pointAt, distance, segments);
  }

  /// [count] equally spaced points INCLUDING the start and end.
  List<CurvePoint> samples(int count) {
    if (count < 2 || count > 1001) {
      throw ArgumentError.value(count, 'count', 'must be 2..1001');
    }
    return List<CurvePoint>.unmodifiable([
      for (var i = 0; i < count; i++) pointAt(i / (count - 1)),
    ]);
  }
}

/// A cubic Bézier curve through start and end, pulled by two control points.
/// It has the same bounded, pure-Dart operations as [QuadraticBezier].
class CubicBezier {
  CubicBezier(this.p0, this.p1, this.p2, this.p3) {
    _validate([p0, p1, p2, p3]);
  }

  /// Start point.
  final CurvePoint p0;

  /// First control point (sets the direction leaving the start).
  final CurvePoint p1;

  /// Second control point (sets the direction arriving at the end).
  final CurvePoint p2;

  /// End point.
  final CurvePoint p3;

  /// The curve at [t], clamped to the start at/below 0 and the end at/above 1.
  CurvePoint pointAt(double t) {
    final u = 1 - t.clamp(0.0, 1.0);
    final v = 1 - u;
    return p0 * (u * u * u) +
        p1 * (3 * u * u * v) +
        p2 * (3 * u * v * v) +
        p3 * (v * v * v);
  }

  /// The (not normalised) direction the curve is heading at [t].
  CurvePoint tangentAt(double t) {
    final u = t.clamp(0.0, 1.0);
    final v = 1 - u;
    return (p1 - p0) * (3 * v * v) +
        (p2 - p1) * (6 * v * u) +
        (p3 - p2) * (3 * u * u);
  }

  /// An estimate of the curve length, summing [segments] straight chords.
  /// More segments mean a closer answer (1..1000); a straight line is exact
  /// even with one segment. A bad segment count is an `ArgumentError`.
  double approxLength({int segments = 100}) =>
      _length(pointAt, segments: segments);

  /// The point at distance [distance] from the start, found from a bounded
  /// chord-length table and binary search, not evenly spaced in [t]. Distance
  /// clamps to the start/end. A bad segment count is an `ArgumentError`.
  CurvePoint pointAtDistance(double distance, {int segments = 100}) {
    _checkSegments(segments);
    if (distance.isNaN) {
      throw ArgumentError.value(distance, 'distance', 'must not be NaN');
    }
    return _atDistance(pointAt, distance, segments);
  }

  /// [count] equally spaced points INCLUDING the start and end.
  List<CurvePoint> samples(int count) {
    if (count < 2 || count > 1001) {
      throw ArgumentError.value(count, 'count', 'must be 2..1001');
    }
    return List<CurvePoint>.unmodifiable([
      for (var i = 0; i < count; i++) pointAt(i / (count - 1)),
    ]);
  }
}

const double _maxCoordinate = 1e12;

void _validate(List<CurvePoint> points) {
  for (var i = 0; i < points.length; i++) {
    final p = points[i];
    if (!p.x.isFinite || p.x.abs() > _maxCoordinate) {
      throw ArgumentError.value(
        p.x,
        'p$i.x',
        'must be finite and within +/-$_maxCoordinate',
      );
    }
    if (!p.y.isFinite || p.y.abs() > _maxCoordinate) {
      throw ArgumentError.value(
        p.y,
        'p$i.y',
        'must be finite and within +/-$_maxCoordinate',
      );
    }
  }
}

void _checkSegments(int segments) {
  if (segments < 1 || segments > 1000) {
    throw ArgumentError.value(segments, 'segments', 'must be 1..1000');
  }
}

double _length(CurvePoint Function(double t) pointAt, {required int segments}) {
  _checkSegments(segments);
  var total = 0.0;
  var previous = pointAt(0);
  for (var i = 1; i <= segments; i++) {
    final current = pointAt(i / segments);
    total += (current - previous).length;
    previous = current;
  }
  return total;
}

CurvePoint _atDistance(
  CurvePoint Function(double t) pointAt,
  double distance,
  int segments,
) {
  final ts = List<double>.generate(segments + 1, (i) => i / segments);
  final lengths = List<double>.filled(segments + 1, 0);
  var previous = pointAt(0);
  for (var i = 1; i <= segments; i++) {
    final current = pointAt(ts[i]);
    lengths[i] = lengths[i - 1] + (current - previous).length;
    previous = current;
  }
  final total = lengths.last;
  if (distance <= 0 || total == 0) return pointAt(0);
  if (distance >= total) return pointAt(1);
  var low = 0;
  var high = segments;
  while (low + 1 < high) {
    final mid = (low + high) ~/ 2;
    if (lengths[mid] < distance) {
      low = mid;
    } else {
      high = mid;
    }
  }
  final span = lengths[high] - lengths[low];
  final part = span == 0 ? 0 : (distance - lengths[low]) / span;
  final t = ts[low] + (ts[high] - ts[low]) * part;
  return pointAt(t);
}
