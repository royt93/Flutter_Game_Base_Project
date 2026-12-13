import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/collision_shapes.dart';

CollisionBox _b(double l, double t, double r, double b) =>
    CollisionBox(l, t, r, b);

void main() {
  group('CollisionBox construction', () {
    test('inverted or non-finite edges are ArgumentErrors', () {
      expect(() => _b(5, 0, 4, 1), throwsArgumentError);
      expect(() => _b(0, 5, 1, 4), throwsArgumentError);
      expect(() => _b(double.nan, 0, 1, 1), throwsArgumentError);
      expect(() => _b(0, double.infinity, 1, 1), throwsArgumentError);
      expect(() => _b(0, 0, double.infinity, 1), throwsArgumentError);
      expect(() => _b(0, 0, 1, double.nan), throwsArgumentError);
    });

    test('zero width or height is allowed', () {
      expect(() => _b(1, 1, 1, 5), returnsNormally);
      expect(() => _b(1, 1, 5, 1), returnsNormally);
    });

    test('helpers give the same box', () {
      expect(CollisionBox.fromLTWH(1, 2, 3, 4), _b(1, 2, 4, 6));
      expect(CollisionBox.fromCenter(5, 5, 4, 2), _b(3, 4, 7, 6));
      final b = _b(1, 2, 4, 6);
      expect([b.width, b.height, b.centerX, b.centerY], [3, 4, 2.5, 4]);
      expect(b.shifted(1, -1), _b(2, 1, 5, 5));
      expect(() => b.shifted(double.nan, 0), throwsArgumentError);
      expect(b.hashCode, _b(1, 2, 4, 6).hashCode);
    });
  });

  group('box contains', () {
    final b = _b(0, 0, 10, 10);
    test('half-open: left and top edges in, right and bottom edges out', () {
      expect(b.contains(0, 0), isTrue);
      expect(b.contains(5, 5), isTrue);
      expect(b.contains(9.999, 9.999), isTrue);
      expect(b.contains(10, 5), isFalse);
      expect(b.contains(5, 10), isFalse);
      expect(b.contains(-0.001, 5), isFalse);
      expect(b.contains(5, -0.001), isFalse);
    });

    test('a point on a shared edge belongs to exactly one neighbour', () {
      final a = _b(0, 0, 10, 10);
      final c = _b(10, 0, 20, 10);
      expect([a.contains(10, 5), c.contains(10, 5)], [false, true]);
    });

    test('non-finite points are ArgumentErrors', () {
      expect(() => b.contains(double.nan, 0), throwsArgumentError);
      expect(() => b.contains(0, double.infinity), throwsArgumentError);
    });
  });

  group('box intersects', () {
    final a = _b(0, 0, 10, 10);

    test('overlap, containment and separation', () {
      expect(a.intersects(_b(5, 5, 15, 15)), isTrue);
      expect(a.intersects(_b(2, 2, 3, 3)), isTrue);
      expect(a.intersects(_b(-5, -5, 20, 20)), isTrue);
      expect(a.intersects(_b(11, 0, 20, 10)), isFalse);
      expect(a.intersects(_b(0, 11, 10, 20)), isFalse);
    });

    test('touching edges and corners do not intersect', () {
      expect(a.intersects(_b(10, 0, 20, 10)), isFalse);
      expect(a.intersects(_b(-10, 0, 0, 10)), isFalse);
      expect(a.intersects(_b(0, 10, 10, 20)), isFalse);
      expect(a.intersects(_b(0, -10, 10, 0)), isFalse);
      expect(a.intersects(_b(10, 10, 20, 20)), isFalse);
    });

    test('a hair of overlap does intersect', () {
      expect(a.intersects(_b(9.999, 0, 20, 10)), isTrue);
    });

    test('it is symmetric and a degenerate box never intersects', () {
      final rnd = Random(1);
      for (var i = 0; i < 300; i++) {
        double r() => rnd.nextInt(20).toDouble();
        final p = _b(r(), r(), r() + 20, r() + 20);
        final q = _b(r(), r(), r() + 20, r() + 20);
        expect(p.intersects(q), q.intersects(p));
      }
      expect(a.intersects(_b(5, 0, 5, 10)), isFalse);
      expect(_b(5, 0, 5, 10).intersects(a), isFalse);
      expect(_b(5, 5, 5, 5).intersects(a), isFalse);
      // Zero height, positive width, and each side of the comparison.
      expect(_b(0, 5, 10, 5).intersects(a), isFalse);
      expect(a.intersects(_b(0, 5, 10, 5)), isFalse);
      expect(a.intersects(_b(5, 5, 5, 5)), isFalse);
      expect(_b(5, 0, 5, 10).intersects(_b(0, 5, 10, 5)), isFalse);
    });
  });

  group('pushOutOf', () {
    test('null when not overlapping', () {
      expect(_b(0, 0, 10, 10).pushOutOf(_b(10, 0, 20, 10)), isNull);
      expect(_b(0, 0, 10, 10).pushOutOf(_b(30, 30, 40, 40)), isNull);
    });

    test('pushes along the shorter axis, in the right direction', () {
      final wall = _b(10, 0, 20, 100);
      expect(_b(8, 40, 12, 44).pushOutOf(wall), const CollisionPush(-2, 0));
      expect(_b(18, 40, 22, 44).pushOutOf(wall), const CollisionPush(2, 0));
      final floor = _b(0, 50, 100, 60);
      expect(_b(40, 48, 44, 52).pushOutOf(floor), const CollisionPush(0, -2));
      expect(_b(40, 58, 44, 62).pushOutOf(floor), const CollisionPush(0, 2));
    });

    test('a tie goes to the horizontal axis', () {
      expect(
        _b(0, 0, 10, 10).pushOutOf(_b(8, 8, 20, 20)),
        const CollisionPush(-2, 0),
      );
    });

    test(
      'moving by the push separates them, and it is the smallest axis move',
      () {
        final rnd = Random(7);
        var overlapping = 0;
        for (var i = 0; i < 500; i++) {
          double r() => rnd.nextDouble() * 30;
          final p = _b(r(), r(), r() + 31, r() + 31);
          final q = _b(r(), r(), r() + 31, r() + 31);
          final push = p.pushOutOf(q);
          if (!p.intersects(q)) {
            expect(push, isNull);
            continue;
          }
          overlapping++;
          expect(push, isNotNull);
          final grow = 1 + 1e-9; // absorb floating point rounding
          expect(
            p.shifted(push!.dx * grow, push.dy * grow).intersects(q),
            isFalse,
            reason: '$p $q $push',
          );
          // An independent computation of the four separating distances.
          final smallest = [
            p.right - q.left,
            q.right - p.left,
            p.bottom - q.top,
            q.bottom - p.top,
          ].reduce(min);
          expect(
            push.dx.abs() + push.dy.abs(),
            closeTo(smallest, 1e-9),
            reason: 'not minimal: $p $q $push',
          );
          expect(push.dx == 0 || push.dy == 0, isTrue);
        }
        expect(overlapping, greaterThan(100));
      },
    );
  });

  group('CollisionCircle', () {
    test('construction', () {
      expect(() => CollisionCircle(0, 0, 0), throwsArgumentError);
      expect(() => CollisionCircle(0, 0, -1), throwsArgumentError);
      expect(() => CollisionCircle(double.nan, 0, 1), throwsArgumentError);
      expect(() => CollisionCircle(0, 0, double.infinity), throwsArgumentError);
      expect(CollisionCircle(1, 2, 3), CollisionCircle(1, 2, 3));
      expect(
        CollisionCircle(1, 2, 3).hashCode,
        CollisionCircle(1, 2, 3).hashCode,
      );
    });

    test('contains is strict at the rim', () {
      final c = CollisionCircle(0, 0, 5);
      expect(c.contains(0, 0), isTrue);
      expect(c.contains(4.99, 0), isTrue);
      expect(c.contains(5, 0), isFalse);
      expect(c.contains(3, 4), isFalse); // exactly on the rim
      expect(c.contains(3, 3.9), isTrue);
      expect(() => c.contains(double.nan, 0), throwsArgumentError);
    });

    test('circle against circle', () {
      final c = CollisionCircle(0, 0, 5);
      expect(c.intersectsCircle(CollisionCircle(8, 0, 5)), isTrue);
      expect(c.intersectsCircle(CollisionCircle(10, 0, 5)), isFalse);
      expect(c.intersectsCircle(CollisionCircle(10.01, 0, 5)), isFalse);
      expect(c.intersectsCircle(CollisionCircle(0, 0, 1)), isTrue);
      expect(c.intersectsCircle(CollisionCircle(6, 8, 5)), isFalse);
      expect(c.intersectsCircle(CollisionCircle(6, 7, 5)), isTrue);
    });

    test('circle against box: centre inside, edge, corner, touching', () {
      final box = _b(10, 10, 20, 20);
      expect(CollisionCircle(15, 15, 1).intersectsBox(box), isTrue);
      expect(CollisionCircle(25, 15, 6).intersectsBox(box), isTrue);
      expect(CollisionCircle(25, 15, 5).intersectsBox(box), isFalse);
      expect(CollisionCircle(25, 15, 4.9).intersectsBox(box), isFalse);
      // Corner: distance from (23, 24) to (20, 20) is 5.
      expect(CollisionCircle(23, 24, 5).intersectsBox(box), isFalse);
      expect(CollisionCircle(23, 24, 5.01).intersectsBox(box), isTrue);
      // Corner (20, 20) is 5.657 from (24, 24).
      expect(CollisionCircle(24, 24, 5.65).intersectsBox(box), isFalse);
      expect(CollisionCircle(24, 24, 5.66).intersectsBox(box), isTrue);
    });

    test('a huge circle around a small box intersects it', () {
      expect(CollisionCircle(0, 0, 100).intersectsBox(_b(1, 1, 2, 2)), isTrue);
    });

    test('a degenerate box never intersects', () {
      expect(
        CollisionCircle(5, 5, 100).intersectsBox(_b(5, 0, 5, 10)),
        isFalse,
      );
      expect(
        CollisionCircle(5, 5, 100).intersectsBox(_b(0, 5, 10, 5)),
        isFalse,
      );
    });

    test('matches a point-sampling reference', () {
      final rnd = Random(3);
      for (var i = 0; i < 300; i++) {
        double r() => rnd.nextDouble() * 20;
        final box = _b(r(), r(), r() + 25, r() + 25);
        final c = CollisionCircle(r() + 5, r() + 5, 1 + rnd.nextDouble() * 6);
        var sampled = false;
        for (var x = box.left; x < box.right && !sampled; x += 0.25) {
          for (var y = box.top; y < box.bottom; y += 0.25) {
            if (c.contains(x, y)) {
              sampled = true;
              break;
            }
          }
        }
        if (sampled) {
          expect(c.intersectsBox(box), isTrue, reason: '$c $box');
        }
        if (!c.intersectsBox(box)) {
          expect(sampled, isFalse, reason: '$c $box');
        }
      }
    });
  });

  group('CollisionSegment.firstHit', () {
    final box = _b(10, 10, 20, 20);

    test('through the box returns the entry fraction', () {
      expect(
        CollisionSegment(0, 15, 40, 15).firstHit(box),
        closeTo(0.25, 1e-12),
      );
      expect(
        CollisionSegment(40, 15, 0, 15).firstHit(box),
        closeTo(0.5 / 2 + 0.25, 1e-12),
      );
      expect(
        CollisionSegment(15, 0, 15, 40).firstHit(box),
        closeTo(0.25, 1e-12),
      );
    });

    test('starting inside returns 0', () {
      expect(CollisionSegment(15, 15, 100, 100).firstHit(box), 0);
      expect(CollisionSegment(15, 15, 15, 15).firstHit(box), 0);
    });

    test('too short, wrong way and far away return null', () {
      expect(CollisionSegment(0, 15, 9, 15).firstHit(box), isNull);
      expect(CollisionSegment(0, 15, 10, 15).firstHit(box), isNull);
      expect(CollisionSegment(0, 15, -40, 15).firstHit(box), isNull);
      expect(CollisionSegment(0, 0, 5, 5).firstHit(box), isNull);
      expect(CollisionSegment(0, 40, 40, 40).firstHit(box), isNull);
    });

    test('ends just inside the box', () {
      expect(
        CollisionSegment(0, 15, 10.5, 15).firstHit(box),
        closeTo(10 / 10.5, 1e-12),
      );
    });

    test('grazing an edge or a corner is not a hit', () {
      expect(CollisionSegment(0, 10, 40, 10).firstHit(box), isNull);
      expect(CollisionSegment(0, 20, 40, 20).firstHit(box), isNull);
      expect(CollisionSegment(10, 0, 10, 40).firstHit(box), isNull);
      // x + y = 20 touches only the corner (10, 10); x + y = 40 only (20, 20).
      expect(CollisionSegment(0, 20, 20, 0).firstHit(box), isNull);
      expect(CollisionSegment(15, 25, 25, 15).firstHit(box), isNull);
      // x + y = 30 runs through the middle of the box: that IS a hit.
      expect(
        CollisionSegment(5, 25, 25, 5).firstHit(box),
        closeTo(0.25, 1e-12),
      );
    });

    test('a diagonal that crosses the box', () {
      expect(
        CollisionSegment(0, 0, 30, 30).firstHit(box),
        closeTo(1 / 3, 1e-12),
      );
    });

    test('a degenerate box is never hit; NaN input is an ArgumentError', () {
      expect(CollisionSegment(0, 5, 20, 5).firstHit(_b(10, 0, 10, 10)), isNull);
      expect(() => CollisionSegment(double.nan, 0, 1, 1), throwsArgumentError);
      expect(
        () => CollisionSegment(0, 0, 1, double.infinity),
        throwsArgumentError,
      );
    });
  });

  group('sweepBox', () {
    final wall = _b(100, 0, 110, 200);

    test('free movement returns null', () {
      expect(sweepBox(_b(0, 50, 10, 60), 50, 0, wall), isNull);
      expect(sweepBox(_b(0, 50, 10, 60), 0, 0, wall), isNull);
      expect(sweepBox(_b(0, 50, 10, 60), -50, 0, wall), isNull);
    });

    test('stops exactly at the wall', () {
      // Right edge starts at 10, wall at 100: 90 free, then blocked.
      final t = sweepBox(_b(0, 50, 10, 60), 200, 0, wall)!;
      expect(t, closeTo(90 / 200, 1e-12));
    });

    test('a very fast move does not tunnel through a thin wall', () {
      final thin = _b(100, 0, 100.1, 200);
      final t = sweepBox(_b(0, 50, 10, 60), 5000, 0, thin);
      expect(t, isNotNull);
      expect(t, closeTo(90 / 5000, 1e-12));
    });

    test('already overlapping returns 0', () {
      expect(sweepBox(_b(95, 50, 105, 60), 10, 0, wall), 0);
      expect(sweepBox(_b(95, 50, 105, 60), 0, 0, wall), 0);
      expect(sweepBox(_b(95, 50, 105, 60), -10, 0, wall), 0);
    });

    test('touching: into the wall is blocked, away or sliding is free', () {
      final touching = _b(90, 50, 100, 60); // right edge exactly on the wall
      expect(sweepBox(touching, 10, 0, wall), 0);
      expect(sweepBox(touching, -10, 0, wall), isNull);
      expect(sweepBox(touching, 0, 30, wall), isNull);
      expect(sweepBox(touching, 0, -30, wall), isNull);
      expect(sweepBox(touching, 0, 0, wall), isNull);
    });

    test('a move past the end of a wall is free', () {
      expect(sweepBox(_b(0, 210, 10, 220), 200, 0, wall), isNull);
    });

    test('diagonal move that clips a corner and one that misses it', () {
      final block = _b(50, 50, 60, 60);
      expect(sweepBox(_b(0, 0, 10, 10), 100, 100, block), isNotNull);
      expect(sweepBox(_b(0, 0, 10, 10), 100, 20, block), isNull);
    });

    test('different sizes of the moving box matter', () {
      final small = sweepBox(_b(0, 50, 2, 52), 200, 0, wall)!;
      final big = sweepBox(_b(0, 50, 40, 90), 200, 0, wall)!;
      expect(small, closeTo(98 / 200, 1e-12));
      expect(big, closeTo(60 / 200, 1e-12));
    });

    test('degenerate obstacle and non-finite move', () {
      expect(sweepBox(_b(0, 0, 10, 10), 50, 0, _b(30, 0, 30, 20)), isNull);
      expect(
        () => sweepBox(_b(0, 0, 1, 1), double.nan, 0, wall),
        throwsArgumentError,
      );
      expect(
        () => sweepBox(_b(0, 0, 1, 1), 0, double.infinity, wall),
        throwsArgumentError,
      );
    });

    test('agrees with a brute-force step-by-step reference', () {
      final rnd = Random(11);
      const steps = 4000;
      var hits = 0, misses = 0;
      for (var i = 0; i < 600; i++) {
        double r(double s) => rnd.nextDouble() * s;
        final moving = CollisionBox.fromLTWH(
          r(60),
          r(60),
          2 + r(12),
          2 + r(12),
        );
        final obstacle = CollisionBox.fromLTWH(
          r(80),
          r(80),
          3 + r(25),
          3 + r(25),
        );
        final dx = (rnd.nextDouble() - 0.5) * 120;
        final dy = (rnd.nextDouble() - 0.5) * 120;
        final t = sweepBox(moving, dx, dy, obstacle);

        var bruteHit = false;
        for (var k = 0; k <= steps; k++) {
          if (moving
              .shifted(dx * k / steps, dy * k / steps)
              .intersects(obstacle)) {
            bruteHit = true;
            break;
          }
        }
        if (t == null) {
          expect(
            bruteHit,
            isFalse,
            reason: 'sweep said free: $moving $dx,$dy $obstacle',
          );
          misses++;
        } else {
          hits++;
          const e = 1e-6;
          if (t > 0) {
            expect(
              moving.shifted(dx * (t - e), dy * (t - e)).intersects(obstacle),
              isFalse,
              reason: 'overlapping before t=$t: $moving $dx,$dy $obstacle',
            );
          } else {
            expect(moving.intersects(obstacle), isTrue);
          }
          if (t + e <= 1) {
            expect(
              moving.shifted(dx * (t + e), dy * (t + e)).intersects(obstacle),
              isTrue,
              reason: 'not overlapping after t=$t: $moving $dx,$dy $obstacle',
            );
          }
        }
      }
      expect(hits, greaterThan(50));
      expect(misses, greaterThan(50));
    });
  });
}
