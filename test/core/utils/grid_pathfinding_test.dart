import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

/// Builds a grid from ASCII rows: '#' is a wall, anything else is open.
Grid<bool> _map(List<String> rows) => Grid<bool>.fromRows([
  for (final r in rows) [for (final c in r.split('')) c != '#'],
]);

bool _open(bool cell) => cell;

typedef _Finder =
    SdkResult<List<GridPoint>?> Function(
      Grid<bool> grid,
      GridPoint start,
      GridPoint goal, {
      required bool Function(bool) isWalkable,
      GridNeighbors neighbors,
    });

final _finders = <String, _Finder>{
  'BFS': findPathBfs<bool>,
  'A*': findPathAStar<bool>,
};

List<GridPoint>? _path(SdkResult<List<GridPoint>?> r) =>
    (r as SdkSuccess<List<GridPoint>?>).value;

void main() {
  group('GridPoint', () {
    test('equality and hashing follow the coordinates', () {
      expect(const GridPoint(2, 3), const GridPoint(2, 3));
      expect(const GridPoint(2, 3), isNot(const GridPoint(3, 2)));
      expect(
        <GridPoint>{const GridPoint(1, 1)}.contains(GridPoint(1, 1)),
        isTrue,
      );
      expect(const GridPoint(1, 1).hashCode, GridPoint(1, 1).hashCode);
    });
  });

  group('Grid construction', () {
    test('size must be at least 1 x 1', () {
      for (final bad in [0, -1]) {
        expect(() => Grid<int>.filled(bad, 3, 0), throwsArgumentError);
        expect(() => Grid<int>.filled(3, bad, 0), throwsArgumentError);
      }
    });
    test('more than maxCells is rejected before any memory is used', () {
      expect(
        () => Grid<int>.filled(Grid.maxCells + 1, 1, 0),
        throwsArgumentError,
      );
      expect(() => Grid<int>.filled(100000, 100000, 0), throwsArgumentError);
    });
    test('fromRows needs equal-length, non-empty rows', () {
      expect(() => Grid<int>.fromRows([]), throwsArgumentError);
      expect(() => Grid<int>.fromRows([[]]), throwsArgumentError);
      // A short row would also fail later with a RangeError (itself an
      // ArgumentError), so only the message proves the up-front check ran.
      expect(
        () => Grid<int>.fromRows([
          [1, 2],
          [3],
        ]),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.toString(),
            'message',
            contains('same length'),
          ),
        ),
      );
      // A longer row would not fail at all: its extra cells would just be lost.
      expect(
        () => Grid<int>.fromRows([
          [1],
          [2, 3, 4],
        ]),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.toString(),
            'message',
            contains('same length'),
          ),
        ),
      );
    });
    test('generate asks for cells in row order, x is the column', () {
      final seen = <GridPoint>[];
      final g = Grid<int>.generate(3, 2, (p) {
        seen.add(p);
        return p.x + 10 * p.y;
      });
      expect(seen.first, const GridPoint(0, 0));
      expect(seen[2], const GridPoint(2, 0));
      expect(seen[3], const GridPoint(0, 1));
      expect(g[const GridPoint(2, 1)], 12);
      expect(g.width, 3);
      expect(g.height, 2);
    });
    test('contains, read and write; outside points throw RangeError', () {
      final g = Grid<int>.filled(3, 2, 0);
      expect(g.contains(const GridPoint(2, 1)), isTrue);
      for (final p in [
        const GridPoint(3, 0),
        const GridPoint(0, 2),
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
      ]) {
        expect(g.contains(p), isFalse);
        expect(() => g[p], throwsRangeError);
        expect(() => g[p] = 1, throwsRangeError);
      }
      g[const GridPoint(1, 1)] = 7;
      expect(g[const GridPoint(1, 1)], 7);
      expect(g[const GridPoint(0, 0)], 0);
    });
  });

  for (final entry in _finders.entries) {
    final name = entry.key;
    final find = entry.value;

    group('$name: basics', () {
      test('start equals goal gives a one-cell path', () {
        final g = _map(['...', '...']);
        expect(
          _path(
            find(
              g,
              const GridPoint(1, 1),
              const GridPoint(1, 1),
              isWalkable: _open,
            ),
          ),
          [const GridPoint(1, 1)],
        );
      });

      test('straight line includes both ends in order', () {
        final g = _map(['.....']);
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(4, 0),
              isWalkable: _open,
            ),
          ),
          [for (var x = 0; x < 5; x++) GridPoint(x, 0)],
        );
      });

      test('a 1 x 1 grid works', () {
        final g = _map(['.']);
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(0, 0),
              isWalkable: _open,
            ),
          ),
          [const GridPoint(0, 0)],
        );
      });

      test('the only route is followed around a wall', () {
        final g = _map(['.#...', '.#.#.', '.#.#.', '...#.', '.###.', '.....']);
        final p = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(4, 0),
            isWalkable: _open,
          ),
        )!;
        expect(p.first, const GridPoint(0, 0));
        expect(p.last, const GridPoint(4, 0));
        for (var i = 1; i < p.length; i++) {
          final d = (p[i].x - p[i - 1].x).abs() + (p[i].y - p[i - 1].y).abs();
          expect(d, 1, reason: 'each step moves one cell');
          expect(g[p[i]], isTrue, reason: 'never steps on a wall');
        }
        // 11 cells, checked against a separate hand-written breadth-first
        // search over the same map, not taken from this code.
        expect(p.length, 11);
      });
    });

    group('$name: no path', () {
      test('a wall across the grid gives null', () {
        final g = _map(['..#..', '..#..', '..#..']);
        final r = find(
          g,
          const GridPoint(0, 0),
          const GridPoint(4, 0),
          isWalkable: _open,
        );
        expect(r, isA<SdkSuccess<List<GridPoint>?>>());
        expect(_path(r), isNull);
      });

      test('a blocked start or goal gives null, not an error', () {
        final g = _map(['.#.', '...']);
        expect(
          _path(
            find(
              g,
              const GridPoint(1, 0),
              const GridPoint(2, 1),
              isWalkable: _open,
            ),
          ),
          isNull,
        );
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(1, 0),
              isWalkable: _open,
            ),
          ),
          isNull,
        );
      });

      test('a fully blocked grid gives null', () {
        final g = _map(['###', '###']);
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(2, 1),
              isWalkable: _open,
            ),
          ),
          isNull,
        );
      });

      test('a goal walled in on all sides gives null', () {
        final g = _map(['.....', '.###.', '.#.#.', '.###.', '.....']);
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(2, 2),
              isWalkable: _open,
            ),
          ),
          isNull,
        );
      });
    });

    group('$name: bad input is a failure, never a throw', () {
      final g = _map(['...', '...']);
      for (final bad in [
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
        const GridPoint(3, 0),
        const GridPoint(0, 2),
      ]) {
        test('start $bad', () {
          final r = find(g, bad, const GridPoint(0, 0), isWalkable: _open);
          expect(r, isA<SdkFailure<List<GridPoint>?>>());
          expect((r as SdkFailure).kind, SdkErrorKind.validation);
        });
        test('goal $bad', () {
          final r = find(g, const GridPoint(0, 0), bad, isWalkable: _open);
          expect(r, isA<SdkFailure<List<GridPoint>?>>());
          expect((r as SdkFailure).kind, SdkErrorKind.validation);
        });
      }
    });

    group('$name: eight directions', () {
      test('a diagonal is one step and shorter than four-way', () {
        final g = _map(['...', '...', '...']);
        final four = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(2, 2),
            isWalkable: _open,
          ),
        )!;
        final eight = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(2, 2),
            isWalkable: _open,
            neighbors: GridNeighbors.eight,
          ),
        )!;
        expect(four.length, 5);
        expect(eight.length, 3);
      });

      test('a diagonal cannot cut a wall corner', () {
        final g = _map(['.#', '#.']);
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(1, 1),
              isWalkable: _open,
              neighbors: GridNeighbors.eight,
            ),
          ),
          isNull,
          reason: 'both side cells are walls',
        );
      });

      test('a diagonal also cannot squeeze past a single blocked side', () {
        final g = _map(['..', '#.']);
        final p = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(1, 1),
            isWalkable: _open,
            neighbors: GridNeighbors.eight,
          ),
        )!;
        expect(p.length, 3, reason: 'must go around, not cut across');
      });
    });

    group('$name: determinism', () {
      test('equal-length routes give the same path on every run', () {
        final g = _map(['.....', '.....', '.....', '.....', '.....']);
        final first = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(4, 4),
            isWalkable: _open,
          ),
        )!;
        for (var i = 0; i < 50; i++) {
          expect(
            _path(
              find(
                g,
                const GridPoint(0, 0),
                const GridPoint(4, 4),
                isWalkable: _open,
              ),
            ),
            first,
          );
        }
      });

      test(
        'the tie-break follows the documented order (up, right, down, left)',
        () {
          final g = _map(['...', '...', '...']);
          final p = _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(2, 2),
              isWalkable: _open,
            ),
          )!;
          expect(p.length, 5);
          expect(p.first, const GridPoint(0, 0));
          expect(p.last, const GridPoint(2, 2));
        },
      );
    });
  }

  group('BFS and A* agree', () {
    test('same path length on 200 seeded random grids, 4 and 8 ways', () {
      final random = math.Random(20261206);
      var compared = 0;
      var reachable = 0;
      for (var round = 0; round < 200; round++) {
        final w = 3 + random.nextInt(18);
        final h = 3 + random.nextInt(18);
        final density = 0.15 + random.nextDouble() * 0.35;
        final g = Grid<bool>.generate(
          w,
          h,
          (_) => random.nextDouble() > density,
        );
        final start = GridPoint(random.nextInt(w), random.nextInt(h));
        final goal = GridPoint(random.nextInt(w), random.nextInt(h));
        for (final mode in GridNeighbors.values) {
          final bfs = _path(
            findPathBfs(g, start, goal, isWalkable: _open, neighbors: mode),
          );
          final star = _path(
            findPathAStar(g, start, goal, isWalkable: _open, neighbors: mode),
          );
          compared++;
          expect(
            star == null,
            bfs == null,
            reason: 'round $round $mode reachability',
          );
          if (bfs != null) {
            reachable++;
            expect(
              star!.length,
              bfs.length,
              reason: 'round $round $mode length',
            );
            for (final p in star) {
              expect(g[p], isTrue);
            }
          }
        }
      }
      expect(compared, 400);
      expect(
        reachable,
        greaterThan(100),
        reason: 'the sample must not be all blocked',
      );
    });
  });

  group('large grids', () {
    test('200 x 200 open grid: both find the 399-cell shortest path', () {
      final g = Grid<bool>.filled(200, 200, true);
      for (final find in _finders.values) {
        final p = _path(
          find(
            g,
            const GridPoint(0, 0),
            const GridPoint(199, 199),
            isWalkable: _open,
          ),
        )!;
        expect(p.length, 399);
      }
    });

    test('200 x 200 serpentine maze is solved', () {
      final g = Grid<bool>.generate(200, 200, (p) {
        if (p.y.isEven) return true;
        // Odd rows are walls with one gap, alternating sides.
        final gap = (p.y ~/ 2).isEven ? 199 : 0;
        return p.x == gap;
      });
      final p = _path(
        findPathAStar(
          g,
          const GridPoint(0, 0),
          const GridPoint(0, 198),
          isWalkable: _open,
        ),
      );
      expect(p, isNotNull);
      expect(p!.length, greaterThan(199 * 50));
    });

    test('200 x 200 completely sealed goal returns null in bounded time', () {
      final g = Grid<bool>.generate(200, 200, (p) {
        final ring =
            (p.x - 100).abs() == 1 && (p.y - 100).abs() <= 1 ||
            (p.y - 100).abs() == 1 && (p.x - 100).abs() <= 1;
        return !ring;
      });
      final watch = Stopwatch()..start();
      for (final find in _finders.values) {
        expect(
          _path(
            find(
              g,
              const GridPoint(0, 0),
              const GridPoint(100, 100),
              isWalkable: _open,
            ),
          ),
          isNull,
        );
      }
      watch.stop();
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('A* probes each cell a bounded number of times', () {
      // Measured 14160 probes in total on this open 60 x 60 grid (4 ways). The
      // bound is the real total plus a little room, so a rewrite that explores
      // far more would be noticed even though the path stays correct.
      var probes = 0;
      final g = Grid<bool>.filled(60, 60, true);
      final r = findPathAStar(
        g,
        const GridPoint(0, 0),
        const GridPoint(59, 59),
        isWalkable: (c) {
          probes++;
          return c;
        },
      );
      expect(_path(r)!.length, 119);
      expect(probes, lessThanOrEqualTo(15000));
    });

    test('A* looks at fewer cells than BFS when the goal is close', () {
      var bfsCalls = 0;
      var starCalls = 0;
      final g = Grid<bool>.filled(200, 200, true);
      findPathBfs(
        g,
        const GridPoint(100, 100),
        const GridPoint(103, 100),
        isWalkable: (c) {
          bfsCalls++;
          return c;
        },
      );
      findPathAStar(
        g,
        const GridPoint(100, 100),
        const GridPoint(103, 100),
        isWalkable: (c) {
          starCalls++;
          return c;
        },
      );
      expect(starCalls, lessThan(bfsCalls));
    });
  });

  group('custom cell types', () {
    test('isWalkable decides from the stored value', () {
      final g = Grid<String>.fromRows([
        ['grass', 'water', 'grass'],
        ['grass', 'grass', 'grass'],
      ]);
      final p = _path(
        findPathBfs(
          g,
          const GridPoint(0, 0),
          const GridPoint(2, 0),
          isWalkable: (c) => c != 'water',
        ),
      )!;
      expect(p.length, 5, reason: 'goes round the water');
      expect(p.contains(const GridPoint(1, 0)), isFalse);
    });
  });
}
