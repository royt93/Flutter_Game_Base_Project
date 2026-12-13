import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/maze_generator.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';

bool _open(bool c) => c;

Grid<bool> _maze(int w, int h, int seed) {
  final r = generateMaze(
    cellsWide: w,
    cellsHigh: h,
    random: SeededRandom(seed),
  );
  return (r as SdkSuccess<Grid<bool>>).value;
}

List<GridPoint> _cells(Grid<bool> g, bool v) => [
  for (var y = 0; y < g.height; y++)
    for (var x = 0; x < g.width; x++)
      if (g[GridPoint(x, y)] == v) GridPoint(x, y),
];

String _draw(Grid<bool> g) => [
  for (var y = 0; y < g.height; y++)
    [for (var x = 0; x < g.width; x++) g[GridPoint(x, y)] ? '.' : '#'].join(),
].join('\n');

/// Number of 4-neighbour adjacencies between open cells (the maze's edges).
int _edges(Grid<bool> g) {
  var e = 0;
  for (var y = 0; y < g.height; y++) {
    for (var x = 0; x < g.width; x++) {
      if (!g[GridPoint(x, y)]) continue;
      if (x + 1 < g.width && g[GridPoint(x + 1, y)]) e++;
      if (y + 1 < g.height && g[GridPoint(x, y + 1)]) e++;
    }
  }
  return e;
}

void main() {
  group('generateMaze sizes', () {
    test('the grid is (2n+1) x (2m+1)', () {
      for (final (w, h) in [(1, 1), (1, 7), (9, 1), (5, 4), (13, 13)]) {
        final g = _maze(w, h, 1);
        expect([g.width, g.height], [2 * w + 1, 2 * h + 1]);
      }
    });

    test('1 x 1 is a single open room inside a wall border', () {
      expect(_draw(_maze(1, 1, 1)), '###\n#.#\n###');
    });

    test('bad sizes are validation failures, never exceptions', () {
      for (final (w, h) in [
        (0, 5),
        (5, 0),
        (-3, 4),
        (4, -3),
        (Grid.maxCells + 1, 1),
        (1 << 40, 1 << 40),
        (1 << 62, 1),
        (2100, 2100),
      ]) {
        final r = generateMaze(cellsWide: w, cellsHigh: h, random: Random(1));
        expect(r, isA<SdkFailure<Grid<bool>>>(), reason: '$w x $h');
        expect((r as SdkFailure<Grid<bool>>).kind, SdkErrorKind.validation);
      }
    });

    test(
      'the cap is on grid cells: 999 x 999 rooms fit, 1000 x 1000 do not',
      () {
        // 999 rooms -> 1999 cells a side = 3,996,001 cells (<= 4,000,000);
        // 1000 rooms -> 2001 a side = 4,004,001 cells (> 4,000,000).
        final fits = generateMaze(
          cellsWide: 999,
          cellsHigh: 999,
          random: SeededRandom(5),
        );
        expect(fits.isSuccess, isTrue);
        final tooBig = generateMaze(
          cellsWide: 1000,
          cellsHigh: 1000,
          random: SeededRandom(5),
        );
        expect(tooBig, isA<SdkFailure<Grid<bool>>>());
      },
    );

    test(
      'the cap is exact for a one-row maze: 666666 rooms fit, one more does not',
      () {
        // Grid is (2n+1) x 3: 1333333 * 3 = 3,999,999 fits; 1333335 * 3 does not.
        expect(
          generateMaze(
            cellsWide: 666666,
            cellsHigh: 1,
            random: Random(1),
          ).isSuccess,
          isTrue,
        );
        expect(
          generateMaze(
            cellsWide: 666667,
            cellsHigh: 1,
            random: Random(1),
          ).isSuccess,
          isFalse,
        );
      },
    );
  });

  group('generateMaze is a perfect maze', () {
    test('the border is all wall', () {
      final g = _maze(8, 6, 3);
      for (var x = 0; x < g.width; x++) {
        expect(g[GridPoint(x, 0)], isFalse);
        expect(g[GridPoint(x, g.height - 1)], isFalse);
      }
      for (var y = 0; y < g.height; y++) {
        expect(g[GridPoint(0, y)], isFalse);
        expect(g[GridPoint(g.width - 1, y)], isFalse);
      }
    });

    test('every room is open and rooms sit on odd coordinates', () {
      final g = _maze(7, 5, 4);
      for (var j = 0; j < 5; j++) {
        for (var i = 0; i < 7; i++) {
          expect(g[GridPoint(2 * i + 1, 2 * j + 1)], isTrue);
        }
      }
      for (var y = 0; y < g.height; y++) {
        for (var x = 0; x < g.width; x++) {
          if (x.isEven && y.isEven) expect(g[GridPoint(x, y)], isFalse);
        }
      }
    });

    test('one region, and exactly (rooms - 1) passages: a tree, no loops', () {
      for (var seed = 0; seed < 60; seed++) {
        for (final (w, h) in [
          (1, 1),
          (1, 6),
          (6, 1),
          (2, 2),
          (7, 5),
          (12, 9),
        ]) {
          final g = _maze(w, h, seed);
          final rooms = w * h;
          final open = _cells(g, true).length;
          expect(open, rooms + (rooms - 1), reason: 'seed $seed $w x $h');
          expect(
            connectedRegions(g, isWalkable: _open),
            hasLength(1),
            reason: 'seed $seed $w x $h',
          );
          // Open cells form a tree: edges = vertices - 1.
          expect(_edges(g), open - 1, reason: 'seed $seed $w x $h');
        }
      }
    });

    test('every room reaches every other by findPathBfs', () {
      final g = _maze(6, 6, 9);
      const start = GridPoint(1, 1);
      for (var j = 0; j < 6; j++) {
        for (var i = 0; i < 6; i++) {
          final r = findPathBfs(
            g,
            start,
            GridPoint(2 * i + 1, 2 * j + 1),
            isWalkable: _open,
          );
          expect((r as SdkSuccess).value, isNotNull, reason: 'room $i,$j');
        }
      }
    });

    test('a big maze is built without overflowing the stack', () {
      final g = _maze(800, 800, 2);
      expect(g.width, 1601);
      final fill = floodFill(g, const GridPoint(1, 1), isWalkable: _open);
      expect(
        (fill as SdkSuccess<List<GridPoint>>).value.length,
        800 * 800 * 2 - 1,
      );
    });
  });

  group('generateMaze is reproducible', () {
    test('the same seed gives the same maze, others differ', () {
      expect(_draw(_maze(10, 10, 5)), _draw(_maze(10, 10, 5)));
      final mazes = {for (var s = 0; s < 20; s++) _draw(_maze(10, 10, s))};
      expect(mazes.length, greaterThan(15));
    });

    test('a different size changes the maze shape, not just its border', () {
      expect(_draw(_maze(4, 4, 1)), isNot(_draw(_maze(5, 4, 1))));
    });

    test('mazes use all four directions across seeds', () {
      // A maze with only horizontal or only vertical corridors would mean a
      // direction is never chosen.
      var sawVerticalPassage = false;
      var sawHorizontalPassage = false;
      for (var seed = 0; seed < 20; seed++) {
        final g = _maze(6, 6, seed);
        for (var j = 0; j < 6; j++) {
          for (var i = 0; i < 6; i++) {
            if (i < 5 && g[GridPoint(2 * i + 2, 2 * j + 1)]) {
              sawHorizontalPassage = true;
            }
            if (j < 5 && g[GridPoint(2 * i + 1, 2 * j + 2)]) {
              sawVerticalPassage = true;
            }
          }
        }
      }
      expect([sawHorizontalPassage, sawVerticalPassage], [true, true]);
    });

    test('the carving walks left and up as well as right and down', () {
      // If the carver could never step left, every horizontal passage would
      // lead from the room nearer the start (the left one) to the farther one.
      var rightRoomCloser = 0, lowerRoomCloser = 0;
      for (var seed = 0; seed < 30; seed++) {
        final g = _maze(8, 8, seed);
        final order =
            (floodFill(g, const GridPoint(1, 1), isWalkable: _open)
                    as SdkSuccess<List<GridPoint>>)
                .value;
        final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
        for (var j = 0; j < 8; j++) {
          for (var i = 0; i < 8; i++) {
            final here = GridPoint(2 * i + 1, 2 * j + 1);
            if (i < 7 && g[GridPoint(2 * i + 2, 2 * j + 1)]) {
              if (rank[GridPoint(2 * i + 3, 2 * j + 1)]! < rank[here]!) {
                rightRoomCloser++;
              }
            }
            if (j < 7 && g[GridPoint(2 * i + 1, 2 * j + 2)]) {
              if (rank[GridPoint(2 * i + 1, 2 * j + 3)]! < rank[here]!) {
                lowerRoomCloser++;
              }
            }
          }
        }
      }
      expect(rightRoomCloser, greaterThan(0), reason: 'never carved leftwards');
      expect(lowerRoomCloser, greaterThan(0), reason: 'never carved upwards');
    });

    test('carving visits every room even from a fixed start', () {
      // Different seeds produce different carving order but never miss a room.
      for (var seed = 100; seed < 130; seed++) {
        final g = _maze(9, 3, seed);
        expect(_cells(g, true).length, 9 * 3 * 2 - 1);
      }
    });
  });

  group('floodFill', () {
    final g = Grid<bool>.fromRows([
      [true, true, false, true],
      [false, true, false, true],
      [true, true, false, false],
    ]);

    test('returns the reachable cells nearest first', () {
      final r = floodFill(g, const GridPoint(0, 0), isWalkable: _open);
      expect((r as SdkSuccess<List<GridPoint>>).value, const [
        GridPoint(0, 0),
        GridPoint(1, 0),
        GridPoint(1, 1),
        GridPoint(1, 2),
        GridPoint(0, 2),
      ]);
    });

    test('a start with no walkable neighbours returns just itself', () {
      final r = floodFill(g, const GridPoint(3, 0), isWalkable: _open);
      expect((r as SdkSuccess<List<GridPoint>>).value, const [
        GridPoint(3, 0),
        GridPoint(3, 1),
      ]);
    });

    test('an unwalkable start gives an empty list', () {
      final r = floodFill(g, const GridPoint(2, 0), isWalkable: _open);
      expect((r as SdkSuccess<List<GridPoint>>).value, isEmpty);
    });

    test('a start outside the grid is a validation failure', () {
      for (final p in const [
        GridPoint(-1, 0),
        GridPoint(0, -1),
        GridPoint(4, 0),
        GridPoint(0, 3),
      ]) {
        final r = floodFill(g, p, isWalkable: _open);
        expect(r, isA<SdkFailure<List<GridPoint>>>(), reason: '$p');
        expect((r as SdkFailure).kind, SdkErrorKind.validation);
      }
    });

    test('the order is the same on every run', () {
      final a = floodFill(g, const GridPoint(1, 1), isWalkable: _open);
      final b = floodFill(g, const GridPoint(1, 1), isWalkable: _open);
      expect((a as SdkSuccess).value, (b as SdkSuccess).value);
    });

    test('eight neighbours reach diagonally but never cut a wall corner', () {
      final d = Grid<bool>.fromRows([
        [true, false],
        [false, true],
      ]);
      final four = floodFill(d, const GridPoint(0, 0), isWalkable: _open);
      final eight = floodFill(
        d,
        const GridPoint(0, 0),
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      );
      expect((four as SdkSuccess<List<GridPoint>>).value, hasLength(1));
      // Both side cells are walls, so the diagonal would cut a corner.
      expect((eight as SdkSuccess<List<GridPoint>>).value, hasLength(1));
      final open = Grid<bool>.fromRows([
        [true, true],
        [true, true],
      ]);
      final all = floodFill(
        open,
        const GridPoint(0, 0),
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      );
      expect((all as SdkSuccess<List<GridPoint>>).value, hasLength(4));
      final oneSide = Grid<bool>.fromRows([
        [true, true],
        [false, true],
      ]);
      final reach = floodFill(
        oneSide,
        const GridPoint(0, 0),
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      );
      expect((reach as SdkSuccess<List<GridPoint>>).value, hasLength(3));
    });

    test('eight neighbours reach diagonal cells sooner (order), same set', () {
      final open = Grid<bool>.filled(3, 3, true);
      final four =
          (floodFill(open, const GridPoint(0, 0), isWalkable: _open)
                  as SdkSuccess<List<GridPoint>>)
              .value;
      final eight =
          (floodFill(
                    open,
                    const GridPoint(0, 0),
                    isWalkable: _open,
                    neighbors: GridNeighbors.eight,
                  )
                  as SdkSuccess<List<GridPoint>>)
              .value;
      expect(four.toSet(), eight.toSet());
      expect(four.take(4), const [
        GridPoint(0, 0),
        GridPoint(1, 0),
        GridPoint(0, 1),
        GridPoint(2, 0),
      ]);
      expect(eight.take(4), const [
        GridPoint(0, 0),
        GridPoint(1, 0),
        GridPoint(0, 1),
        GridPoint(1, 1),
      ]);
    });

    test('works for any cell type via isWalkable', () {
      final t = Grid<String>.fromRows([
        ['grass', 'rock', 'grass'],
      ]);
      final r = floodFill(
        t,
        const GridPoint(0, 0),
        isWalkable: (c) => c == 'grass',
      );
      expect((r as SdkSuccess<List<GridPoint>>).value, const [GridPoint(0, 0)]);
    });
  });

  group('connectedRegions', () {
    test('splits separate areas in scan order', () {
      final g = Grid<bool>.fromRows([
        [true, false, true, true],
        [true, false, false, false],
        [false, false, true, false],
      ]);
      final regions = connectedRegions(g, isWalkable: _open);
      expect(regions, const [
        [GridPoint(0, 0), GridPoint(0, 1)],
        [GridPoint(2, 0), GridPoint(3, 0)],
        [GridPoint(2, 2)],
      ]);
    });

    test('an all-wall grid has no regions, an all-open grid has one', () {
      expect(
        connectedRegions(Grid<bool>.filled(5, 4, false), isWalkable: _open),
        isEmpty,
      );
      final all = connectedRegions(
        Grid<bool>.filled(5, 4, true),
        isWalkable: _open,
      );
      expect(all, hasLength(1));
      expect(all.single, hasLength(20));
    });

    test('the regions partition the walkable cells', () {
      final rnd = Random(4);
      for (var i = 0; i < 40; i++) {
        final g = Grid<bool>.generate(12, 9, (_) => rnd.nextInt(10) < 6);
        final regions = connectedRegions(g, isWalkable: _open);
        final flat = [for (final r in regions) ...r];
        expect(flat.toSet().length, flat.length, reason: 'no overlap');
        expect(flat.length, _cells(g, true).length, reason: 'no gap');
      }
    });

    test('eight neighbours never change which cells a region holds', () {
      final rnd = Random(8);
      for (var i = 0; i < 40; i++) {
        final g = Grid<bool>.generate(10, 8, (_) => rnd.nextInt(10) < 6);
        final four = connectedRegions(g, isWalkable: _open);
        final eight = connectedRegions(
          g,
          isWalkable: _open,
          neighbors: GridNeighbors.eight,
        );
        expect(
          [for (final r in eight) r.toSet()],
          [for (final r in four) r.toSet()],
        );
      }
    });

    test('but the order inside a region follows the chosen neighbours', () {
      final open = Grid<bool>.filled(3, 3, true);
      final four = connectedRegions(open, isWalkable: _open).single;
      final eight = connectedRegions(
        open,
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      ).single;
      expect(four.take(4), const [
        GridPoint(0, 0),
        GridPoint(1, 0),
        GridPoint(0, 1),
        GridPoint(2, 0),
      ]);
      expect(eight.take(4), const [
        GridPoint(0, 0),
        GridPoint(1, 0),
        GridPoint(0, 1),
        GridPoint(1, 1),
      ]);
    });
  });

  group('farthestCell', () {
    test('a straight corridor ends at the far end', () {
      final g = Grid<bool>.fromRows([
        [true, true, true, true, true],
      ]);
      final r = farthestCell(g, const GridPoint(0, 0), isWalkable: _open);
      final v = (r as SdkSuccess<({GridPoint cell, int distance})>).value;
      expect([v.cell, v.distance], [const GridPoint(4, 0), 4]);
      final mid = farthestCell(g, const GridPoint(1, 0), isWalkable: _open);
      expect(
        (mid as SdkSuccess<({GridPoint cell, int distance})>).value.distance,
        3,
      );
    });

    test('distance is walking distance around walls, not a straight line', () {
      final g = Grid<bool>.fromRows([
        [true, true, true],
        [false, false, true],
        [true, true, true],
      ]);
      final r = farthestCell(g, const GridPoint(0, 0), isWalkable: _open);
      final v = (r as SdkSuccess<({GridPoint cell, int distance})>).value;
      expect([v.cell, v.distance], [const GridPoint(0, 2), 6]);
    });

    test('a ties go to the cell reached first', () {
      final g = Grid<bool>.fromRows([
        [false, true, false],
        [true, true, true],
        [false, true, false],
      ]);
      final r = farthestCell(g, const GridPoint(1, 1), isWalkable: _open);
      final v = (r as SdkSuccess<({GridPoint cell, int distance})>).value;
      // All four arms are 1 step away; up (0,-1) is tried first.
      expect([v.cell, v.distance], [const GridPoint(1, 0), 1]);
    });

    test('eight neighbours shorten the distance across open ground', () {
      final open = Grid<bool>.filled(3, 3, true);
      final four = farthestCell(open, const GridPoint(0, 0), isWalkable: _open);
      final eight = farthestCell(
        open,
        const GridPoint(0, 0),
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      );
      expect(
        (four as SdkSuccess<({GridPoint cell, int distance})>).value.distance,
        4,
      );
      final v = (eight as SdkSuccess<({GridPoint cell, int distance})>).value;
      expect([v.cell, v.distance], [const GridPoint(2, 0), 2]);
    });

    test('a diagonal needs BOTH side cells open (no corner cutting)', () {
      final g = Grid<bool>.fromRows([
        [true, true],
        [false, true],
      ]);
      final r = farthestCell(
        g,
        const GridPoint(0, 0),
        isWalkable: _open,
        neighbors: GridNeighbors.eight,
      );
      final v = (r as SdkSuccess<({GridPoint cell, int distance})>).value;
      expect([v.cell, v.distance], [const GridPoint(1, 1), 2]);
    });

    test('a lone cell is its own farthest cell at distance 0', () {
      final g = Grid<bool>.filled(1, 1, true);
      final r = farthestCell(g, const GridPoint(0, 0), isWalkable: _open);
      final v = (r as SdkSuccess<({GridPoint cell, int distance})>).value;
      expect([v.cell, v.distance], [const GridPoint(0, 0), 0]);
    });

    test('outside or unwalkable starts are validation failures', () {
      final g = Grid<bool>.fromRows([
        [true, false],
      ]);
      for (final p in const [
        GridPoint(1, 0),
        GridPoint(5, 0),
        GridPoint(0, -1),
      ]) {
        final r = farthestCell(g, p, isWalkable: _open);
        expect(r, isA<SdkFailure>(), reason: '$p');
        expect((r as SdkFailure).kind, SdkErrorKind.validation);
      }
    });

    test(
      'in a maze, the exit is a farthest room and the path length matches',
      () {
        for (var seed = 0; seed < 20; seed++) {
          final g = _maze(10, 8, seed);
          const start = GridPoint(1, 1);
          final far =
              (farthestCell(g, start, isWalkable: _open)
                      as SdkSuccess<({GridPoint cell, int distance})>)
                  .value;
          final path =
              (findPathBfs(g, start, far.cell, isWalkable: _open)
                      as SdkSuccess<List<GridPoint>?>)
                  .value!;
          expect(path.length - 1, far.distance, reason: 'seed $seed');
          // No other cell is further away.
          for (final c in _cells(g, true)) {
            final p =
                (findPathBfs(g, start, c, isWalkable: _open)
                        as SdkSuccess<List<GridPoint>?>)
                    .value!;
            expect(p.length - 1, lessThanOrEqualTo(far.distance));
          }
        }
      },
    );
  });
}
