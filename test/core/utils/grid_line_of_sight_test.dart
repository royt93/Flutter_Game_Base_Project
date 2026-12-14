import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_line_of_sight.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

List<GridPoint> _line(GridPoint a, GridPoint b) =>
    (lineBetween(a, b) as SdkSuccess<List<GridPoint>>).value;

List<(int, int)> _xy(List<GridPoint> l) => [for (final p in l) (p.x, p.y)];

// '#' is a wall, anything else is open.
Grid<bool> _walls(List<String> rows) => Grid.fromRows([
  for (final r in rows) r.split('').map((c) => c == '#').toList(),
]);

bool _see(Grid<bool> g, GridPoint a, GridPoint b) =>
    (hasLineOfSight(g, a, b, isOpaque: (w) => w) as SdkSuccess<bool>).value;

Set<GridPoint> _visible(Grid<bool> g, GridPoint o, int r) =>
    (visibleCells(g, o, radius: r, isOpaque: (w) => w)
            as SdkSuccess<Set<GridPoint>>)
        .value;

void _expectValidation(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

void main() {
  group('lineBetween', () {
    test('one cell when both ends are the same', () {
      expect(_xy(_line(const GridPoint(3, 4), const GridPoint(3, 4))), [
        (3, 4),
      ]);
    });

    test('straight lines in the four directions', () {
      expect(_xy(_line(const GridPoint(1, 1), const GridPoint(1, 4))), [
        (1, 1),
        (1, 2),
        (1, 3),
        (1, 4),
      ]);
      expect(_xy(_line(const GridPoint(1, 4), const GridPoint(1, 1))), [
        (1, 4),
        (1, 3),
        (1, 2),
        (1, 1),
      ]);
      expect(_xy(_line(const GridPoint(0, 2), const GridPoint(3, 2))), [
        (0, 2),
        (1, 2),
        (2, 2),
        (3, 2),
      ]);
      expect(_xy(_line(const GridPoint(3, 2), const GridPoint(0, 2))), [
        (3, 2),
        (2, 2),
        (1, 2),
        (0, 2),
      ]);
    });

    test('diagonals', () {
      expect(_xy(_line(const GridPoint(0, 0), const GridPoint(3, 3))), [
        (0, 0),
        (1, 1),
        (2, 2),
        (3, 3),
      ]);
      expect(_xy(_line(const GridPoint(3, 0), const GridPoint(0, 3))), [
        (3, 0),
        (2, 1),
        (1, 2),
        (0, 3),
      ]);
    });

    test('known lines (worked out by hand, all octants)', () {
      expect(_xy(_line(const GridPoint(0, 0), const GridPoint(5, 2))), [
        (0, 0),
        (1, 0),
        (2, 1),
        (3, 1),
        (4, 2),
        (5, 2),
      ]);
      expect(_xy(_line(const GridPoint(6, 1), const GridPoint(0, 3))), [
        (6, 1),
        (5, 1),
        (4, 2),
        (3, 2),
        (2, 2),
        (1, 3),
        (0, 3),
      ]);
      expect(_xy(_line(const GridPoint(0, 0), const GridPoint(7, -3))), [
        (0, 0),
        (1, 0),
        (2, -1),
        (3, -1),
        (4, -2),
        (5, -2),
        (6, -3),
        (7, -3),
      ]);
      expect(_xy(_line(const GridPoint(2, 0), const GridPoint(0, 5))), [
        (2, 0),
        (2, 1),
        (1, 2),
        (1, 3),
        (0, 4),
        (0, 5),
      ]);
    });

    test('a line that passes exactly between two cells (tie rule)', () {
      expect(_xy(_line(const GridPoint(0, 0), const GridPoint(2, 1))), [
        (0, 0),
        (1, 1),
        (2, 1),
      ]);
      expect(_xy(_line(const GridPoint(2, 1), const GridPoint(0, 0))), [
        (2, 1),
        (1, 0),
        (0, 0),
      ]);
    });

    test('the coordinate limit is exactly +/-2^30 (single-cell lines)', () {
      const lim = 1 << 30;
      for (final v in [lim, -lim]) {
        expect(_line(GridPoint(v, 0), GridPoint(v, 0)).length, 1);
        expect(_line(GridPoint(0, v), GridPoint(0, v)).length, 1);
      }
      for (final v in [lim + 1, -lim - 1]) {
        _expectValidation(lineBetween(GridPoint(v, 0), GridPoint(v, 0)));
        _expectValidation(lineBetween(GridPoint(0, v), GridPoint(0, v)));
        _expectValidation(lineBetween(const GridPoint(0, 0), GridPoint(v, v)));
      }
    });

    test('every line: ends, length, touching cells, near the true line', () {
      final rnd = Random(21);
      for (var i = 0; i < 3000; i++) {
        final a = GridPoint(rnd.nextInt(41) - 20, rnd.nextInt(41) - 20);
        final b = GridPoint(rnd.nextInt(41) - 20, rnd.nextInt(41) - 20);
        final line = _line(a, b);
        final dx = (b.x - a.x).abs();
        final dy = (b.y - a.y).abs();
        final major = max(dx, dy);
        expect(line.first, a, reason: '$a -> $b');
        expect(line.last, b, reason: '$a -> $b');
        expect(line.length, major + 1, reason: '$a -> $b');
        for (var k = 1; k < line.length; k++) {
          final step = max(
            (line[k].x - line[k - 1].x).abs(),
            (line[k].y - line[k - 1].y).abs(),
          );
          expect(step, 1, reason: 'gap in $a -> $b at $k');
        }
        if (major == 0) continue;
        for (var k = 0; k <= major; k++) {
          final t = k / major;
          final ex = a.x + (b.x - a.x) * t;
          final ey = a.y + (b.y - a.y) * t;
          expect(
            (line[k].x - ex).abs(),
            lessThanOrEqualTo(0.5 + 1e-9),
            reason: '$a -> $b at $k',
          );
          expect(
            (line[k].y - ey).abs(),
            lessThanOrEqualTo(0.5 + 1e-9),
            reason: '$a -> $b at $k',
          );
        }
      }
    });

    test('a straight or exactly diagonal line is the same both ways', () {
      for (final (a, b) in [
        (const GridPoint(0, 0), const GridPoint(0, 7)),
        (const GridPoint(2, 5), const GridPoint(9, 5)),
        (const GridPoint(0, 0), const GridPoint(6, 6)),
        (const GridPoint(6, 0), const GridPoint(0, 6)),
      ]) {
        expect(_line(b, a), _line(a, b).reversed.toList());
      }
    });

    test(
      'NOT promised symmetric: (0,0)->(1,2) and back use different cells',
      () {
        final there = _xy(_line(const GridPoint(0, 0), const GridPoint(1, 2)));
        final back = _xy(_line(const GridPoint(1, 2), const GridPoint(0, 0)));
        expect(there, [(0, 0), (1, 1), (1, 2)]);
        expect(back, [(1, 2), (0, 1), (0, 0)]);
      },
    );

    test('the returned list cannot be changed', () {
      final l = _line(const GridPoint(0, 0), const GridPoint(3, 0));
      expect(() => l.add(const GridPoint(9, 9)), throwsUnsupportedError);
    });

    test('limits: far coordinates and very long lines fail, never throw', () {
      _expectValidation(
        lineBetween(const GridPoint(0, 0), const GridPoint((1 << 30) + 1, 0)),
      );
      _expectValidation(
        lineBetween(const GridPoint(-(1 << 30) - 1, 0), const GridPoint(0, 0)),
      );
      _expectValidation(
        lineBetween(const GridPoint(0, 0), const GridPoint(0, (1 << 30) + 1)),
      );
      _expectValidation(
        lineBetween(const GridPoint(0, (1 << 30) + 1), const GridPoint(0, 0)),
      );
      _expectValidation(
        lineBetween(const GridPoint(0, 0), const GridPoint(maxLineLength, 0)),
      );
      _expectValidation(
        lineBetween(const GridPoint(0, 0), const GridPoint(0, maxLineLength)),
      );
      final longest = _line(
        const GridPoint(0, 0),
        const GridPoint(maxLineLength - 1, 0),
      );
      expect(longest.length, maxLineLength);
    });
  });

  group('hasLineOfSight', () {
    final open = _walls(['.....', '.....', '.....', '.....', '.....']);

    test('an open board sees everything, including itself', () {
      for (var y = 0; y < 5; y++) {
        for (var x = 0; x < 5; x++) {
          expect(_see(open, const GridPoint(2, 2), GridPoint(x, y)), isTrue);
        }
      }
    });

    test('a wall in between blocks, a wall beside does not', () {
      final g = _walls(['.....', '..#..', '.....']);
      expect(_see(g, const GridPoint(0, 1), const GridPoint(4, 1)), isFalse);
      expect(_see(g, const GridPoint(0, 0), const GridPoint(4, 0)), isTrue);
      expect(_see(g, const GridPoint(0, 2), const GridPoint(4, 2)), isTrue);
    });

    test('the wall itself is visible, what is behind it is not', () {
      final g = _walls(['.....', '..#..', '.....']);
      expect(_see(g, const GridPoint(0, 1), const GridPoint(2, 1)), isTrue);
      expect(_see(g, const GridPoint(0, 1), const GridPoint(3, 1)), isFalse);
    });

    test('standing inside a wall does not blind you', () {
      final g = _walls(['#....']);
      expect(_see(g, const GridPoint(0, 0), const GridPoint(4, 0)), isTrue);
    });

    test('neighbours are always visible, even if both are walls', () {
      final g = _walls(['##']);
      expect(_see(g, const GridPoint(0, 0), const GridPoint(1, 0)), isTrue);
      final d = _walls(['##', '##']);
      expect(_see(d, const GridPoint(0, 0), const GridPoint(1, 1)), isTrue);
    });

    test('a wall on the diagonal blocks the diagonal', () {
      final g = _walls(['...', '.#.', '...']);
      expect(_see(g, const GridPoint(0, 0), const GridPoint(2, 2)), isFalse);
      expect(_see(g, const GridPoint(2, 0), const GridPoint(0, 2)), isFalse);
    });

    test(
      'NOT promised symmetric: a case where one side sees, the other not',
      () {
        final g = _walls(['...', '#..', '...']);
        // (0,0)->(1,2) goes through (1,1); (1,2)->(0,0) goes through (0,1).
        expect(_see(g, const GridPoint(0, 0), const GridPoint(1, 2)), isTrue);
        expect(_see(g, const GridPoint(1, 2), const GridPoint(0, 0)), isFalse);
      },
    );

    test('uses the cell value, so any cell type works', () {
      final g = Grid<String>.fromRows([
        ['a', 'glass', 'b'],
      ]);
      final r = hasLineOfSight(
        g,
        const GridPoint(0, 0),
        const GridPoint(2, 0),
        isOpaque: (c) => c == 'brick',
      );
      expect((r as SdkSuccess<bool>).value, isTrue);
      final r2 = hasLineOfSight(
        g,
        const GridPoint(0, 0),
        const GridPoint(2, 0),
        isOpaque: (c) => c == 'glass',
      );
      expect((r2 as SdkSuccess<bool>).value, isFalse);
    });

    test('points outside the grid are validation failures', () {
      for (final p in [
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
        const GridPoint(5, 0),
        const GridPoint(0, 5),
      ]) {
        _expectValidation(
          hasLineOfSight(open, p, const GridPoint(0, 0), isOpaque: (w) => w),
        );
        _expectValidation(
          hasLineOfSight(open, const GridPoint(0, 0), p, isOpaque: (w) => w),
        );
      }
    });
  });

  group('visibleCells', () {
    test('radius 0 and a 1x1 grid see only the origin', () {
      expect(_visible(_walls(['...']), const GridPoint(1, 0), 0), {
        const GridPoint(1, 0),
      });
      expect(_visible(_walls(['.']), const GridPoint(0, 0), 5), {
        const GridPoint(0, 0),
      });
    });

    test('an open board shows the square around you, cut at the edges', () {
      final g = _walls(['.....', '.....', '.....', '.....', '.....']);
      expect(_visible(g, const GridPoint(2, 2), 1).length, 9);
      expect(_visible(g, const GridPoint(0, 0), 2).length, 9);
      expect(_visible(g, const GridPoint(4, 4), 1).length, 4);
      expect(_visible(g, const GridPoint(2, 2), 100).length, 25);
      expect(_visible(g, const GridPoint(0, 0), 1), {
        const GridPoint(0, 0),
        const GridPoint(1, 0),
        const GridPoint(0, 1),
        const GridPoint(1, 1),
      });
    });

    test('a wall is seen, the cells behind it are not', () {
      final g = _walls(['.......', '..#....', '.......']);
      final v = _visible(g, const GridPoint(0, 1), 6);
      expect(v.contains(const GridPoint(2, 1)), isTrue);
      expect(v.contains(const GridPoint(3, 1)), isFalse);
      expect(v.contains(const GridPoint(6, 1)), isFalse);
      expect(v.contains(const GridPoint(3, 0)), isTrue);
      expect(
        v.contains(const GridPoint(6, 0)),
        isFalse,
      ); // line grazes the wall
    });

    test('a wall right next to you hides what is behind but not the sides', () {
      final g = _walls(['.....', '.#...', '.....']);
      final v = _visible(g, const GridPoint(0, 1), 4);
      expect(v.contains(const GridPoint(1, 1)), isTrue);
      expect(v.contains(const GridPoint(2, 1)), isFalse);
      expect(v.contains(const GridPoint(0, 0)), isTrue);
      expect(v.contains(const GridPoint(1, 0)), isTrue);
      expect(v.contains(const GridPoint(1, 2)), isTrue);
    });

    test('a walled-in origin still sees itself and its neighbours', () {
      final g = _walls(['###', '#.#', '###']);
      final v = _visible(g, const GridPoint(1, 1), 3);
      expect(v.length, 9);
    });

    test('radius is square: the corner of the square is included', () {
      final g = _walls(['.....', '.....', '.....', '.....', '.....']);
      expect(
        _visible(g, const GridPoint(0, 0), 3).contains(const GridPoint(3, 3)),
        isTrue,
      );
      expect(
        _visible(g, const GridPoint(0, 0), 3).contains(const GridPoint(4, 0)),
        isFalse,
      );
    });

    test('agrees with hasLineOfSight for every cell (random boards)', () {
      final rnd = Random(77);
      for (var run = 0; run < 120; run++) {
        final w = 1 + rnd.nextInt(12);
        final h = 1 + rnd.nextInt(12);
        final g = Grid<bool>.generate(w, h, (_) => rnd.nextInt(100) < 25);
        final origin = GridPoint(rnd.nextInt(w), rnd.nextInt(h));
        final radius = rnd.nextInt(8);
        final got = _visible(g, origin, radius);
        final expected = <GridPoint>{};
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            final c = GridPoint(x, y);
            if ((x - origin.x).abs() <= radius &&
                (y - origin.y).abs() <= radius &&
                _see(g, origin, c)) {
              expected.add(c);
            }
          }
        }
        expect(got, expected, reason: 'run $run');
        expect(got.contains(origin), isTrue);
      }
    });

    test('with no walls nothing is hidden, whatever the board (random)', () {
      final rnd = Random(5);
      for (var run = 0; run < 60; run++) {
        final w = 1 + rnd.nextInt(10);
        final h = 1 + rnd.nextInt(10);
        final g = Grid<bool>.filled(w, h, false);
        final o = GridPoint(rnd.nextInt(w), rnd.nextInt(h));
        final r = rnd.nextInt(6);
        final minX = max(0, o.x - r), maxX = min(w - 1, o.x + r);
        final minY = max(0, o.y - r), maxY = min(h - 1, o.y + r);
        expect(_visible(g, o, r).length, (maxX - minX + 1) * (maxY - minY + 1));
      }
    });

    test('a bad origin or radius is a validation failure', () {
      final g = _walls(['...', '...']);
      for (final o in [
        const GridPoint(-1, 0),
        const GridPoint(3, 0),
        const GridPoint(0, 2),
        const GridPoint(0, -1),
      ]) {
        _expectValidation(visibleCells(g, o, radius: 1, isOpaque: (w) => w));
      }
      _expectValidation(
        visibleCells(g, const GridPoint(0, 0), radius: -1, isOpaque: (w) => w),
      );
      _expectValidation(
        visibleCells(
          g,
          const GridPoint(0, 0),
          radius: maxVisibleRadius + 1,
          isOpaque: (w) => w,
        ),
      );
      expect(
        visibleCells(
          g,
          const GridPoint(0, 0),
          radius: maxVisibleRadius,
          isOpaque: (w) => w,
        ),
        isA<SdkSuccess<Set<GridPoint>>>(),
      );
    });

    test('the largest radius on a big board stays quick enough', () {
      final g = Grid<bool>.generate(
        300,
        300,
        (p) => (p.x * 7 + p.y * 13) % 11 == 0,
      );
      final sw = Stopwatch()..start();
      final v = _visible(g, const GridPoint(150, 150), maxVisibleRadius);
      sw.stop();
      expect(v, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(5000));
    });
  });
}
