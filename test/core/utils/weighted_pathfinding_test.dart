import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

// A cell is a cost; null is a wall.
Grid<int?> _g(List<List<int?>> rows) => Grid<int?>.fromRows(rows);

WeightedPath? _path(
  Grid<int?> g,
  GridPoint a,
  GridPoint b, {
  GridNeighbors n = GridNeighbors.four,
}) {
  final r = findPathWeighted<int?>(g, a, b, costOf: (c) => c, neighbors: n);
  return (r as SdkSuccess<WeightedPath?>).value;
}

List<(int, int)> _xy(WeightedPath p) => [for (final c in p.cells) (c.x, c.y)];

void _fails(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

// A separate way to find the cheapest cost: plain Dijkstra over cell numbers,
// repeatedly picking the cheapest unsettled cell by scanning (no heap, no
// guess). Returns null when the goal cannot be reached.
int? _referenceCost(
  List<List<int?>> rows,
  (int, int) start,
  (int, int) goal,
  bool diagonals,
) {
  final h = rows.length, w = rows.first.length;
  bool open(int x, int y) =>
      x >= 0 && y >= 0 && x < w && y < h && rows[y][x] != null;
  if (!open(start.$1, start.$2) || !open(goal.$1, goal.$2)) return null;
  final dist = List<int?>.filled(w * h, null);
  final settled = List<bool>.filled(w * h, false);
  dist[start.$2 * w + start.$1] = 0;
  while (true) {
    int? best;
    for (var i = 0; i < w * h; i++) {
      if (settled[i] || dist[i] == null) continue;
      if (best == null || dist[i]! < dist[best]!) {
        best = i;
      }
    }
    if (best == null) return dist[goal.$2 * w + goal.$1];
    settled[best] = true;
    final x = best % w, y = best ~/ w;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        if (!diagonals && dx != 0 && dy != 0) continue;
        final nx = x + dx, ny = y + dy;
        if (!open(nx, ny)) continue;
        final cutsCorner =
            dx != 0 && dy != 0 && !(open(x + dx, y) && open(x, y + dy));
        if (cutsCorner) continue;
        final through = dist[best]! + rows[ny][nx]!;
        final cur = dist[ny * w + nx];
        if (cur == null || through < cur) dist[ny * w + nx] = through;
      }
    }
  }
}

void main() {
  group('worked examples', () {
    test('a muddy middle column is walked around', () {
      final g = _g([
        [1, 9, 1],
        [1, 9, 1],
        [1, 1, 1],
      ]);
      final p = _path(g, const GridPoint(0, 0), const GridPoint(2, 0))!;
      expect(_xy(p), [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2), (2, 1), (2, 0)]);
      expect(p.totalCost, 6, reason: 'straight through would cost 9 + 1');
    });

    test('a cheap enough mud is walked straight through', () {
      final g = _g([
        [1, 4, 1],
        [1, 9, 1],
        [1, 9, 1],
      ]);
      final p = _path(g, const GridPoint(0, 0), const GridPoint(2, 0))!;
      expect(_xy(p), [(0, 0), (1, 0), (2, 0)]);
      expect(p.totalCost, 5);
    });

    test('the start cell is never paid for', () {
      final g = _g([
        [50, 2],
      ]);
      expect(
        _path(g, const GridPoint(0, 0), const GridPoint(1, 0))!.totalCost,
        2,
      );
    });

    test('start equal to goal is one cell at no cost', () {
      final g = _g([
        [7, 7],
        [7, 7],
      ]);
      final p = _path(g, const GridPoint(1, 1), const GridPoint(1, 1))!;
      expect(_xy(p), [(1, 1)]);
      expect(p.totalCost, 0);
    });

    test(
      'diagonals cost the entered cell, so they beat two straight steps',
      () {
        final g = _g([
          [5, 5, 5],
          [5, 5, 5],
          [5, 5, 5],
        ]);
        final four = _path(g, const GridPoint(0, 0), const GridPoint(2, 2))!;
        final eight = _path(
          g,
          const GridPoint(0, 0),
          const GridPoint(2, 2),
          n: GridNeighbors.eight,
        )!;
        expect(four.totalCost, 20);
        expect(eight.totalCost, 10);
        expect(_xy(eight), [(0, 0), (1, 1), (2, 2)]);
      },
    );

    test('a diagonal may not cut a wall corner', () {
      final oneWall = _g([
        [1, null],
        [1, 1],
      ]);
      final p = _path(
        oneWall,
        const GridPoint(0, 0),
        const GridPoint(1, 1),
        n: GridNeighbors.eight,
      )!;
      expect(_xy(p), [(0, 0), (0, 1), (1, 1)]);
      final twoWalls = _g([
        [1, null],
        [null, 1],
      ]);
      expect(
        _path(
          twoWalls,
          const GridPoint(0, 0),
          const GridPoint(1, 1),
          n: GridNeighbors.eight,
        ),
        isNull,
      );
    });

    test('blocked start, blocked goal and a walled-in goal give null', () {
      final g = _g([
        [null, 1, 1],
        [1, 1, null],
        [1, null, 1],
      ]);
      expect(_path(g, const GridPoint(0, 0), const GridPoint(1, 1)), isNull);
      expect(_path(g, const GridPoint(1, 1), const GridPoint(2, 1)), isNull);
      expect(_path(g, const GridPoint(0, 1), const GridPoint(2, 2)), isNull);
    });

    test('a 1x1 grid and a one-cell-wide corridor', () {
      expect(
        _path(
          _g([
            [3],
          ]),
          const GridPoint(0, 0),
          const GridPoint(0, 0),
        )!.totalCost,
        0,
      );
      final corridor = _g([
        [1, 2, 3, 4],
      ]);
      final p = _path(corridor, const GridPoint(0, 0), const GridPoint(3, 0))!;
      expect(p.totalCost, 9);
      expect(_xy(p), [(0, 0), (1, 0), (2, 0), (3, 0)]);
    });
  });

  group('limits and bad input', () {
    test('costs outside 1..maxStepCost are validation failures, anywhere', () {
      for (final bad in [0, -1, -1000, maxStepCost + 1, 1 << 40]) {
        // The bad cell is far from the route between start and goal.
        final g = _g([
          [1, 1, 1],
          [1, 1, 1],
          [1, 1, bad],
        ]);
        _fails(
          findPathWeighted<int?>(
            g,
            const GridPoint(0, 0),
            const GridPoint(1, 0),
            costOf: (c) => c,
          ),
        );
      }
    });

    test('the cost limits themselves are fine, and nothing overflows', () {
      final g = _g([
        [1, maxStepCost, maxStepCost, 1],
      ]);
      final p = _path(g, const GridPoint(0, 0), const GridPoint(3, 0))!;
      expect(p.totalCost, 2 * maxStepCost + 1);
      expect(
        _path(
          _g([
            [1, 1],
          ]),
          const GridPoint(0, 0),
          const GridPoint(1, 0),
        )!.totalCost,
        1,
      );
    });

    test('the limit is exactly one million per cell', () {
      final ok = _g([
        [1, 1000000],
      ]);
      expect(
        _path(ok, const GridPoint(0, 0), const GridPoint(1, 0))!.totalCost,
        1000000,
      );
      final tooMuch = _g([
        [1, 1000001],
      ]);
      _fails(
        findPathWeighted<int?>(
          tooMuch,
          const GridPoint(0, 0),
          const GridPoint(1, 0),
          costOf: (c) => c,
        ),
      );
      expect(maxStepCost, 1000000);
    });

    test('the failure names the first bad cell in reading order', () {
      final g = _g([
        [1, 1, 1],
        [1, 0, 1],
        [-5, 1, 0],
      ]);
      final r =
          findPathWeighted<int?>(
                g,
                const GridPoint(0, 0),
                const GridPoint(2, 0),
                costOf: (c) => c,
              )
              as SdkFailure<WeightedPath?>;
      expect(r.message, contains('cost 0 at (1, 1)'));
    });

    test('a bad cost beats a blocked start in the report', () {
      final g = _g([
        [null, 0],
      ]);
      _fails(
        findPathWeighted<int?>(
          g,
          const GridPoint(0, 0),
          const GridPoint(1, 0),
          costOf: (c) => c,
        ),
      );
    });

    test('points outside the grid are validation failures', () {
      final g = _g([
        [1, 1],
        [1, 1],
      ]);
      for (final p in [
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
        const GridPoint(2, 0),
        const GridPoint(0, 2),
      ]) {
        _fails(
          findPathWeighted<int?>(g, p, const GridPoint(0, 0), costOf: (c) => c),
        );
        _fails(
          findPathWeighted<int?>(g, const GridPoint(0, 0), p, costOf: (c) => c),
        );
      }
    });

    test('costOf is asked once per cell, however long the search', () {
      final g = _g([
        for (var y = 0; y < 6; y++)
          [for (var x = 0; x < 7; x++) 1 + (x + y) % 3],
      ]);
      var calls = 0;
      findPathWeighted<int?>(
        g,
        const GridPoint(0, 0),
        const GridPoint(6, 5),
        costOf: (c) {
          calls++;
          return c;
        },
      );
      expect(calls, 42);
    });

    test('works with any cell type', () {
      final g = Grid<String>.fromRows([
        ['grass', 'mud', 'grass'],
        ['grass', 'wall', 'grass'],
      ]);
      final r = findPathWeighted<String>(
        g,
        const GridPoint(0, 0),
        const GridPoint(2, 0),
        costOf: (c) => switch (c) {
          'grass' => 1,
          'mud' => 10,
          _ => null,
        },
      );
      final p = (r as SdkSuccess<WeightedPath?>).value!;
      // The wall under the mud leaves the mud as the only way through.
      expect(_xy(p), [(0, 0), (1, 0), (2, 0)]);
      expect(p.totalCost, 11);
    });
  });

  group('against a separate Dijkstra (random boards)', () {
    test('same cheapest cost, and the path really costs that much', () {
      final rnd = Random(31);
      for (var run = 0; run < 400; run++) {
        final w = 1 + rnd.nextInt(9);
        final h = 1 + rnd.nextInt(9);
        final rows = [
          for (var y = 0; y < h; y++)
            [
              for (var x = 0; x < w; x++)
                rnd.nextInt(5) == 0
                    ? null
                    : 1 + rnd.nextInt(rnd.nextBool() ? 3 : 20),
            ],
        ];
        final g = _g(rows);
        final a = (rnd.nextInt(w), rnd.nextInt(h));
        final b = (rnd.nextInt(w), rnd.nextInt(h));
        for (final mode in GridNeighbors.values) {
          final diagonals = mode == GridNeighbors.eight;
          final want = _referenceCost(rows, a, b, diagonals);
          final got = _path(
            g,
            GridPoint(a.$1, a.$2),
            GridPoint(b.$1, b.$2),
            n: mode,
          );
          expect(got?.totalCost, want, reason: 'run $run $mode $a->$b $rows');
          if (got == null) continue;
          expect(got.cells.first, GridPoint(a.$1, a.$2));
          expect(got.cells.last, GridPoint(b.$1, b.$2));
          var sum = 0;
          for (var i = 1; i < got.cells.length; i++) {
            final p = got.cells[i - 1], q = got.cells[i];
            final dx = (q.x - p.x).abs(), dy = (q.y - p.y).abs();
            expect(
              dx <= 1 && dy <= 1 && dx + dy > 0,
              isTrue,
              reason: 'gap $p $q',
            );
            if (!diagonals) expect(dx + dy, 1);
            if (dx == 1 && dy == 1) {
              expect(
                rows[p.y][q.x] != null && rows[q.y][p.x] != null,
                isTrue,
                reason: 'diagonal $p -> $q cuts a corner',
              );
            }
            expect(rows[q.y][q.x], isNotNull, reason: 'walks into a wall');
            sum += rows[q.y][q.x]!;
          }
          expect(sum, got.totalCost, reason: 'cost of the listed cells');
          expect(
            got.cells.toSet().length,
            got.cells.length,
            reason: 'no repeats',
          );
        }
      }
    });

    test('with the same cost everywhere it is exactly findPathAStar', () {
      final rnd = Random(12);
      for (var run = 0; run < 200; run++) {
        final w = 2 + rnd.nextInt(10);
        final h = 2 + rnd.nextInt(10);
        final c = [1, 1, 3, 40][rnd.nextInt(4)];
        final walls = Grid<bool>.generate(w, h, (_) => rnd.nextInt(4) == 0);
        final costs = Grid<int?>.generate(w, h, (p) => walls[p] ? null : c);
        final a = GridPoint(rnd.nextInt(w), rnd.nextInt(h));
        final b = GridPoint(rnd.nextInt(w), rnd.nextInt(h));
        for (final mode in GridNeighbors.values) {
          final want =
              (findPathAStar<bool>(
                        walls,
                        a,
                        b,
                        isWalkable: (wall) => !wall,
                        neighbors: mode,
                      )
                      as SdkSuccess<List<GridPoint>?>)
                  .value;
          final got = _path(costs, a, b, n: mode);
          expect(got?.cells, want, reason: 'run $run $mode cost $c');
          if (got != null) expect(got.totalCost, (want!.length - 1) * c);
        }
      }
    });

    test('the same board always gives the same path', () {
      final rnd = Random(4);
      final rows = [
        for (var y = 0; y < 12; y++)
          [
            for (var x = 0; x < 12; x++)
              rnd.nextInt(6) == 0 ? null : 1 + rnd.nextInt(2),
          ],
      ];
      rows[0][0] = 1;
      rows[11][11] = 1;
      final g = _g(rows);
      final first = _path(g, const GridPoint(0, 0), const GridPoint(11, 11));
      for (var i = 0; i < 5; i++) {
        final again = _path(g, const GridPoint(0, 0), const GridPoint(11, 11));
        expect(again?.cells, first?.cells);
        expect(again?.totalCost, first?.totalCost);
      }
    });

    test('a big open board stays quick', () {
      final rnd = Random(2);
      final g = Grid<int?>.generate(
        250,
        250,
        (_) => rnd.nextInt(10) == 0 ? null : 1 + rnd.nextInt(9),
      );
      final sw = Stopwatch()..start();
      final r = findPathWeighted<int?>(
        g,
        const GridPoint(0, 0),
        const GridPoint(249, 249),
        costOf: (c) => c,
        neighbors: GridNeighbors.eight,
      );
      sw.stop();
      expect(r, isA<SdkSuccess<WeightedPath?>>());
      expect(sw.elapsedMilliseconds, lessThan(5000));
    });
  });

  group('WeightedPath', () {
    test('has a readable toString', () {
      const p = WeightedPath(cells: [GridPoint(0, 0)], totalCost: 0);
      expect(p.toString(), 'WeightedPath(1 cells, cost 0)');
    });
  });
}
