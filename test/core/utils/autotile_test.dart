import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/autotile.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

// '#' is solid, anything else is open.
Grid<bool> _g(List<String> rows) => Grid.fromRows([
  for (final r in rows) r.split('').map((c) => c == '#').toList(),
]);

int _m4(Grid<bool> g, int x, int y, {required bool outside}) =>
    (autotileMask4(g, GridPoint(x, y), isSolid: (s) => s, outside: outside)
            as SdkSuccess<int>)
        .value;

int _m8(Grid<bool> g, int x, int y, {required bool outside}) =>
    (autotileMask8(g, GridPoint(x, y), isSolid: (s) => s, outside: outside)
            as SdkSuccess<int>)
        .value;

void main() {
  // Plus shape:  . # .
  //              # # #
  //              . # .
  final plus = _g(['.#.', '###', '.#.']);

  group('single cells (worked out by hand)', () {
    test('the centre of a plus touches all four sides, no diagonals', () {
      expect(_m4(plus, 1, 1, outside: false), 15);
      expect(_m8(plus, 1, 1, outside: false), 1 + 4 + 16 + 64);
    });

    test('a corner of the plus, edge treated as open', () {
      expect(_m4(plus, 0, 0, outside: false), 2 + 4);
      expect(_m8(plus, 0, 0, outside: false), 4 + 8 + 16);
    });

    test('the same corner with the edge treated as solid', () {
      expect(_m4(plus, 0, 0, outside: true), 15);
      expect(_m8(plus, 0, 0, outside: true), 255);
    });

    test('a 1x1 grid depends only on the outside rule', () {
      final one = _g(['#']);
      expect(_m4(one, 0, 0, outside: false), 0);
      expect(_m8(one, 0, 0, outside: false), 0);
      expect(_m4(one, 0, 0, outside: true), 15);
      expect(_m8(one, 0, 0, outside: true), 255);
    });

    test('the cell itself does not count', () {
      expect(_m4(_g(['#']), 0, 0, outside: false), 0);
      expect(_m4(_g(['.']), 0, 0, outside: false), 0);
      expect(_m8(_g(['###', '#.#', '###']), 1, 1, outside: false), 255);
      expect(_m8(_g(['###', '###', '###']), 1, 1, outside: false), 255);
    });

    test('each side sets its own bit', () {
      for (final (dx, dy, bit4, bit8) in [
        (0, -1, 1, 1),
        (1, 0, 2, 4),
        (0, 1, 4, 16),
        (-1, 0, 8, 64),
        (1, -1, 0, 2),
        (1, 1, 0, 8),
        (-1, 1, 0, 32),
        (-1, -1, 0, 128),
      ]) {
        final rows = [
          for (var y = 0; y < 3; y++)
            [for (var x = 0; x < 3; x++) x == 1 + dx && y == 1 + dy ? '#' : '.']
                .join(),
        ];
        final g = _g(rows);
        expect(_m4(g, 1, 1, outside: false), bit4, reason: 'd $dx,$dy');
        expect(_m8(g, 1, 1, outside: false), bit8, reason: 'd $dx,$dy');
      }
    });

    test('works with any cell type through isSolid', () {
      final g = Grid<String>.fromRows([
        ['wall', 'floor', 'wall'],
      ]);
      final r = autotileMask4(
        g,
        const GridPoint(1, 0),
        isSolid: (c) => c == 'wall',
        outside: false,
      );
      expect((r as SdkSuccess<int>).value, 2 + 8);
    });
  });

  group('reduceMask8 (the 47 tile cases)', () {
    test('known values', () {
      expect(reduceMask8(0), 0);
      expect(reduceMask8(255), 255);
      expect(reduceMask8(2), 0, reason: 'north-east alone: no corner to fill');
      expect(reduceMask8(7), 7, reason: 'north + north-east + east');
      expect(reduceMask8(129), 1, reason: 'north + north-west, west is open');
      expect(reduceMask8(193), 193, reason: 'north + west + north-west');
    });

    test('all 256 masks reduce to exactly 47 different values', () {
      final values = {for (var m = 0; m < 256; m++) reduceMask8(m)};
      expect(values.length, 47);
    });

    test('reducing twice changes nothing and never adds a bit', () {
      for (var m = 0; m < 256; m++) {
        final r = reduceMask8(m);
        expect(reduceMask8(r), r, reason: 'mask $m');
        expect(r & ~m, 0, reason: 'mask $m gained a bit');
        expect(r & 0x55, m & 0x55, reason: 'sides are never dropped');
      }
    });

    test('masks that look the same on screen reduce the same', () {
      // The diagonal is filled in or not; with an open side it cannot show.
      expect(reduceMask8(0x01 | 0x02), reduceMask8(0x01));
      expect(reduceMask8(0x04 | 0x02), reduceMask8(0x04));
      expect(reduceMask8(0x01 | 0x04 | 0x02), isNot(reduceMask8(0x01 | 0x04)));
    });

    test('a bad mask is an ArgumentError', () {
      for (final m in [-1, 256, 1000]) {
        expect(() => reduceMask8(m), throwsArgumentError);
      }
    });
  });

  group('whole grids', () {
    test('autotileGrid4/8 equal the per-cell masks (random boards)', () {
      final rnd = Random(6);
      for (var run = 0; run < 60; run++) {
        final w = 1 + rnd.nextInt(9);
        final h = 1 + rnd.nextInt(9);
        final g = Grid<bool>.generate(w, h, (_) => rnd.nextBool());
        for (final outside in [false, true]) {
          final g4 = autotileGrid4(g, isSolid: (s) => s, outside: outside);
          final g8 = autotileGrid8(g, isSolid: (s) => s, outside: outside);
          expect([g4.width, g4.height], [w, h]);
          expect([g8.width, g8.height], [w, h]);
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              expect(g4[GridPoint(x, y)], _m4(g, x, y, outside: outside));
              expect(g8[GridPoint(x, y)], _m8(g, x, y, outside: outside));
            }
          }
        }
      }
    });

    test('matches a plain reference written separately (random boards)', () {
      final rnd = Random(10);
      for (var run = 0; run < 100; run++) {
        final w = 1 + rnd.nextInt(8);
        final h = 1 + rnd.nextInt(8);
        final cells = [
          for (var y = 0; y < h; y++)
            [for (var x = 0; x < w; x++) rnd.nextInt(3) == 0],
        ];
        final g = Grid<bool>.fromRows(cells);
        for (final outside in [false, true]) {
          bool solid(int x, int y) =>
              x < 0 || y < 0 || x >= w || y >= h ? outside : cells[y][x];
          for (var y = 0; y < h; y++) {
            for (var x = 0; x < w; x++) {
              final n = solid(x, y - 1), e = solid(x + 1, y);
              final s = solid(x, y + 1), wst = solid(x - 1, y);
              final ne = solid(x + 1, y - 1), se = solid(x + 1, y + 1);
              final sw = solid(x - 1, y + 1), nw = solid(x - 1, y - 1);
              int b(bool v, int bit) => v ? bit : 0;
              expect(
                _m4(g, x, y, outside: outside),
                b(n, 1) + b(e, 2) + b(s, 4) + b(wst, 8),
              );
              expect(
                _m8(g, x, y, outside: outside),
                b(n, 1) +
                    b(ne, 2) +
                    b(e, 4) +
                    b(se, 8) +
                    b(s, 16) +
                    b(sw, 32) +
                    b(wst, 64) +
                    b(nw, 128),
              );
            }
          }
        }
      }
    });

    test('two touching solid cells point at each other', () {
      final rnd = Random(2);
      for (var run = 0; run < 50; run++) {
        final g = Grid<bool>.generate(6, 6, (_) => rnd.nextBool());
        for (var y = 0; y < 6; y++) {
          for (var x = 0; x < 5; x++) {
            if (g[GridPoint(x, y)] && g[GridPoint(x + 1, y)]) {
              expect(_m4(g, x, y, outside: false) & 2, 2);
              expect(_m4(g, x + 1, y, outside: false) & 8, 8);
            }
          }
        }
      }
    });

    test('the input grid is not changed', () {
      final g = _g(['#.#', '.#.']);
      autotileGrid8(g, isSolid: (s) => s, outside: true);
      expect(g[const GridPoint(0, 0)], isTrue);
      expect(g[const GridPoint(1, 0)], isFalse);
    });
  });

  group('points outside the grid', () {
    test('are validation failures, never throws', () {
      final g = _g(['##', '##']);
      for (final p in [
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
        const GridPoint(2, 0),
        const GridPoint(0, 2),
      ]) {
        for (final r in [
          autotileMask4(g, p, isSolid: (s) => s, outside: false),
          autotileMask8(g, p, isSolid: (s) => s, outside: true),
        ]) {
          expect(r, isA<SdkFailure<int>>(), reason: '$p');
          expect((r as SdkFailure<int>).kind, SdkErrorKind.validation);
        }
      }
    });
  });
}
