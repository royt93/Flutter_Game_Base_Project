import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/minesweeper_engine.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

MinesweeperEngine _make({
  int width = 9,
  int height = 9,
  int mines = 10,
  int seed = 1,
}) =>
    (MinesweeperEngine.create(
              width: width,
              height: height,
              mines: mines,
              seed: seed,
            )
            as SdkSuccess<MinesweeperEngine>)
        .value;

List<GridPoint> _reveal(MinesweeperEngine e, int x, int y) =>
    (e.reveal(GridPoint(x, y)) as SdkSuccess<List<GridPoint>>).value;

bool _flag(MinesweeperEngine e, int x, int y) =>
    (e.toggleFlag(GridPoint(x, y)) as SdkSuccess<bool>).value;

List<GridPoint> _chord(MinesweeperEngine e, int x, int y) =>
    (e.chord(GridPoint(x, y)) as SdkSuccess<List<GridPoint>>).value;

Set<int> _mines(MinesweeperEngine e) =>
    ((e.toJson()['mines'] as List?) ?? const []).cast<int>().toSet();

void _invalid(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

// An independent count: for every cell, a plain double loop over the 3x3 block.
int _countAround(Set<int> mines, int w, int h, int x, int y) {
  var n = 0;
  for (var yy = y - 1; yy <= y + 1; yy++) {
    for (var xx = x - 1; xx <= x + 1; xx++) {
      if (xx == x && yy == y) continue;
      if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
      if (mines.contains(yy * w + xx)) n++;
    }
  }
  return n;
}

// The classic cascade written recursively, from a snapshot of the board.
// [open] are the cells already open, [flags] the flagged cells.
Set<int> _cascade(
  Set<int> mines,
  int w,
  int h,
  Set<int> open,
  Set<int> flags,
  int start,
) {
  final out = <int>{};
  void visit(int i) {
    if (open.contains(i) || flags.contains(i) || !out.add(i)) return;
    if (mines.contains(i)) return;
    final x = i % w, y = i ~/ w;
    if (_countAround(mines, w, h, x, y) != 0) return;
    for (var yy = y - 1; yy <= y + 1; yy++) {
      for (var xx = x - 1; xx <= x + 1; xx++) {
        if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
        visit(yy * w + xx);
      }
    }
  }

  visit(start);
  return out;
}

Set<int> _asIndexes(List<GridPoint> cells, int w) => {
  for (final c in cells) c.y * w + c.x,
};

// A 3 x 3 board with 2 mines, put into an exact state through restore. Cell
// numbers are y * 3 + x, so the centre is 4 and the mines are usually the two
// top corners 0 and 2.
MinesweeperEngine _crafted({
  List<int> revealed = const [],
  List<int> flags = const [],
  int? exploded,
}) {
  final e = _make(width: 3, height: 3, mines: 2, seed: 1);
  final r = e.restore({
    'width': 3,
    'height': 3,
    'mineCount': 2,
    'seed': 1,
    'mines': const [0, 2],
    'revealed': revealed,
    'flags': flags,
    'exploded': exploded,
  });
  expect(r.isSuccess, isTrue, reason: 'crafted state must be valid');
  return e;
}

void main() {
  group('settings', () {
    test(
      'size 2..50 and mines 1..cells-1, anything else is a validation failure',
      () {
        for (final (w, h, m) in [
          (1, 5, 1),
          (5, 1, 1),
          (51, 5, 1),
          (5, 51, 1),
          (0, 0, 1),
          (-3, 5, 1),
          (5, 5, 0),
          (5, 5, -1),
          (5, 5, 25),
          (2, 2, 4),
          (50, 50, 2500),
        ]) {
          _invalid(
            MinesweeperEngine.create(width: w, height: h, mines: m, seed: 1),
          );
        }
        for (final (w, h, m) in [
          (2, 2, 1),
          (2, 2, 3),
          (50, 50, 2499),
          (30, 16, 99),
        ]) {
          expect(
            MinesweeperEngine.create(width: w, height: h, mines: m, seed: 0),
            isA<SdkSuccess<MinesweeperEngine>>(),
            reason: '$w x $h, $m',
          );
        }
      },
    );

    test('a new game is playing, shows nothing, and has no mines yet', () {
      final e = _make();
      expect(e.status, MinesweeperStatus.playing);
      expect(
        [e.flagCount, e.minesRemaining, e.safeCellsRemaining],
        [0, 10, 71],
      );
      expect(e.toJson()['mines'], isNull);
      for (var y = 0; y < 9; y++) {
        for (var x = 0; x < 9; x++) {
          expect(e.view(GridPoint(x, y)), MineCellView.hidden);
          expect(e.numberAt(GridPoint(x, y)), isNull);
        }
      }
    });

    test('any seed is accepted, including negative and huge', () {
      for (final seed in [0, -1, 1 << 40, -(1 << 50)]) {
        final e = _make(seed: seed);
        _reveal(e, 4, 4);
        expect(_mines(e).length, 10);
      }
    });
  });

  group('placing the mines', () {
    test(
      'mines are placed on the first reveal: right count, distinct, on the board',
      () {
        for (var seed = 0; seed < 100; seed++) {
          final e = _make(seed: seed);
          _reveal(e, seed % 9, (seed ~/ 9) % 9);
          final mines = _mines(e);
          expect(mines.length, 10, reason: 'seed $seed');
          expect(mines.every((i) => i >= 0 && i < 81), isTrue);
        }
      },
    );

    test('the first reveal never hits a mine, nor any cell around it', () {
      for (var seed = 0; seed < 200; seed++) {
        final w = 5 + seed % 8, h = 5 + (seed ~/ 3) % 8;
        final e = _make(width: w, height: h, mines: (w * h) ~/ 5, seed: seed);
        final x = seed % w, y = (seed * 7) % h;
        _reveal(e, x, y);
        expect(e.status, isNot(MinesweeperStatus.lost), reason: 'seed $seed');
        final mines = _mines(e);
        for (var yy = y - 1; yy <= y + 1; yy++) {
          for (var xx = x - 1; xx <= x + 1; xx++) {
            if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
            expect(mines.contains(yy * w + xx), isFalse, reason: 'seed $seed');
          }
        }
        expect(e.numberAt(GridPoint(x, y)), 0);
      }
    });

    test('a crowded board keeps only the first cell free', () {
      // 3 x 3 with 8 mines: the neighbourhood cannot be kept free.
      for (var seed = 0; seed < 50; seed++) {
        final e = _make(width: 3, height: 3, mines: 8, seed: seed);
        _reveal(e, 1, 1);
        expect(_mines(e).contains(4), isFalse);
        expect(_mines(e).length, 8);
        expect(e.numberAt(const GridPoint(1, 1)), 8);
        // The centre was the only safe cell, so opening it wins at once.
        expect(e.status, MinesweeperStatus.won);
      }
      // 4 x 4, 10 mines: a corner click has a 4-cell neighbourhood and room (12 >= 10).
      final e = _make(width: 4, height: 4, mines: 10, seed: 3);
      _reveal(e, 0, 0);
      final mines = _mines(e);
      expect([0, 1, 4, 5].any(mines.contains), isFalse);
    });

    test('the same settings and first cell always give the same mines', () {
      for (final first in [(0, 0), (4, 4), (8, 8)]) {
        final a = _make(seed: 7), b = _make(seed: 7);
        _reveal(a, first.$1, first.$2);
        _reveal(b, first.$1, first.$2);
        expect(a.toJson()['mines'], b.toJson()['mines']);
      }
    });

    test('different seeds usually give different boards', () {
      final boards = <String>{};
      for (var seed = 0; seed < 50; seed++) {
        final e = _make(seed: seed);
        _reveal(e, 4, 4);
        boards.add(jsonEncode(e.toJson()['mines']));
      }
      expect(boards.length, greaterThan(45));
    });

    test('every cell can host a mine in some game (no blind spot)', () {
      final seen = <int>{};
      for (var seed = 0; seed < 400; seed++) {
        final e = _make(width: 6, height: 6, mines: 8, seed: seed);
        _reveal(e, 0, 0);
        seen.addAll(_mines(e));
      }
      // Everything except the cells kept free around the corner (0,0).
      expect(seen, {for (var i = 0; i < 36; i++) i}.difference({0, 1, 6, 7}));
    });

    test('revealing a flagged cell first does not place the mines', () {
      final e = _make();
      _flag(e, 4, 4);
      expect(_reveal(e, 4, 4), isEmpty);
      expect(e.toJson()['mines'], isNull);
    });
  });

  group('numbers', () {
    test('every opened number matches an independent count', () {
      for (var seed = 0; seed < 100; seed++) {
        final e = _make(seed: seed);
        _reveal(e, 4, 4);
        final mines = _mines(e);
        for (var y = 0; y < 9; y++) {
          for (var x = 0; x < 9; x++) {
            final p = GridPoint(x, y);
            if (e.view(p) == MineCellView.revealed) {
              expect(
                e.numberAt(p),
                _countAround(mines, 9, 9, x, y),
                reason: 'seed $seed $p',
              );
            } else {
              expect(e.numberAt(p), isNull);
            }
          }
        }
      }
    });
  });

  group('cascade', () {
    test(
      'opening an empty cell opens exactly the region the classic rule gives',
      () {
        for (var seed = 0; seed < 300; seed++) {
          final w = 6 + seed % 10, h = 6 + (seed ~/ 5) % 10;
          final e = _make(width: w, height: h, mines: (w * h) ~/ 7, seed: seed);
          final first = (seed * 11) % (w * h);
          final opened = _reveal(e, first % w, first ~/ w);
          final mines = _mines(e);
          final want = _cascade(mines, w, h, {}, {}, first);
          expect(_asIndexes(opened, w), want, reason: 'seed $seed');
          expect(
            opened.length,
            want.length,
            reason: 'no duplicates, seed $seed',
          );
          expect(opened.first, GridPoint(first % w, first ~/ w));
        }
      },
    );

    test('flags are never opened by a cascade and block it', () {
      for (var seed = 0; seed < 200; seed++) {
        const w = 12, h = 12;
        final e = _make(width: w, height: h, mines: 8, seed: seed);
        // Flag a ring of cells, then open somewhere.
        final rnd = Random(seed);
        final flags = <int>{};
        while (flags.length < 15) {
          flags.add(rnd.nextInt(w * h));
        }
        final first = rnd.nextInt(w * h);
        flags.remove(first);
        for (final f in flags) {
          _flag(e, f % w, f ~/ w);
        }
        final opened = _reveal(e, first % w, first ~/ w);
        final mines = _mines(e);
        final want = _cascade(mines, w, h, {}, flags, first);
        expect(_asIndexes(opened, w), want, reason: 'seed $seed');
        for (final f in flags) {
          expect(e.view(GridPoint(f % w, f ~/ w)), MineCellView.flagged);
        }
      }
    });

    test(
      'a diagonal gap between two flagged cells does not stop the cascade',
      () {
        // The empty cell (1,1)-(0,0) are diagonal neighbours; with (1,0) and (0,1)
        // flagged the classic rule still opens (1,1) from (0,0).
        for (var seed = 0; seed < 200; seed++) {
          final e = _make(width: 8, height: 8, mines: 3, seed: seed);
          _flag(e, 1, 0);
          _flag(e, 0, 1);
          final opened = _reveal(e, 0, 0);
          final mines = _mines(e);
          final want = _cascade(mines, 8, 8, {}, {1, 8}, 0);
          expect(_asIndexes(opened, 8), want, reason: 'seed $seed');
          if (e.numberAt(const GridPoint(0, 0)) == 0) {
            expect(e.view(const GridPoint(1, 1)), MineCellView.revealed);
          }
        }
      },
    );

    test('opening a numbered cell opens just that cell', () {
      final e = _make(seed: 5);
      _reveal(e, 4, 4);
      final mines = _mines(e);
      for (var i = 0; i < 81; i++) {
        final p = GridPoint(i % 9, i ~/ 9);
        if (e.view(p) == MineCellView.hidden &&
            !mines.contains(i) &&
            _countAround(mines, 9, 9, p.x, p.y) > 0) {
          expect(_reveal(e, p.x, p.y), [p]);
          return;
        }
      }
      fail('no hidden numbered cell found');
    });

    test('opening an open or flagged cell does nothing', () {
      final e = _make(seed: 2);
      final first = _reveal(e, 4, 4);
      expect(_reveal(e, 4, 4), isEmpty);
      _flag(e, 0, 0);
      expect(_reveal(e, 0, 0), isEmpty);
      expect(first, isNotEmpty);
    });
  });

  group('losing and winning', () {
    test('opening a mine loses, returns that cell, and shows the mines', () {
      final e = _make(seed: 3);
      _reveal(e, 4, 4);
      final mines = _mines(e);
      final hit = mines.first;
      final p = GridPoint(hit % 9, hit ~/ 9);
      expect(_reveal(e, p.x, p.y), [p]);
      expect(e.status, MinesweeperStatus.lost);
      expect(e.view(p), MineCellView.exploded);
      for (final m in mines.difference({hit})) {
        expect(e.view(GridPoint(m % 9, m ~/ 9)), MineCellView.mine);
      }
    });

    test(
      'wrong flags are shown when the game is lost, right ones stay flags',
      () {
        final e = _make(seed: 4);
        _reveal(e, 4, 4);
        final mines = _mines(e).toList();
        final rightFlag = mines[1];
        _flag(e, rightFlag % 9, rightFlag ~/ 9);
        final safe = [
          for (var i = 0; i < 81; i++)
            if (!mines.contains(i) &&
                e.view(GridPoint(i % 9, i ~/ 9)) == MineCellView.hidden)
              i,
        ].first;
        _flag(e, safe % 9, safe ~/ 9);
        _reveal(e, mines[0] % 9, mines[0] ~/ 9);
        expect(e.status, MinesweeperStatus.lost);
        expect(
          e.view(GridPoint(rightFlag % 9, rightFlag ~/ 9)),
          MineCellView.flagged,
        );
        expect(e.view(GridPoint(safe % 9, safe ~/ 9)), MineCellView.wrongFlag);
      },
    );

    test('opening every safe cell wins and shows all mines flagged', () {
      for (var seed = 0; seed < 30; seed++) {
        final e = _make(seed: seed);
        _reveal(e, 4, 4);
        final mines = _mines(e);
        for (var i = 0; i < 81; i++) {
          if (!mines.contains(i)) _reveal(e, i % 9, i ~/ 9);
        }
        expect(e.status, MinesweeperStatus.won, reason: 'seed $seed');
        expect(e.safeCellsRemaining, 0);
        for (final m in mines) {
          expect(e.view(GridPoint(m % 9, m ~/ 9)), MineCellView.flagged);
        }
      }
    });

    test('the game is not won while a safe cell is still closed', () {
      var checked = 0;
      for (var seed = 0; seed < 60 && checked < 5; seed++) {
        final e = _make(seed: seed);
        _reveal(e, 4, 4);
        final mines = _mines(e);
        bool zero(int i) =>
            !mines.contains(i) && _countAround(mines, 9, 9, i % 9, i ~/ 9) == 0;
        // A closed safe cell none of whose neighbours is an empty cell, so no
        // cascade can open it for us.
        final targets = [
          for (var i = 0; i < 81; i++)
            if (!mines.contains(i) &&
                e.view(GridPoint(i % 9, i ~/ 9)) == MineCellView.hidden &&
                [
                  for (var dy = -1; dy <= 1; dy++)
                    for (var dx = -1; dx <= 1; dx++)
                      if ((dx != 0 || dy != 0) &&
                          i % 9 + dx >= 0 &&
                          i % 9 + dx < 9 &&
                          i ~/ 9 + dy >= 0 &&
                          i ~/ 9 + dy < 9)
                        (i ~/ 9 + dy) * 9 + i % 9 + dx,
                ].every((n) => !zero(n)))
              i,
        ];
        if (targets.isEmpty) continue;
        final t = targets.first;
        for (var i = 0; i < 81; i++) {
          if (!mines.contains(i) && i != t) _reveal(e, i % 9, i ~/ 9);
        }
        expect(
          e.view(GridPoint(t % 9, t ~/ 9)),
          MineCellView.hidden,
          reason: 'seed $seed',
        );
        expect(e.status, MinesweeperStatus.playing, reason: 'seed $seed');
        expect(e.safeCellsRemaining, 1);
        _reveal(e, t % 9, t ~/ 9);
        expect(e.status, MinesweeperStatus.won, reason: 'seed $seed');
        checked++;
      }
      expect(checked, greaterThan(0), reason: 'no suitable board found');
    });

    test('after the game ends nothing changes', () {
      final e = _make(seed: 3);
      _reveal(e, 4, 4);
      final mines = _mines(e).toList();
      _reveal(e, mines[0] % 9, mines[0] ~/ 9);
      final before = jsonEncode(e.toJson());
      expect(_reveal(e, 0, 0), isEmpty);
      expect(_flag(e, 0, 0), isFalse);
      expect(_chord(e, 4, 4), isEmpty);
      expect(jsonEncode(e.toJson()), before);
    });

    test('a 2x2 board with 3 mines: the first reveal wins at once', () {
      final e = _make(width: 2, height: 2, mines: 3, seed: 1);
      expect(_reveal(e, 0, 0), [const GridPoint(0, 0)]);
      expect(e.status, MinesweeperStatus.won);
      expect(e.numberAt(const GridPoint(0, 0)), 3);
    });
  });

  group('flags', () {
    test('toggle on and off, counted, and open cells cannot be flagged', () {
      final e = _make();
      expect(_flag(e, 1, 1), isTrue);
      expect(e.view(const GridPoint(1, 1)), MineCellView.flagged);
      expect([e.flagCount, e.minesRemaining], [1, 9]);
      expect(_flag(e, 1, 1), isTrue);
      expect(e.view(const GridPoint(1, 1)), MineCellView.hidden);
      expect([e.flagCount, e.minesRemaining], [0, 10]);
      _reveal(e, 4, 4);
      expect(_flag(e, 4, 4), isFalse);
      expect(e.view(const GridPoint(4, 4)), MineCellView.revealed);
    });

    test(
      'there can be more flags than mines, and the remaining count goes negative',
      () {
        final e = _make(width: 5, height: 5, mines: 2);
        for (var x = 0; x < 5; x++) {
          _flag(e, x, 0);
        }
        expect(e.flagCount, 5);
        expect(e.minesRemaining, -3);
      },
    );
  });

  group('chording', () {
    test('opens every closed neighbour when the flags match the number', () {
      for (var seed = 0; seed < 150; seed++) {
        final e = _make(width: 10, height: 10, mines: 18, seed: seed);
        _reveal(e, 5, 5);
        final mines = _mines(e);
        // Find an open numbered cell with a hidden neighbour; flag its mines.
        for (var i = 0; i < 100; i++) {
          final p = GridPoint(i % 10, i ~/ 10);
          final n = e.numberAt(p);
          if (n == null || n == 0) continue;
          final around = [
            for (var yy = p.y - 1; yy <= p.y + 1; yy++)
              for (var xx = p.x - 1; xx <= p.x + 1; xx++)
                if ((xx != p.x || yy != p.y) &&
                    xx >= 0 &&
                    yy >= 0 &&
                    xx < 10 &&
                    yy < 10)
                  yy * 10 + xx,
          ];
          final hidden = around
              .where(
                (c) =>
                    e.view(GridPoint(c % 10, c ~/ 10)) == MineCellView.hidden,
              )
              .toList();
          final mineCells = around.where(mines.contains).toList();
          if (hidden.isEmpty ||
              mineCells.length != hidden.where(mines.contains).length) {
            continue;
          }
          for (final m in mineCells) {
            _flag(e, m % 10, m ~/ 10);
          }
          final open = <int>{
            for (var c = 0; c < 100; c++)
              if (e.view(GridPoint(c % 10, c ~/ 10)) == MineCellView.revealed)
                c,
          };
          final flags = mineCells.toSet();
          final targets = around.where(
            (c) => !flags.contains(c) && !open.contains(c),
          );
          final want = <int>{};
          for (final t in targets) {
            want.addAll(_cascade(mines, 10, 10, open.union(want), flags, t));
          }
          final got = _chord(e, p.x, p.y);
          expect(_asIndexes(got, 10), want, reason: 'seed $seed $p');
          expect(e.status, isNot(MinesweeperStatus.lost));
          return;
        }
      }
      fail('no chordable cell found in 150 games');
    });

    test(
      'does nothing when the flag count does not match, or on a zero or closed cell',
      () {
        final e = _make(seed: 5);
        _reveal(e, 4, 4);
        final before = jsonEncode(e.toJson());
        expect(_chord(e, 4, 4), isEmpty, reason: 'a zero cell');
        for (var i = 0; i < 81; i++) {
          final p = GridPoint(i % 9, i ~/ 9);
          final n = e.numberAt(p);
          if (n != null && n > 0) {
            expect(_chord(e, p.x, p.y), isEmpty, reason: 'no flags around $p');
          } else if (e.view(p) == MineCellView.hidden) {
            expect(_chord(e, p.x, p.y), isEmpty, reason: 'closed $p');
          }
        }
        expect(jsonEncode(e.toJson()), before);
      },
    );

    test('a wrong flag makes chording open a mine and lose', () {
      var lost = 0;
      for (var seed = 0; seed < 200 && lost < 3; seed++) {
        final e = _make(width: 10, height: 10, mines: 20, seed: seed);
        _reveal(e, 5, 5);
        final mines = _mines(e);
        for (var i = 0; i < 100; i++) {
          final p = GridPoint(i % 10, i ~/ 10);
          final n = e.numberAt(p);
          if (n == null || n == 0) continue;
          final around = [
            for (var yy = p.y - 1; yy <= p.y + 1; yy++)
              for (var xx = p.x - 1; xx <= p.x + 1; xx++)
                if ((xx != p.x || yy != p.y) &&
                    xx >= 0 &&
                    yy >= 0 &&
                    xx < 10 &&
                    yy < 10)
                  yy * 10 + xx,
          ];
          final closedSafe = around
              .where(
                (c) =>
                    !mines.contains(c) &&
                    e.view(GridPoint(c % 10, c ~/ 10)) == MineCellView.hidden,
              )
              .toList();
          final closedMines = around
              .where(
                (c) =>
                    mines.contains(c) &&
                    e.view(GridPoint(c % 10, c ~/ 10)) == MineCellView.hidden,
              )
              .toList();
          if (closedSafe.isEmpty || closedMines.length < n) continue;
          // Flag one safe cell and n-1 mines: the count matches but one flag is wrong.
          _flag(e, closedSafe.first % 10, closedSafe.first ~/ 10);
          for (final m in closedMines.take(n - 1)) {
            _flag(e, m % 10, m ~/ 10);
          }
          _chord(e, p.x, p.y);
          expect(e.status, MinesweeperStatus.lost, reason: 'seed $seed $p');
          lost++;
          break;
        }
      }
      expect(lost, greaterThan(0));
    });
  });

  group('exact situations', () {
    test('mine layouts match an independent computation of the algorithm', () {
      // Worked out separately in Python from the documented algorithm and the
      // SeededRandom recipe: free area, then a partial Fisher-Yates shuffle.
      for (final (w, h, m, seed, first, want) in [
        (9, 9, 10, 1, 40, [11, 25, 29, 47, 60, 62, 66, 69, 73, 79]),
        (10, 8, 12, 7, 0, [12, 25, 29, 30, 31, 37, 40, 54, 65, 67, 72, 77]),
        (4, 4, 7, 3, 5, [3, 7, 11, 12, 13, 14, 15]),
        (4, 4, 8, 3, 5, [0, 3, 4, 10, 11, 12, 14, 15]),
        (5, 5, 6, -5, 24, [5, 6, 8, 11, 14, 16]),
      ]) {
        final e = _make(width: w, height: h, mines: m, seed: seed);
        _reveal(e, first % w, first ~/ w);
        expect(
          _mines(e).toList()..sort(),
          want,
          reason: '$w x $h, $m mines, seed $seed',
        );
      }
    });

    test(
      'a lost game does not count the exploded mine as an opened safe cell',
      () {
        // 3x3 with mines 0 and 2; open the centre (safe) then the mine at 0.
        final e = _crafted(revealed: [4, 0], exploded: 0);
        expect(e.status, MinesweeperStatus.lost);
        // 9 cells - 2 mines = 7 safe; only the centre is open, so 6 remain.
        expect(e.safeCellsRemaining, 6);
        final fresh = _crafted();
        expect(fresh.safeCellsRemaining, 7);
      },
    );

    test('the cell that was opened as a mine has no number', () {
      final e = _crafted(revealed: [4, 0], exploded: 0);
      expect(e.status, MinesweeperStatus.lost);
      expect(e.numberAt(const GridPoint(0, 0)), isNull);
      expect(e.numberAt(const GridPoint(1, 1)), 2);
    });

    test('chord: the first mine opened is the one that exploded', () {
      final e = _crafted(revealed: [4], flags: [3, 5]); // two WRONG flags
      final opened = _chord(e, 1, 1);
      expect(e.status, MinesweeperStatus.lost);
      expect(_asIndexes(opened, 3), {0, 1, 6, 7, 8});
      expect(e.view(const GridPoint(0, 0)), MineCellView.exploded);
      expect(e.view(const GridPoint(2, 0)), MineCellView.mine);
      expect(e.view(const GridPoint(0, 1)), MineCellView.wrongFlag);
    });

    test('a lost chord game saves and restores with one open mine', () {
      final e = _crafted(revealed: [4], flags: [3, 5]);
      _chord(e, 1, 1);
      final copy = _make(width: 3, height: 3, mines: 2);
      expect(copy.restore(e.toJson()).isSuccess, isTrue);
      expect(jsonEncode(copy.toJson()), jsonEncode(e.toJson()));
      expect(copy.status, MinesweeperStatus.lost);
    });

    test('chord: does nothing after the game is over', () {
      final e = _crafted(revealed: [4, 0], flags: [3, 5], exploded: 0);
      final before = jsonEncode(e.toJson());
      expect(_chord(e, 1, 1), isEmpty);
      expect(jsonEncode(e.toJson()), before);
    });

    test('chord: does nothing on a cell that is still closed', () {
      final e = _crafted(flags: [3, 5]);
      final before = jsonEncode(e.toJson());
      expect(_chord(e, 1, 1), isEmpty);
      expect(jsonEncode(e.toJson()), before);
    });

    test('chord: does nothing with more flags than the number', () {
      final e = _crafted(revealed: [4], flags: [3, 5, 7]);
      final before = jsonEncode(e.toJson());
      expect(_chord(e, 1, 1), isEmpty);
      expect(jsonEncode(e.toJson()), before);
    });

    test('chord: does nothing with fewer flags than the number', () {
      final e = _crafted(revealed: [4], flags: [0]);
      final before = jsonEncode(e.toJson());
      expect(_chord(e, 1, 1), isEmpty);
      expect(jsonEncode(e.toJson()), before);
    });

    test('chord: right flags open the safe neighbours and keep the flags', () {
      final e = _crafted(revealed: [4], flags: [0, 2]);
      final opened = _chord(e, 1, 1);
      expect(e.status, isNot(MinesweeperStatus.lost));
      expect(_asIndexes(opened, 3), {1, 3, 5, 6, 7, 8});
      expect(e.view(const GridPoint(0, 0)), MineCellView.flagged);
      expect(e.view(const GridPoint(2, 0)), MineCellView.flagged);
    });

    test('chord on an empty cell opens a neighbour a flag had left closed', () {
      for (var seed = 0; seed < 20; seed++) {
        final e = _make(seed: seed);
        _flag(e, 5, 5); // next to the first cell, so the cascade skips it
        _reveal(e, 4, 4);
        expect(e.numberAt(const GridPoint(4, 4)), 0);
        expect(e.view(const GridPoint(5, 5)), MineCellView.flagged);
        _flag(e, 5, 5); // take the flag off again
        final opened = _chord(e, 4, 4);
        expect(opened.first, const GridPoint(5, 5), reason: 'seed $seed');
        expect(e.view(const GridPoint(5, 5)), MineCellView.revealed);
        expect(e.status, isNot(MinesweeperStatus.lost));
      }
    });
  });

  group('cells off the board', () {
    test('actions are validation failures, readers throw RangeError', () {
      final e = _make(width: 4, height: 3, mines: 2);
      for (final p in [
        const GridPoint(-1, 0),
        const GridPoint(0, -1),
        const GridPoint(4, 0),
        const GridPoint(0, 3),
        const GridPoint(99, 99),
      ]) {
        _invalid(e.reveal(p));
        _invalid(e.toggleFlag(p));
        _invalid(e.chord(p));
        expect(() => e.view(p), throwsRangeError);
        expect(() => e.numberAt(p), throwsRangeError);
      }
      expect(
        e.toJson()['mines'],
        isNull,
        reason: 'no mines placed by a bad cell',
      );
    });
  });

  group('save and restore', () {
    MinesweeperEngine played(int seed) {
      final e = _make(width: 10, height: 8, mines: 12, seed: seed);
      _reveal(e, 5, 4);
      _flag(e, 0, 0);
      _flag(e, 9, 7);
      return e;
    }

    test('a round trip gives the same game in every cell', () {
      for (var seed = 0; seed < 40; seed++) {
        final a = played(seed);
        final saved =
            jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
        final b = _make(width: 10, height: 8, mines: 12, seed: seed);
        expect(b.restore(saved).isSuccess, isTrue, reason: 'seed $seed');
        expect(b.toJson(), a.toJson());
        expect(b.status, a.status);
        expect(
          [b.flagCount, b.safeCellsRemaining],
          [a.flagCount, a.safeCellsRemaining],
        );
        for (var y = 0; y < 8; y++) {
          for (var x = 0; x < 10; x++) {
            expect(b.view(GridPoint(x, y)), a.view(GridPoint(x, y)));
            expect(b.numberAt(GridPoint(x, y)), a.numberAt(GridPoint(x, y)));
          }
        }
      }
    });

    test('a restored game plays on exactly like the original', () {
      final a = played(11),
          b = _make(width: 10, height: 8, mines: 12, seed: 11);
      b.restore(jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>);
      final rnd = Random(3);
      for (var k = 0; k < 60; k++) {
        final p = GridPoint(rnd.nextInt(10), rnd.nextInt(8));
        if (rnd.nextInt(4) == 0) {
          expect(_flag(a, p.x, p.y), _flag(b, p.x, p.y));
        } else {
          expect(_reveal(a, p.x, p.y), _reveal(b, p.x, p.y));
        }
        expect(a.toJson(), b.toJson());
      }
    });

    test(
      'a game saved before the first reveal resumes with the same future mines',
      () {
        final a = _make(seed: 8);
        _flag(a, 2, 2);
        final b = _make(seed: 8);
        expect(b.restore(a.toJson()).isSuccess, isTrue);
        _reveal(a, 4, 4);
        _reveal(b, 4, 4);
        expect(a.toJson(), b.toJson());
      },
    );

    test('a lost and a won game restore with the right status', () {
      final lost = _make(seed: 3);
      _reveal(lost, 4, 4);
      final m = _mines(lost).first;
      _reveal(lost, m % 9, m ~/ 9);
      final copy = _make(seed: 3)..restore(lost.toJson());
      expect(copy.status, MinesweeperStatus.lost);
      expect(copy.view(GridPoint(m % 9, m ~/ 9)), MineCellView.exploded);

      final won = _make(seed: 4);
      _reveal(won, 4, 4);
      for (var i = 0; i < 81; i++) {
        if (!_mines(won).contains(i)) _reveal(won, i % 9, i ~/ 9);
      }
      final copy2 = _make(seed: 4)..restore(won.toJson());
      expect(copy2.status, MinesweeperStatus.won);
    });

    test('restoring over a game in progress replaces everything', () {
      final a = played(2);
      final b = _make(width: 10, height: 8, mines: 12, seed: 2);
      _reveal(b, 0, 0);
      _flag(b, 3, 3);
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(b.toJson(), a.toJson());
      final fresh = _make(width: 10, height: 8, mines: 12, seed: 2);
      b.restore(fresh.toJson());
      expect(b.toJson()['mines'], isNull);
      expect(b.flagCount, 0);
    });

    test('bad saves fail with validation and change nothing', () {
      final e = played(9);
      final before = jsonEncode(e.toJson());
      final good = e.toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final mines = (good['mines'] as List).cast<int>();
      final revealed = (good['revealed'] as List).cast<int>();
      final safeClosed = [
        for (var i = 0; i < 80; i++)
          if (!mines.contains(i) &&
              !revealed.contains(i) &&
              !(good['flags'] as List).contains(i))
            i,
      ].first;
      for (final bad in <Map<String, Object?>>[
        {},
        with_('width', 9),
        with_('height', 9),
        with_('mineCount', 11),
        with_('seed', 99),
        with_('width', '10'),
        with_('mines', 'x'),
        with_('mines', mines.sublist(1)),
        with_('mines', [...mines, safeClosed]),
        with_('mines', [mines.first, ...mines.skip(1).map((_) => mines.first)]),
        with_('mines', [...mines.skip(1), 80]),
        with_('mines', [...mines.skip(1), -1]),
        with_('mines', [...mines.skip(1), '3']),
        with_('mines', [...mines.skip(1), 2.0]),
        with_('revealed', 'x'),
        with_('revealed', [...revealed, revealed.first]),
        with_('revealed', [...revealed, 80]),
        with_('revealed', [...revealed, -1]),
        with_('revealed', [...revealed, null]),
        with_('revealed', [...revealed, mines.first]),
        with_('flags', 'x'),
        with_('flags', [
          (good['flags'] as List).first,
          (good['flags'] as List).first,
        ]),
        with_('flags', [...(good['flags'] as List), revealed.first]),
        with_('flags', [80]),
        with_('exploded', 'x'),
        with_('exploded', 80),
        with_('exploded', -1),
        with_('exploded', safeClosed),
        with_('exploded', revealed.first),
        with_('exploded', mines.first),
        {...good, 'mines': null},
        {...good, 'mines': null, 'revealed': <int>[], 'exploded': 3},
      ]) {
        final r = e.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(e.toJson()), before, reason: '$bad');
      }
    });

    test('a hand-edited save cannot make the status lie', () {
      final a = played(10);
      final saved = a.toJson();
      // Claiming "won" is not possible: there is no status field to edit.
      expect(saved.containsKey('status'), isFalse);
      final b = _make(width: 10, height: 8, mines: 12, seed: 10);
      b.restore({...saved, 'status': 'won'});
      expect(b.status, MinesweeperStatus.playing);
    });
  });
}
