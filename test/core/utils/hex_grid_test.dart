import 'dart:collection';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/hex_grid.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

List<HexPoint> _line(HexPoint a, HexPoint b) =>
    (a.lineTo(b) as SdkSuccess<List<HexPoint>>).value;

HexPoint _cell(HexLayout l, double x, double y) =>
    (l.fromPixel(x, y) as SdkSuccess<HexPoint>).value;

List<(int, int)> _qr(Iterable<HexPoint> c) => [for (final p in c) (p.q, p.r)];

// Plain breadth-first search over neighbours: how many steps between cells.
int _bfsDistance(HexPoint a, HexPoint b) {
  final seen = <HexPoint>{a};
  final queue = Queue<(HexPoint, int)>()..add((a, 0));
  while (queue.isNotEmpty) {
    final (p, d) = queue.removeFirst();
    if (p == b) return d;
    for (final n in p.neighbors()) {
      if (seen.add(n)) queue.add((n, d + 1));
    }
  }
  throw StateError('unreachable');
}

// The cell whose centre is nearest to a pixel, by trying every cell near the
// answer: hexagons are exactly the nearest-centre areas, so this is a separate
// way to get the same result as fromPixel.
HexPoint _nearestCentre(HexLayout l, double x, double y, HexPoint around) {
  HexPoint? best;
  var bestD = double.infinity;
  for (var q = around.q - 3; q <= around.q + 3; q++) {
    for (var r = around.r - 3; r <= around.r + 3; r++) {
      final c = HexPoint(q, r);
      final (cx, cy) = l.toPixel(c);
      final d = (cx - x) * (cx - x) + (cy - y) * (cy - y);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
  }
  return best!;
}

void main() {
  group('HexPoint basics', () {
    test('equality, hash and text', () {
      expect(HexPoint(1, 2), HexPoint(1, 2));
      expect(HexPoint(1, 2).hashCode, HexPoint(1, 2).hashCode);
      expect(HexPoint(1, 2), isNot(HexPoint(2, 1)));
      expect(HexPoint(1, 2), isNot(HexPoint(1, 3)));
      expect(HexPoint(-1, 2).toString(), 'HexPoint(-1, 2)');
      expect({HexPoint(1, 2), HexPoint(1, 2), HexPoint(0, 0)}.length, 2);
    });

    test('the coordinate limit is exactly 2^30', () {
      const lim = 1 << 30;
      expect(() => HexPoint(lim, -lim), returnsNormally);
      expect(() => HexPoint(lim + 1, 0), throwsArgumentError);
      expect(() => HexPoint(-lim - 1, 0), throwsArgumentError);
      expect(() => HexPoint(0, lim + 1), throwsArgumentError);
      expect(() => HexPoint(0, -lim - 1), throwsArgumentError);
    });

    test('neighbours of the origin come in the documented order', () {
      expect(_qr(HexPoint(0, 0).neighbors()), [
        (1, 0),
        (0, 1),
        (-1, 1),
        (-1, 0),
        (0, -1),
        (1, -1),
      ]);
      expect(HexPoint.directions.length, 6);
    });

    test('neighbours are six different cells one step away, and mutual', () {
      final rnd = Random(1);
      for (var i = 0; i < 200; i++) {
        final p = HexPoint(rnd.nextInt(2001) - 1000, rnd.nextInt(2001) - 1000);
        final ns = p.neighbors();
        expect(ns.toSet().length, 6);
        for (final n in ns) {
          expect(p.distanceTo(n), 1);
          expect(n.neighbors(), contains(p));
        }
      }
    });

    test('neighbours at the edge of the range still work', () {
      const lim = 1 << 30;
      final ns = HexPoint(lim, lim).neighbors();
      expect(ns.length, 6);
      expect(_qr(ns).first, (lim + 1, lim));
      expect(_qr(ns).last, (lim + 1, lim - 1));
      expect(HexPoint(lim, lim).distanceTo(ns[0]), 1);
    });
  });

  group('distance', () {
    test('worked values', () {
      expect(HexPoint(0, 0).distanceTo(HexPoint(0, 0)), 0);
      expect(HexPoint(0, 0).distanceTo(HexPoint(2, -1)), 2);
      expect(HexPoint(0, 0).distanceTo(HexPoint(3, -3)), 3);
      expect(HexPoint(1, 1).distanceTo(HexPoint(-2, 2)), 3);
      expect(HexPoint(0, 0).distanceTo(HexPoint(3, 3)), 6);
      expect(HexPoint(-4, 0).distanceTo(HexPoint(4, 0)), 8);
    });

    test('equals the number of neighbour steps (separate search)', () {
      final rnd = Random(2);
      for (var i = 0; i < 150; i++) {
        final a = HexPoint(rnd.nextInt(7) - 3, rnd.nextInt(7) - 3);
        final b = HexPoint(rnd.nextInt(13) - 6, rnd.nextInt(13) - 6);
        expect(a.distanceTo(b), _bfsDistance(a, b), reason: '$a -> $b');
      }
    });

    test('symmetric, zero only for the same cell, triangle inequality', () {
      final rnd = Random(3);
      HexPoint any() =>
          HexPoint(rnd.nextInt(401) - 200, rnd.nextInt(401) - 200);
      for (var i = 0; i < 2000; i++) {
        final a = any(), b = any(), c = any();
        expect(a.distanceTo(b), b.distanceTo(a));
        expect(a.distanceTo(b) == 0, a == b);
        expect(
          a.distanceTo(c),
          lessThanOrEqualTo(a.distanceTo(b) + b.distanceTo(c)),
        );
      }
    });

    test('very far cells do not overflow', () {
      const lim = 1 << 30;
      expect(HexPoint(-lim, lim).distanceTo(HexPoint(lim, -lim)), 2 * lim);
      expect(HexPoint(-lim, -lim).distanceTo(HexPoint(lim, lim)), 4 * lim);
    });
  });

  group('lineTo', () {
    test('worked lines', () {
      expect(_qr(_line(HexPoint(0, 0), HexPoint(0, 0))), [(0, 0)]);
      expect(_qr(_line(HexPoint(0, 0), HexPoint(3, 0))), [
        (0, 0),
        (1, 0),
        (2, 0),
        (3, 0),
      ]);
      expect(_qr(_line(HexPoint(0, 0), HexPoint(0, -3))), [
        (0, 0),
        (0, -1),
        (0, -2),
        (0, -3),
      ]);
      expect(_qr(_line(HexPoint(0, 0), HexPoint(3, -3))), [
        (0, 0),
        (1, -1),
        (2, -2),
        (3, -3),
      ]);
    });

    test('a line along an edge breaks the tie the same way both ways', () {
      // The straight line passes exactly between (1, -1) and (1, 0).
      expect(_qr(_line(HexPoint(0, 0), HexPoint(2, -1))), [
        (0, 0),
        (1, 0),
        (2, -1),
      ]);
      expect(_qr(_line(HexPoint(2, -1), HexPoint(0, 0))), [
        (2, -1),
        (1, 0),
        (0, 0),
      ]);
    });

    test('ends, length and touching cells (random pairs)', () {
      final rnd = Random(4);
      for (var i = 0; i < 1500; i++) {
        final a = HexPoint(rnd.nextInt(81) - 40, rnd.nextInt(81) - 40);
        final b = HexPoint(rnd.nextInt(81) - 40, rnd.nextInt(81) - 40);
        final line = _line(a, b);
        expect(line.first, a);
        expect(line.last, b);
        expect(line.length, a.distanceTo(b) + 1, reason: '$a -> $b');
        for (var k = 1; k < line.length; k++) {
          expect(line[k - 1].distanceTo(line[k]), 1, reason: '$a -> $b at $k');
        }
        expect(line.toSet().length, line.length);
      }
    });

    test('each cell is the one nearest the straight line (separate check)', () {
      final layout = HexLayout(pointy: true, size: 10);
      final rnd = Random(5);
      for (var i = 0; i < 300; i++) {
        final a = HexPoint(rnd.nextInt(41) - 20, rnd.nextInt(41) - 20);
        final b = HexPoint(rnd.nextInt(41) - 20, rnd.nextInt(41) - 20);
        final line = _line(a, b);
        final (ax, ay) = layout.toPixel(a);
        final (bx, by) = layout.toPixel(b);
        final n = line.length - 1;
        for (var k = 0; k <= n; k++) {
          final t = n == 0 ? 0.0 : k / n;
          final x = ax + (bx - ax) * t, y = ay + (by - ay) * t;
          final want = _nearestCentre(layout, x, y, line[k]);
          if (want == line[k]) continue;
          // A tie along an edge may go either way: both must be equally near.
          final (wx, wy) = layout.toPixel(want);
          final (gx, gy) = layout.toPixel(line[k]);
          final dw = (wx - x) * (wx - x) + (wy - y) * (wy - y);
          final dg = (gx - x) * (gx - x) + (gy - y) * (gy - y);
          expect((dw - dg).abs(), lessThan(1e-4), reason: '$a -> $b at $k');
        }
      }
    });

    test('the list cannot be changed', () {
      expect(
        () => _line(HexPoint(0, 0), HexPoint(2, 0)).add(HexPoint(9, 9)),
        throwsUnsupportedError,
      );
    });

    test('the line limit is exactly 2^20 cells', () {
      expect(
        HexPoint(0, 0).lineTo(HexPoint(1048576, 0)),
        isA<SdkFailure<List<HexPoint>>>(),
      );
      final ok = _line(HexPoint(0, 0), HexPoint(1048575, 0));
      expect(ok.length, 1048576);
      expect(HexPoint.maxLineLength, 1048576);
    });

    test('a very long line is a validation failure, not a hang', () {
      final r = HexPoint(0, 0).lineTo(HexPoint(HexPoint.maxLineLength, 0));
      expect(r, isA<SdkFailure<List<HexPoint>>>());
      expect((r as SdkFailure<List<HexPoint>>).kind, SdkErrorKind.validation);
      expect(
        HexPoint(0, 0).lineTo(HexPoint(HexPoint.maxLineLength - 1, 0)),
        isA<SdkSuccess<List<HexPoint>>>(),
      );
    });
  });

  group('HexLayout', () {
    test('bad sizes are ArgumentErrors', () {
      for (final s in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => HexLayout(pointy: true, size: s), throwsArgumentError);
      }
      expect(() => HexLayout(pointy: false, size: 1e-9), returnsNormally);
    });

    test('pointy-top centres (worked by hand, size 10)', () {
      final l = HexLayout(pointy: true, size: 10);
      void at(HexPoint p, double x, double y) {
        final (px, py) = l.toPixel(p);
        expect(px, closeTo(x, 1e-9), reason: '$p x');
        expect(py, closeTo(y, 1e-9), reason: '$p y');
      }

      at(HexPoint(0, 0), 0, 0);
      at(HexPoint(1, 0), 10 * sqrt(3), 0);
      at(HexPoint(0, 1), 5 * sqrt(3), 15);
      at(HexPoint(-1, 1), -5 * sqrt(3), 15);
      at(HexPoint(0, -2), -10 * sqrt(3), -30);
    });

    test('flat-top centres (worked by hand, size 10)', () {
      final l = HexLayout(pointy: false, size: 10);
      void at(HexPoint p, double x, double y) {
        final (px, py) = l.toPixel(p);
        expect(px, closeTo(x, 1e-9), reason: '$p x');
        expect(py, closeTo(y, 1e-9), reason: '$p y');
      }

      at(HexPoint(0, 0), 0, 0);
      at(HexPoint(1, 0), 15, 5 * sqrt(3));
      at(HexPoint(0, 1), 0, 10 * sqrt(3));
      at(HexPoint(2, -1), 30, 0);
    });

    test('the distance between neighbour centres is sqrt(3) * size', () {
      for (final pointy in [true, false]) {
        final l = HexLayout(pointy: pointy, size: 7.5);
        final (cx, cy) = l.toPixel(HexPoint(3, -2));
        for (final n in HexPoint(3, -2).neighbors()) {
          final (nx, ny) = l.toPixel(n);
          final d = sqrt((nx - cx) * (nx - cx) + (ny - cy) * (ny - cy));
          expect(d, closeTo(7.5 * sqrt(3), 1e-9));
        }
      }
    });

    test('a centre maps back to its own cell', () {
      for (final pointy in [true, false]) {
        for (final size in [0.5, 1.0, 33.3]) {
          final l = HexLayout(pointy: pointy, size: size);
          for (var q = -25; q <= 25; q++) {
            for (var r = -25; r <= 25; r++) {
              final p = HexPoint(q, r);
              final (x, y) = l.toPixel(p);
              expect(_cell(l, x, y), p, reason: '$pointy $size $p');
            }
          }
        }
      }
    });

    test('any point near a centre belongs to that cell', () {
      final rnd = Random(6);
      for (final pointy in [true, false]) {
        final l = HexLayout(pointy: pointy, size: 12);
        // Inside the circle that fits in the hexagon (radius sqrt(3)/2 * size).
        const inner = 12 * 0.8660254037844386 * 0.99;
        for (var i = 0; i < 2000; i++) {
          final p = HexPoint(rnd.nextInt(61) - 30, rnd.nextInt(61) - 30);
          final (cx, cy) = l.toPixel(p);
          final a = rnd.nextDouble() * 2 * pi;
          final d = rnd.nextDouble() * inner;
          expect(_cell(l, cx + d * cos(a), cy + d * sin(a)), p);
        }
      }
    });

    test('every pixel goes to the nearest centre (separate check)', () {
      final rnd = Random(7);
      for (final pointy in [true, false]) {
        final l = HexLayout(pointy: pointy, size: 9);
        for (var i = 0; i < 4000; i++) {
          final x = rnd.nextDouble() * 600 - 300;
          final y = rnd.nextDouble() * 600 - 300;
          final got = _cell(l, x, y);
          final want = _nearestCentre(l, x, y, got);
          if (got == want) continue;
          final (gx, gy) = l.toPixel(got);
          final (wx, wy) = l.toPixel(want);
          final dg = (gx - x) * (gx - x) + (gy - y) * (gy - y);
          final dw = (wx - x) * (wx - x) + (wy - y) * (wy - y);
          expect((dg - dw).abs(), lessThan(1e-6), reason: '$pointy ($x, $y)');
        }
      }
    });

    test('negative pixels and the origin', () {
      final l = HexLayout(pointy: true, size: 10);
      expect(_cell(l, 0, 0), HexPoint(0, 0));
      expect(_cell(l, -17.3, 0), HexPoint(-1, 0));
      expect(_cell(l, 0, -30), HexPoint(1, -2));
    });

    test('bad pixels are validation failures, never a throw', () {
      for (final pointy in [true, false]) {
        final l = HexLayout(pointy: pointy, size: 10);
        for (final (x, y) in [
          (double.nan, 0.0),
          (0.0, double.nan),
          (double.infinity, 0.0),
          (0.0, double.negativeInfinity),
          (1e300, 0.0),
          (0.0, 1e300),
          (1e300, 1e300),
          (double.infinity, double.infinity),
          (double.infinity, double.negativeInfinity),
          (double.nan, double.nan),
          (1e12, 0.0),
          (0.0, 1e12),
        ]) {
          final r = l.fromPixel(x, y);
          expect(r, isA<SdkFailure<HexPoint>>(), reason: '$pointy $x, $y');
          expect((r as SdkFailure<HexPoint>).kind, SdkErrorKind.validation);
        }
      }
    });

    test('the far limit: just inside works, just outside is refused', () {
      final l = HexLayout(pointy: false, size: 1);
      const lim = 1 << 30;
      // Flat-top: x = 1.5 * q
      expect(l.fromPixel(1.5 * (lim - 1), 0), isA<SdkSuccess<HexPoint>>());
      expect(l.fromPixel(1.5 * (lim + 10), 0), isA<SdkFailure<HexPoint>>());
    });
  });
}
