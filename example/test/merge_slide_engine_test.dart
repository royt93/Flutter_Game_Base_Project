import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/game/merge_slide_engine.dart';
import 'support/leak_tracking.dart';

MergeSlideEngine _engine({int seed = 1, int size = 4, int target = 2048}) =>
    MergeSlideEngine(random: SeededRandom(seed), size: size, target: target);

/// An engine holding exactly [rows] (a 4x4 board), via the save format.
MergeSlideEngine _with(
  List<List<int>> rows, {
  int seed = 1,
  int target = 2048,
  int score = 0,
}) {
  final e = _engine(seed: seed, size: rows.length, target: target);
  final r = e.restore({
    'size': rows.length,
    'cells': [for (final row in rows) ...row],
    'score': score,
    'moves': 0,
  });
  expect(r.isSuccess, isTrue, reason: '$rows');
  return e;
}

List<List<int>> _rows(MergeSlideEngine e) => [
  for (var y = 0; y < e.size; y++)
    [for (var x = 0; x < e.size; x++) e.tileAt(x, y)],
];

int _sum(MergeSlideEngine e) =>
    _rows(e).expand((r) => r).fold(0, (a, b) => a + b);

// A separate, recursive way to slide one line toward index 0: returns the new
// line and the points gained. Not the same loop as the engine's.
(List<int>, int) _refLine(List<int> line) {
  (List<int>, int) go(List<int> t) {
    if (t.length < 2) return (t, 0);
    if (t[0] == t[1]) {
      final rest = go(t.sublist(2));
      return ([t[0] * 2, ...rest.$1], t[0] * 2 + rest.$2);
    }
    final rest = go(t.sublist(1));
    return ([t[0], ...rest.$1], rest.$2);
  }

  final r = go([
    for (final v in line)
      if (v != 0) v,
  ]);
  return ([...r.$1, ...List.filled(line.length - r.$1.length, 0)], r.$2);
}

(List<List<int>>, int) _refSlide(List<List<int>> rows, SwipeDirection d) {
  final n = rows.length;
  var gained = 0;
  final out = [
    for (final r in rows) [...r],
  ];
  List<int> run(List<int> v) {
    final r = _refLine(v);
    gained += r.$2;
    return r.$1;
  }

  for (var i = 0; i < n; i++) {
    switch (d) {
      case SwipeDirection.left:
        out[i] = run(rows[i]);
      case SwipeDirection.right:
        out[i] = run(rows[i].reversed.toList()).reversed.toList();
      case SwipeDirection.up:
        final col = run([for (var y = 0; y < n; y++) rows[y][i]]);
        for (var y = 0; y < n; y++) {
          out[y][i] = col[y];
        }
      case SwipeDirection.down:
        final col = run([for (var y = n - 1; y >= 0; y--) rows[y][i]]);
        for (var y = 0; y < n; y++) {
          out[y][i] = col[n - 1 - y];
        }
    }
  }
  return (out, gained);
}

// Whether the game goes on, worked out separately from the engine.
MergeStatus _refStatus(List<List<int>> rows, int target) {
  final flat = rows.expand((r) => r).toList();
  if (flat.any((v) => v >= target)) return MergeStatus.won;
  if (flat.contains(0)) return MergeStatus.playing;
  final n = rows.length;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (x + 1 < n && rows[y][x] == rows[y][x + 1]) return MergeStatus.playing;
      if (y + 1 < n && rows[y][x] == rows[y + 1][x]) return MergeStatus.playing;
    }
  }
  return MergeStatus.lost;
}

void main() {
  enableLeakTracking();
  group('a new game', () {
    test('starts with two tiles, each 2 or 4, no score, no moves', () {
      for (var seed = 0; seed < 50; seed++) {
        final e = _engine(seed: seed);
        final tiles = _rows(e).expand((r) => r).where((v) => v != 0).toList();
        expect(tiles.length, 2, reason: 'seed $seed');
        expect(tiles.every((v) => v == 2 || v == 4), isTrue);
        expect([e.score, e.moves, e.canUndo], [0, 0, false]);
        expect(e.status, MergeStatus.playing);
      }
    });

    test('the same seed gives the same game', () {
      List<List<List<int>>> play(int seed) {
        final e = _engine(seed: seed);
        final out = <List<List<int>>>[_rows(e)];
        const dirs = SwipeDirection.values;
        for (var i = 0; i < 40; i++) {
          e.slide(dirs[i % 4]);
          out.add(_rows(e));
        }
        return out;
      }

      expect(play(5), play(5));
      expect(play(5), isNot(play(6)));
    });

    test('bad settings are ArgumentErrors', () {
      for (final s in [0, 1, 9, -3]) {
        expect(() => _engine(size: s), throwsArgumentError, reason: 'size $s');
      }
      for (final t in [0, 4, 6, 9, 100, (1 << 20) + 1, 1 << 21, -8]) {
        expect(
          () => _engine(target: t),
          throwsArgumentError,
          reason: 'target $t',
        );
      }
      expect(() => _engine(size: 2), returnsNormally);
      expect(() => _engine(size: 8), returnsNormally);
      expect(() => _engine(target: 8), returnsNormally);
      expect(() => _engine(target: 1 << 20), returnsNormally);
    });
  });

  group('sliding, worked by hand', () {
    test('lines merge once per move, toward the edge', () {
      for (final (row, want, gain) in [
        ([2, 2, 0, 0], [4, 0, 0, 0], 4),
        ([2, 2, 2, 2], [4, 4, 0, 0], 8),
        ([2, 2, 2, 0], [4, 2, 0, 0], 4),
        ([4, 2, 2, 0], [4, 4, 0, 0], 4),
        ([2, 0, 2, 4], [4, 4, 0, 0], 4),
        ([2, 4, 8, 16], [2, 4, 8, 16], 0),
        ([0, 0, 0, 2], [2, 0, 0, 0], 0),
        ([4, 4, 8, 8], [8, 16, 0, 0], 24),
      ]) {
        final (got, g) = _refLine(row);
        expect(got, want, reason: '$row');
        expect(g, gain, reason: '$row');
      }
    });

    test('left slides and merges the first row', () {
      final e = _with([
        [2, 2, 4, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ]);
      expect(e.slide(SwipeDirection.left), isTrue);
      expect(_rows(e)[0], [4, 4, 0, 0]);
      expect(e.score, 4);
      expect(e.moves, 1);
    });

    test('right, up and down mirror it', () {
      final r = _with([
        [0, 4, 2, 2],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ]);
      expect(r.slide(SwipeDirection.right), isTrue);
      expect(_rows(r)[0], [0, 0, 4, 4]);

      final up = _with([
        [0, 0, 0, 0],
        [2, 0, 0, 0],
        [2, 0, 0, 0],
        [4, 0, 0, 0],
      ]);
      expect(up.slide(SwipeDirection.up), isTrue);
      expect([for (var y = 0; y < 4; y++) up.tileAt(0, y)], [4, 4, 0, 0]);

      final down = _with([
        [4, 0, 0, 0],
        [2, 0, 0, 0],
        [2, 0, 0, 0],
        [0, 0, 0, 0],
      ]);
      expect(down.slide(SwipeDirection.down), isTrue);
      expect([for (var y = 0; y < 4; y++) down.tileAt(0, y)], [0, 0, 4, 4]);
    });

    test('a move that changes nothing is refused and costs nothing', () {
      final e = _with([
        [2, 4, 8, 16],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ]);
      final before = _rows(e);
      expect(e.slide(SwipeDirection.left), isFalse);
      expect(_rows(e), before);
      expect([e.score, e.moves, e.canUndo], [0, 0, false]);
    });

    test(
      'a slide spawns exactly one new tile, a 2 or a 4, on an empty cell',
      () {
        for (var seed = 0; seed < 100; seed++) {
          final e = _with([
            [2, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 2],
          ], seed: seed);
          e.slide(SwipeDirection.left);
          final (want, _) = _refSlide([
            [2, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 2],
          ], SwipeDirection.left);
          final got = _rows(e);
          final diffs = <(int, int)>[
            for (var y = 0; y < 4; y++)
              for (var x = 0; x < 4; x++)
                if (got[y][x] != want[y][x]) (x, y),
          ];
          expect(diffs.length, 1, reason: 'seed $seed');
          final (x, y) = diffs.single;
          expect(want[y][x], 0);
          expect(got[y][x] == 2 || got[y][x] == 4, isTrue);
        }
      },
    );

    test('about one new tile in ten is a 4', () {
      var fours = 0;
      const n = 2000;
      for (var seed = 0; seed < n; seed++) {
        final e = _with([
          [2, 0, 0, 0],
          [0, 0, 0, 0],
          [0, 0, 0, 0],
          [0, 0, 0, 0],
        ], seed: seed);
        e.slide(SwipeDirection.down);
        // the 2 fell to the bottom; the spawn is the only other tile
        final others = _rows(e).expand((r) => r).where((v) => v != 0).toList()
          ..remove(2);
        if (others.isNotEmpty && others.single == 4) fours++;
      }
      expect(fours / n, closeTo(0.1, 0.03));
    });
  });

  group('against the reference (random boards)', () {
    test('every direction: board, score and one spawn match', () {
      final rnd = Random(3);
      for (var run = 0; run < 600; run++) {
        final size = 2 + rnd.nextInt(5);
        final rows = [
          for (var y = 0; y < size; y++)
            [
              for (var x = 0; x < size; x++)
                rnd.nextInt(3) == 0 ? 0 : 1 << (1 + rnd.nextInt(5)),
            ],
        ];
        for (final d in SwipeDirection.values) {
          final e = _with(rows, seed: run);
          if (e.status != MergeStatus.playing) continue;
          final (want, gained) = _refSlide(rows, d);
          final moved = '$want' != '$rows';
          expect(e.slide(d), moved, reason: '$rows $d');
          if (!moved) {
            expect(_rows(e), rows);
            continue;
          }
          expect(e.score, gained, reason: '$rows $d');
          expect(e.status, _refStatus(_rows(e), 2048), reason: '$rows $d');
          final got = _rows(e);
          final diffs = [
            for (var y = 0; y < size; y++)
              for (var x = 0; x < size; x++)
                if (got[y][x] != want[y][x]) (x, y),
          ];
          expect(diffs.length, 1, reason: '$rows $d');
          final (x, y) = diffs.single;
          expect(want[y][x], 0);
          expect(got[y][x] == 2 || got[y][x] == 4, isTrue);
        }
      }
    });

    test('merging keeps the total; the total only grows by each new tile', () {
      final rnd = Random(9);
      for (var run = 0; run < 100; run++) {
        final e = _engine(seed: run);
        var total = _sum(e);
        var score = 0;
        for (var i = 0; i < 300 && e.status == MergeStatus.playing; i++) {
          final before = _rows(e);
          final moved = e.slide(SwipeDirection.values[rnd.nextInt(4)]);
          final grew = _sum(e) - total;
          if (moved) {
            expect(grew == 2 || grew == 4, isTrue, reason: 'run $run move $i');
            expect(e.score, greaterThanOrEqualTo(score));
          } else {
            expect(_rows(e), before);
          }
          total = _sum(e);
          score = e.score;
          for (final v in _rows(e).expand((r) => r)) {
            expect(v == 0 || (v & (v - 1)) == 0, isTrue);
          }
        }
      }
    });
  });

  group('winning and losing', () {
    test('reaching the target wins and then moves are refused', () {
      final e = _with([
        [4, 4, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ], target: 8);
      expect(e.status, MergeStatus.playing);
      expect(e.slide(SwipeDirection.left), isTrue);
      expect(e.maxTile, 8);
      expect(e.status, MergeStatus.won);
      final before = _rows(e);
      for (final d in SwipeDirection.values) {
        expect(e.slide(d), isFalse);
      }
      expect(_rows(e), before);
    });

    test('a full board with no equal neighbours is lost', () {
      final e = _with([
        [2, 4, 2, 4],
        [4, 2, 4, 2],
        [2, 4, 2, 4],
        [4, 2, 4, 2],
      ]);
      expect(e.status, MergeStatus.lost);
      for (final d in SwipeDirection.values) {
        expect(e.slide(d), isFalse);
      }
    });

    test('a full board with one equal pair is still playing', () {
      for (final rows in [
        [
          [2, 4, 2, 4],
          [4, 2, 4, 2],
          [2, 4, 2, 4],
          [4, 2, 4, 4],
        ],
        [
          [2, 4, 2, 4],
          [4, 2, 4, 2],
          [2, 4, 2, 4],
          [4, 2, 4, 2],
        ]..[1][3] = 4,
      ]) {
        expect(_with(rows).status, MergeStatus.playing, reason: '$rows');
      }
    });
  });

  group('undo', () {
    test('brings back board, score and moves, step by step', () {
      final e = _engine(seed: 4);
      final states = <(List<List<int>>, int, int)>[
        (_rows(e), e.score, e.moves),
      ];
      var i = 0;
      while (states.length < 8 && i < 200) {
        if (e.slide(SwipeDirection.values[i++ % 4])) {
          states.add((_rows(e), e.score, e.moves));
        }
      }
      for (var k = states.length - 2; k >= 0; k--) {
        expect(e.canUndo, isTrue);
        expect(e.undo(), isTrue);
        expect(_rows(e), states[k].$1, reason: 'board, undo to $k');
        expect([e.score, e.moves], [states[k].$2, states[k].$3]);
      }
      expect(e.canUndo, isFalse);
      expect(e.undo(), isFalse);
    });

    test('is refused on a new game', () {
      expect(_engine().undo(), isFalse);
    });

    test('a restored game starts with no undo history', () {
      final e = _with([
        [4, 4, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
      ], target: 8);
      e.slide(SwipeDirection.left);
      expect(e.status, MergeStatus.won);
      expect(e.canUndo, isTrue, reason: 'one move since the restore');
      expect(e.undo(), isTrue);
      expect(e.status, MergeStatus.playing, reason: 'back before the win');
      expect(e.canUndo, isFalse);
    });

    test('works after the game is over and lets you play on', () {
      final e = _engine(target: 8, seed: 2);
      var guard = 0;
      while (e.status == MergeStatus.playing && guard < 2000) {
        e.slide(SwipeDirection.values[guard++ % 4]);
      }
      expect(e.status, isNot(MergeStatus.playing));
      final moves = e.moves;
      expect(e.canUndo, isTrue);
      expect(e.undo(), isTrue);
      expect(e.moves, moves - 1);
      expect(e.status, MergeStatus.playing);
      var moved = false;
      for (final d in SwipeDirection.values) {
        moved = e.slide(d) || moved;
        if (moved) break;
      }
      expect(moved, isTrue, reason: 'the undone position has a move');
    });

    test('the oldest snapshots are dropped past the history limit', () {
      final e = _engine(seed: 1, size: 8, target: 1 << 20);
      var made = 0;
      var i = 0;
      while (made < 70 && i < 5000 && e.status == MergeStatus.playing) {
        if (e.slide(SwipeDirection.values[i++ % 4])) made++;
      }
      expect(made, 70);
      var undone = 0;
      while (e.undo()) {
        undone++;
      }
      expect(undone, 49, reason: 'capacity 50 keeps the 50 latest snapshots');
    });
  });

  group('save and restore', () {
    test('a round trip resumes the same game, moves included', () {
      final a = _engine(seed: 7);
      for (var i = 0; i < 25; i++) {
        a.slide(SwipeDirection.values[i % 4]);
      }
      final saved = jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
      final b = _engine(seed: 99);
      expect(b.restore(saved).isSuccess, isTrue);
      expect(_rows(b), _rows(a));
      expect([b.score, b.moves], [a.score, a.moves]);
      expect(b.status, a.status);
      expect(b.canUndo, isFalse, reason: 'history is not saved');
    });

    test('the status comes from the board, not from the save', () {
      final e = _engine(target: 8);
      e.restore({
        'size': 4,
        'cells': [8, ...List.filled(15, 0)],
        'score': 0,
        'moves': 0,
        'status': 'playing',
      });
      expect(e.status, MergeStatus.won);
    });

    test('bad saves fail with validation and change nothing', () {
      final e = _engine(seed: 3);
      final before = jsonEncode(e.toJson());
      final good = e.toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final cells = (good['cells'] as List).cast<int>();
      for (final bad in <Map<String, Object?>>[
        {},
        with_('size', 3),
        with_('size', '4'),
        with_('cells', 'x'),
        with_('cells', cells.sublist(1)),
        with_('cells', [...cells, 2]),
        with_('cells', [3, ...cells.skip(1)]),
        with_('cells', [1, ...cells.skip(1)]),
        with_('cells', [-2, ...cells.skip(1)]),
        with_('cells', [-9223372036854775808, ...cells.skip(1)]),
        with_('cells', [6, ...cells.skip(1)]),
        with_('cells', [(1 << 30) * 2, ...cells.skip(1)]),
        with_('cells', ['2', ...cells.skip(1)]),
        with_('cells', [2.0, ...cells.skip(1)]),
        with_('cells', [null, ...cells.skip(1)]),
        with_('score', -1),
        with_('score', 1.5),
        with_('score', 'x'),
        with_('moves', -1),
        with_('moves', null),
      ]) {
        final r = e.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(e.toJson()), before, reason: '$bad');
      }
    });

    test('the biggest allowed tile is accepted', () {
      final e = _engine();
      final r = e.restore({
        'size': 4,
        'cells': [1 << 30, ...List.filled(15, 0)],
        'score': 0,
        'moves': 0,
      });
      expect(r.isSuccess, isTrue);
    });
  });
}
