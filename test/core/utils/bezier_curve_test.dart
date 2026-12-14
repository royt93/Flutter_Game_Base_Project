import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/bezier_curve.dart';

// Independent numerical length reference: Simpson's rule over the analytical
// derivative, not the implementation's chord-length approximation.
double _simpson(double Function(double) f, {int n = 20000}) {
  const a = 0.0, b = 1.0;
  final h = (b - a) / n;
  var sum = f(a) + f(b);
  for (var i = 1; i < n; i++) {
    sum += (i.isEven ? 2 : 4) * f(a + i * h);
  }
  return sum * h / 3;
}

void main() {
  group('CurvePoint', () {
    test('math and value equality', () {
      const a = CurvePoint(3, 4), b = CurvePoint(1, 2);
      expect(a + b, const CurvePoint(4, 6));
      expect(a - b, const CurvePoint(2, 2));
      expect(b * 2, const CurvePoint(2, 4));
      expect(a.length, 5);
      expect(a, const CurvePoint(3, 4));
      expect(a.hashCode, const CurvePoint(3, 4).hashCode);
      expect(a.toString(), 'CurvePoint(3.0, 4.0)');
    });
  });

  group('quadratic', () {
    final q = QuadraticBezier(
      const CurvePoint(0, 0),
      const CurvePoint(5, 10),
      const CurvePoint(10, 0),
    );

    test('worked points, including ends and clamps', () {
      expect(q.pointAt(0), const CurvePoint(0, 0));
      expect(q.pointAt(0.25), const CurvePoint(2.5, 3.75));
      expect(q.pointAt(0.5), const CurvePoint(5, 5));
      expect(q.pointAt(0.75), const CurvePoint(7.5, 3.75));
      expect(q.pointAt(1), const CurvePoint(10, 0));
      expect(q.pointAt(-10), q.p0);
      expect(q.pointAt(10), q.p2);
    });

    test('translation preserves the quadratic curve shape', () {
      final moved = QuadraticBezier(
        const CurvePoint(100, -30),
        const CurvePoint(105, -20),
        const CurvePoint(110, -30),
      );
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final base = q.pointAt(t), shift = moved.pointAt(t);
        expect(shift.x - base.x, closeTo(100, 1e-12));
        expect(shift.y - base.y, closeTo(-30, 1e-12));
      }
      expect(
        moved.approxLength(segments: 500),
        closeTo(q.approxLength(segments: 500), 1e-9),
      );
    });

    test('tangent is the analytical derivative (hand values)', () {
      expect(q.tangentAt(0), const CurvePoint(10, 20));
      expect(q.tangentAt(0.5), const CurvePoint(10, 0));
      expect(q.tangentAt(1), const CurvePoint(10, -20));
      expect(q.tangentAt(-1), q.tangentAt(0));
      expect(q.tangentAt(2), q.tangentAt(1));
    });

    test('length converges to independent Simpson integral', () {
      final want = _simpson((t) => q.tangentAt(t).length);
      expect(want, closeTo(14.789428575445926, 1e-10));
      expect(q.approxLength(segments: 10), closeTo(want, 0.04));
      expect(q.approxLength(segments: 100), closeTo(want, 0.0003));
      expect(q.approxLength(segments: 1000), closeTo(want, 4e-6));
    });

    test('a straight quadratic has its exact length with one segment', () {
      final line = QuadraticBezier(
        const CurvePoint(0, 0),
        const CurvePoint(5, 0),
        const CurvePoint(10, 0),
      );
      expect(line.approxLength(segments: 1), 10);
      expect(line.pointAtDistance(3, segments: 100).x, closeTo(3, 1e-9));
    });

    test('pointAtDistance clamps, is monotone, and hits half distance', () {
      final length = q.approxLength(segments: 1000);
      expect(q.pointAtDistance(-1), q.p0);
      expect(q.pointAtDistance(length + 1), q.p2);
      expect(q.pointAtDistance(double.infinity), q.p2);
      final mid = q.pointAtDistance(length / 2, segments: 1000);
      expect(mid.x, closeTo(5, 0.01));
      expect(mid.y, closeTo(5, 0.01));
      var previous = q.pointAtDistance(0).x;
      for (var i = 1; i <= 100; i++) {
        final p = q.pointAtDistance(length * i / 100, segments: 1000);
        expect(p.x, greaterThanOrEqualTo(previous - 1e-9));
        previous = p.x;
      }
    });

    test('samples includes both ends and is immutable', () {
      final s = q.samples(5);
      expect(s, [q.p0, q.pointAt(0.25), q.pointAt(0.5), q.pointAt(0.75), q.p2]);
      expect(() => s.add(q.p0), throwsUnsupportedError);
    });
  });

  group('cubic', () {
    final c = CubicBezier(
      const CurvePoint(0, 0),
      const CurvePoint(0, 10),
      const CurvePoint(10, 10),
      const CurvePoint(10, 0),
    );

    test('worked points, including ends and clamps', () {
      expect(c.pointAt(0), const CurvePoint(0, 0));
      expect(c.pointAt(0.25), const CurvePoint(1.5625, 5.625));
      expect(c.pointAt(0.5), const CurvePoint(5, 7.5));
      expect(c.pointAt(0.75), const CurvePoint(8.4375, 5.625));
      expect(c.pointAt(1), const CurvePoint(10, 0));
      expect(c.pointAt(-1), c.p0);
      expect(c.pointAt(2), c.p3);
    });

    test('translation preserves the cubic curve shape', () {
      final moved = CubicBezier(
        const CurvePoint(100, -30),
        const CurvePoint(100, -20),
        const CurvePoint(110, -20),
        const CurvePoint(110, -30),
      );
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final base = c.pointAt(t), shift = moved.pointAt(t);
        expect(shift.x - base.x, closeTo(100, 1e-12));
        expect(shift.y - base.y, closeTo(-30, 1e-12));
      }
      expect(
        moved.approxLength(segments: 500),
        closeTo(c.approxLength(segments: 500), 1e-9),
      );
    });

    test('tangent is the analytical derivative (hand values)', () {
      expect(c.tangentAt(0), const CurvePoint(0, 30));
      expect(c.tangentAt(0.5), const CurvePoint(15, 0));
      expect(c.tangentAt(1), const CurvePoint(0, -30));
    });

    test('length converges to independent Simpson integral', () {
      final want = _simpson((t) => c.tangentAt(t).length);
      expect(want, closeTo(20, 1e-10));
      expect(c.approxLength(segments: 10), closeTo(want, 0.1));
      expect(c.approxLength(segments: 100), closeTo(want, 0.001));
      expect(c.approxLength(segments: 1000), closeTo(want, 1e-5));
    });

    test('a straight cubic has exact length with one segment', () {
      final line = CubicBezier(
        const CurvePoint(0, 0),
        const CurvePoint(3, 0),
        const CurvePoint(7, 0),
        const CurvePoint(10, 0),
      );
      expect(line.approxLength(segments: 1), 10);
      expect(line.pointAtDistance(7, segments: 1000).x, closeTo(7, 1e-6));
    });

    test('pointAtDistance midpoint and endpoints', () {
      final length = c.approxLength(segments: 1000);
      expect(c.pointAtDistance(0), c.p0);
      expect(c.pointAtDistance(length), c.p3);
      final mid = c.pointAtDistance(length / 2, segments: 1000);
      expect(mid.x, closeTo(5, 0.01));
      expect(mid.y, closeTo(7.5, 0.01));
    });

    test('samples are evenly spaced in t and include endpoints', () {
      expect(c.samples(3), [c.p0, c.pointAt(0.5), c.p3]);
    });
  });

  group('degenerate curves', () {
    test(
      'all control points equal: zero length and stable pointAtDistance',
      () {
        const p = CurvePoint(7, -2);
        final q = QuadraticBezier(p, p, p);
        final c = CubicBezier(p, p, p, p);
        expect(q.approxLength(segments: 1), 0);
        expect(c.approxLength(segments: 1), 0);
        expect(q.pointAtDistance(0), p);
        expect(q.pointAtDistance(10), p);
        expect(c.pointAtDistance(0), p);
        expect(c.pointAtDistance(10), p);
        expect(q.tangentAt(0), const CurvePoint(0, 0));
        expect(c.tangentAt(0.5), const CurvePoint(0, 0));
      },
    );

    test('repeated points do not divide by zero', () {
      final q = QuadraticBezier(
        const CurvePoint(0, 0),
        const CurvePoint(0, 0),
        const CurvePoint(10, 0),
      );
      expect(q.approxLength(segments: 20), closeTo(10, 1e-9));
      final p = q.pointAtDistance(3, segments: 100);
      expect(p.x.isFinite && p.y.isFinite, isTrue);
    });
  });

  group('validation', () {
    test('non-finite control coordinates are ArgumentErrors', () {
      const a = CurvePoint(0, 0), b = CurvePoint(1, 1);
      for (final x in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
        1.0000001e12,
        -1.0000001e12,
      ]) {
        expect(
          () => QuadraticBezier(CurvePoint(x, 0), a, b),
          throwsArgumentError,
        );
        expect(
          () => CubicBezier(a, b, CurvePoint(x, 0), a),
          throwsArgumentError,
        );
      }
      expect(() => QuadraticBezier(a, b, a), returnsNormally);
      expect(
        () => QuadraticBezier(
          const CurvePoint(1e12, 0),
          const CurvePoint(0, 0),
          const CurvePoint(0, 0),
        ),
        returnsNormally,
      );
      expect(
        () => QuadraticBezier(
          const CurvePoint(1.0000001e12, 0),
          const CurvePoint(0, 0),
          const CurvePoint(0, 0),
        ),
        throwsArgumentError,
      );
    });

    test('segment count is bounded; samples count includes both ends', () {
      final q = QuadraticBezier(
        const CurvePoint(0, 0),
        const CurvePoint(1, 1),
        const CurvePoint(2, 0),
      );
      final c = CubicBezier(
        const CurvePoint(0, 0),
        const CurvePoint(1, 1),
        const CurvePoint(2, 1),
        const CurvePoint(3, 0),
      );
      for (final n in [0, -1, 1001, 1000000]) {
        expect(() => q.approxLength(segments: n), throwsArgumentError);
        expect(() => c.pointAtDistance(1, segments: n), throwsArgumentError);
      }
      for (final n in [0, 1, 1002]) {
        expect(() => q.samples(n), throwsArgumentError);
        expect(() => c.samples(n), throwsArgumentError);
      }
      expect(() => q.approxLength(segments: 1), returnsNormally);
      expect(() => c.approxLength(segments: 1000), returnsNormally);
      expect(q.samples(1001), hasLength(1001));
    });

    test('NaN distance is an ArgumentError; infinities clamp', () {
      final q = QuadraticBezier(
        const CurvePoint(0, 0),
        const CurvePoint(1, 2),
        const CurvePoint(2, 0),
      );
      final c = CubicBezier(
        const CurvePoint(0, 0),
        const CurvePoint(1, 2),
        const CurvePoint(2, 2),
        const CurvePoint(3, 0),
      );
      expect(() => q.pointAtDistance(double.nan), throwsArgumentError);
      expect(() => c.pointAtDistance(double.nan), throwsArgumentError);
      expect(c.pointAtDistance(double.negativeInfinity), c.p0);
      expect(c.pointAtDistance(double.infinity), c.p3);
    });
  });
}
