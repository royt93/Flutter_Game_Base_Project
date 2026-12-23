import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/nonogram.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<bool> _bools(List<String> rows) => Grid<bool>.generate(
  rows.first.length,
  rows.length,
  (p) => rows[p.y][p.x] == '#',
);

NonogramClues _clues(List<List<int>> rows, List<List<int>> cols) =>
    (NonogramClues.create(rows: rows, columns: cols)
            as SdkSuccess<NonogramClues>)
        .value;

NonogramClues _from(Grid<bool> g) =>
    (NonogramClues.fromGrid(g) as SdkSuccess<NonogramClues>).value;

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

List<int> _runsOf(List<bool> line) {
  final runs = <int>[];
  var n = 0;
  for (final v in line) {
    if (v) {
      n++;
    } else if (n > 0) {
      runs.add(n);
      n = 0;
    }
  }
  if (n > 0) runs.add(n);
  return runs;
}

// Every way to lay the runs out in a line of the given length, by plain
// recursion (nothing shared with the solver).
List<List<bool>> _arrangements(List<int> runs, int n) {
  final out = <List<bool>>[];
  void go(int run, int pos, List<bool> line) {
    if (run == runs.length) {
      out.add([...line, ...List.filled(n - line.length, false)]);
      return;
    }
    for (var start = pos; start + runs[run] <= n; start++) {
      final next = [
        ...line,
        ...List.filled(start - line.length, false),
        ...List.filled(runs[run], true),
      ];
      if (run < runs.length - 1) {
        if (next.length >= n) continue;
        go(run + 1, next.length + 1, [...next, false]);
      } else {
        go(run + 1, next.length, next);
      }
    }
  }

  go(0, 0, <bool>[]);
  return out;
}

// All grids whose rows and columns match the clues, by trying every row
// arrangement.
List<List<List<bool>>> _bruteForce(NonogramClues c) {
  final options = [for (final r in c.rows) _arrangements(r, c.width)];
  final found = <List<List<bool>>>[];
  void go(int y, List<List<bool>> chosen) {
    if (found.length > 4) return;
    if (y == c.height) {
      for (var x = 0; x < c.width; x++) {
        final col = [for (final row in chosen) row[x]];
        final got = _runsOf(col);
        if (got.length != c.columns[x].length) return;
        for (var i = 0; i < got.length; i++) {
          if (got[i] != c.columns[x][i]) return;
        }
      }
      found.add([for (final r in chosen) List.of(r)]);
      return;
    }
    for (final o in options[y]) {
      chosen.add(o);
      go(y + 1, chosen);
      chosen.removeLast();
    }
  }

  go(0, []);
  return found;
}

String _picture(NonogramSolveResult r) => [
  for (var y = 0; y < r.cells.height; y++)
    [
      for (var x = 0; x < r.cells.width; x++)
        switch (r.cells[GridPoint(x, y)]) {
          NonogramCell.unknown => '?',
          NonogramCell.filled => '#',
          NonogramCell.empty => '.',
        },
    ].join(),
].join('/');

Grid<bool> _randomBoard(Random random, int w, int h, double density) =>
    Grid<bool>.generate(w, h, (_) => random.nextDouble() < density);

// The same line-by-line reasoning written the slow, obvious way: list every
// arrangement of a line that fits what is known, and keep the cells all of them
// agree on. Returns the picture ('?' '#' '.') or null on a contradiction.
String? _referenceSolve(NonogramClues c) {
  final w = c.width, h = c.height;
  final state = List<int>.filled(w * h, 0); // 0 unknown, 1 filled, 2 empty
  bool again = true;
  bool line(List<int> runs, List<int> idx) {
    final ok = [
      for (final a in _arrangements(runs, idx.length))
        if ([
          for (var i = 0; i < idx.length; i++)
            state[idx[i]] == 0 || (state[idx[i]] == 1) == a[i],
        ].every((v) => v))
          a,
    ];
    if (ok.isEmpty) return false;
    for (var i = 0; i < idx.length; i++) {
      final all = ok.every((a) => a[i]);
      final none = ok.every((a) => !a[i]);
      final next = all ? 1 : (none ? 2 : 0);
      if (next != 0 && state[idx[i]] != next) {
        state[idx[i]] = next;
        again = true;
      }
    }
    return true;
  }

  while (again) {
    again = false;
    for (var y = 0; y < h; y++) {
      if (!line(c.rows[y], [for (var x = 0; x < w; x++) y * w + x])) {
        return null;
      }
    }
    for (var x = 0; x < w; x++) {
      if (!line(c.columns[x], [for (var y = 0; y < h; y++) y * w + x])) {
        return null;
      }
    }
  }
  return [
    for (var y = 0; y < h; y++)
      [
        for (var x = 0; x < w; x++) const ['?', '#', '.'][0 + state[y * w + x]],
      ].join(),
  ].join('/');
}

void main() {
  group('clues', () {
    test('fromGrid reads runs of each row and column', () {
      final c = _from(_bools(['##.#.', '.....', '#####', '..#..', '#.#.#']));
      expect(c.width, 5);
      expect(c.height, 5);
      expect(c.rows, [
        [2, 1],
        <int>[],
        [5],
        [1],
        [1, 1, 1],
      ]);
      expect(c.columns, [
        [1, 1, 1],
        [1, 1],
        [3],
        [1, 1],
        [1, 1],
      ]);
    });

    test('lists are read-only copies', () {
      final source = [
        [1],
        <int>[],
        [1],
        <int>[],
        [1],
      ];
      final cols = [
        [1],
        [1],
        [1],
        <int>[],
        <int>[],
      ];
      final c = _clues(source, cols);
      source[0].add(3);
      expect(c.rows[0], [1]);
      expect(() => c.rows[0].add(1), throwsUnsupportedError);
      expect(() => c.rows.add([1]), throwsUnsupportedError);
      expect(() => c.columns[0].add(1), throwsUnsupportedError);
    });

    test('sizes 5..30 on each side are accepted, others are not', () {
      for (final bad in [4, 31, 1]) {
        _invalid(NonogramClues.fromGrid(Grid<bool>.filled(bad, 5, false)));
        _invalid(NonogramClues.fromGrid(Grid<bool>.filled(5, bad, false)));
      }
      expect(
        NonogramClues.fromGrid(Grid<bool>.filled(5, 5, true)).isSuccess,
        isTrue,
      );
      expect(
        NonogramClues.fromGrid(Grid<bool>.filled(30, 30, true)).isSuccess,
        isTrue,
      );
      expect(
        NonogramClues.fromGrid(Grid<bool>.filled(30, 5, false)).isSuccess,
        isTrue,
      );
    });

    test('create validates counts, run lengths and fit', () {
      final five = List.generate(5, (_) => <int>[]);
      expect(NonogramClues.create(rows: five, columns: five).isSuccess, isTrue);
      _invalid(
        NonogramClues.create(rows: five.take(4).toList(), columns: five),
        'rows',
      );
      _invalid(
        NonogramClues.create(rows: five, columns: five.take(4).toList()),
        'columns',
      );
      List<List<int>> withRun(List<int> runs) => [runs, ...five.skip(1)];
      _invalid(NonogramClues.create(rows: withRun([0]), columns: five), 'run');
      _invalid(NonogramClues.create(rows: withRun([-1]), columns: five), 'run');
      // [2, 2] needs 2+1+2 = 5 cells: fits exactly; [2, 3] needs 6.
      expect(
        NonogramClues.create(rows: withRun([2, 2]), columns: five).isSuccess,
        isTrue,
      );
      _invalid(
        NonogramClues.create(rows: withRun([2, 3]), columns: five),
        'fit',
      );
      _invalid(NonogramClues.create(rows: withRun([6]), columns: five), 'fit');
      expect(
        NonogramClues.create(rows: withRun([5]), columns: five).isSuccess,
        isTrue,
      );
      // The number of lines is the board side: 5..30.
      List<List<int>> lines(int n) => List.generate(n, (_) => <int>[]);
      for (final bad in [4, 31]) {
        _invalid(
          NonogramClues.create(rows: lines(bad), columns: lines(5)),
          'rows',
        );
        _invalid(
          NonogramClues.create(rows: lines(5), columns: lines(bad)),
          'columns',
        );
      }
      expect(
        NonogramClues.create(rows: lines(30), columns: lines(30)).isSuccess,
        isTrue,
      );
      // The column side uses the height.
      final tall = List.generate(6, (_) => <int>[]);
      _invalid(
        NonogramClues.create(
          rows: tall,
          columns: [
            [7],
            ...five.skip(1),
          ],
        ),
        'fit',
      );
      expect(
        NonogramClues.create(
          rows: tall,
          columns: [
            [6],
            ...five.skip(1),
          ],
        ).isSuccess,
        isTrue,
      );
    });
  });

  group('solver on known puzzles', () {
    test('an empty board and a full board are solved at once', () {
      final empty = NonogramSolver.solve(_from(Grid<bool>.filled(5, 5, false)));
      expect(empty.status, NonogramStatus.solved);
      expect(_picture(empty), '...../...../...../...../.....');
      final full = NonogramSolver.solve(_from(Grid<bool>.filled(5, 5, true)));
      expect(full.status, NonogramStatus.solved);
      expect(_picture(full), '#####/#####/#####/#####/#####');
    });

    test('a plus sign is solved by line logic alone', () {
      final board = _bools(['..#..', '..#..', '#####', '..#..', '..#..']);
      final r = NonogramSolver.solve(_from(board));
      expect(r.status, NonogramStatus.solved);
      expect(_picture(r), '..#../..#../#####/..#../..#..');
    });

    test('a puzzle with many solutions is stuck and shows nothing false', () {
      final ones = List.generate(5, (_) => [1]);
      final r = NonogramSolver.solve(_clues(ones, ones));
      expect(r.status, NonogramStatus.stuck);
      expect(_picture(r), '?????/?????/?????/?????/?????');
    });

    test('clues that disagree are a contradiction, with an unknown grid', () {
      final rows = List.generate(5, (_) => [5]);
      final cols = List.generate(5, (_) => [1]);
      final r = NonogramSolver.solve(_clues(rows, cols));
      expect(r.status, NonogramStatus.contradiction);
      expect(_picture(r), '?????/?????/?????/?????/?????');
      // Equal sums but impossible: row 0 needs the full width, column 0 is empty.
      final rows2 = [
        [5],
        ...List.generate(4, (_) => <int>[]),
      ];
      final cols2 = [
        <int>[],
        ...List.generate(4, (_) => [1]),
      ];
      expect(
        NonogramSolver.solve(_clues(rows2, cols2)).status,
        NonogramStatus.contradiction,
      );
    });

    test('a partial deduction leaves the rest unknown', () {
      // Two overlapping cells are forced in each row: [4] in 5 cells.
      final rows = List.generate(5, (_) => [4]);
      final cols = [
        [5],
        [5],
        [5],
        [5],
        <int>[],
      ];
      final r = NonogramSolver.solve(_clues(rows, cols));
      expect(r.status, NonogramStatus.solved);
      expect(_picture(r), '####./####./####./####./####.');
      // Only half the information: rows [4] alone force columns 1..3.
      final loose = NonogramSolver.solve(
        _clues(rows, [
          [5],
          [5],
          [5],
          [5],
          [5],
        ]),
      );
      expect(loose.status, NonogramStatus.contradiction);
    });

    test('a 30 by 30 board is solved or reported without hanging', () {
      final random = Random(7);
      for (var i = 0; i < 4; i++) {
        final board = _randomBoard(random, 30, 30, 0.55);
        final r = NonogramSolver.solve(_from(board));
        expect(r.status, isNot(NonogramStatus.contradiction));
        if (r.status == NonogramStatus.solved) {
          for (var y = 0; y < 30; y++) {
            for (var x = 0; x < 30; x++) {
              expect(
                r.cells[GridPoint(x, y)],
                board[GridPoint(x, y)]
                    ? NonogramCell.filled
                    : NonogramCell.empty,
              );
            }
          }
        }
      }
      final full = NonogramSolver.solve(_from(Grid<bool>.filled(30, 30, true)));
      expect(full.status, NonogramStatus.solved);
    });
  });

  group('solver against brute force', () {
    void check(NonogramClues clues, String tag) {
      final r = NonogramSolver.solve(clues);
      final all = _bruteForce(clues);
      switch (r.status) {
        case NonogramStatus.contradiction:
          expect(all, isEmpty, reason: '$tag contradiction');
        case NonogramStatus.solved:
          expect(all.length, 1, reason: '$tag solved needs one solution');
          for (var y = 0; y < clues.height; y++) {
            for (var x = 0; x < clues.width; x++) {
              expect(
                r.cells[GridPoint(x, y)],
                all.single[y][x] ? NonogramCell.filled : NonogramCell.empty,
                reason: '$tag solved cell $x,$y',
              );
            }
          }
        case NonogramStatus.stuck:
          // Every cell it did decide must hold in every real solution.
          for (final solution in all) {
            for (var y = 0; y < clues.height; y++) {
              for (var x = 0; x < clues.width; x++) {
                final c = r.cells[GridPoint(x, y)];
                if (c == NonogramCell.filled) {
                  expect(solution[y][x], isTrue, reason: '$tag cell $x,$y');
                } else if (c == NonogramCell.empty) {
                  expect(solution[y][x], isFalse, reason: '$tag cell $x,$y');
                }
              }
            }
          }
          if (all.length >= 2 || all.isEmpty) return;
      }
      if (all.length >= 2) {
        expect(r.status, NonogramStatus.stuck, reason: '$tag many solutions');
      }
    }

    test('boards made from a picture (a solution always exists)', () {
      final random = Random(11);
      var solved = 0, stuck = 0;
      for (var i = 0; i < 160; i++) {
        final w = 5 + random.nextInt(2), h = 5 + random.nextInt(2);
        final board = _randomBoard(
          random,
          w,
          h,
          0.35 + 0.4 * random.nextDouble(),
        );
        final clues = _from(board);
        check(clues, 'board $i');
        final status = NonogramSolver.solve(clues).status;
        expect(status, isNot(NonogramStatus.contradiction), reason: 'board $i');
        if (status == NonogramStatus.solved) solved++;
        if (status == NonogramStatus.stuck) stuck++;
      }
      expect(solved, greaterThan(10));
      expect(stuck, greaterThan(10));
    });

    test('damaged clues are reported without ever lying', () {
      final random = Random(23);
      var contradictions = 0;
      for (var i = 0; i < 160; i++) {
        final board = _randomBoard(random, 5, 5, 0.5);
        final c = _from(board);
        final rows = [for (final r in c.rows) List.of(r)];
        final cols = [for (final r in c.columns) List.of(r)];
        final target = random.nextBool() ? rows : cols;
        final line = target[random.nextInt(5)];
        if (line.isEmpty) {
          line.add(1);
        } else if (random.nextBool() && line.first > 1) {
          line[0]--;
        } else if (line.fold<int>(0, (a, b) => a + b) + line.length < 5) {
          line[line.length - 1]++;
        } else {
          line.removeLast();
        }
        final damaged = NonogramClues.create(rows: rows, columns: cols);
        if (damaged is! SdkSuccess<NonogramClues>) continue;
        check(damaged.value, 'damaged $i');
        if (NonogramSolver.solve(damaged.value).status ==
            NonogramStatus.contradiction) {
          contradictions++;
        }
      }
      expect(contradictions, greaterThan(20));
    });
  });

  group('solver against a slow reference of the same reasoning', () {
    void same(NonogramClues clues, String tag) {
      final want = _referenceSolve(clues);
      final got = NonogramSolver.solve(clues);
      if (want == null) {
        expect(got.status, NonogramStatus.contradiction, reason: tag);
        return;
      }
      expect(_picture(got), want, reason: tag);
      expect(
        got.status,
        want.contains('?') ? NonogramStatus.stuck : NonogramStatus.solved,
        reason: tag,
      );
    }

    test('pictures of many shapes, including wide and tall boards', () {
      final random = Random(31);
      for (var i = 0; i < 300; i++) {
        final w = 5 + random.nextInt(5), h = 5 + random.nextInt(5);
        same(
          _from(_randomBoard(random, w, h, 0.25 + 0.6 * random.nextDouble())),
          'picture $i',
        );
      }
    });

    test('damaged clues, including contradictions', () {
      final random = Random(47);
      var contradictions = 0;
      for (var i = 0; i < 300; i++) {
        final w = 5 + random.nextInt(4), h = 5 + random.nextInt(4);
        final c = _from(_randomBoard(random, w, h, 0.5));
        final rows = [for (final r in c.rows) List.of(r)];
        final cols = [for (final r in c.columns) List.of(r)];
        final target = random.nextBool() ? rows : cols;
        final line = target[random.nextInt(target.length)];
        final room = (target == rows ? w : h);
        if (line.isEmpty) {
          line.add(1 + random.nextInt(room));
        } else if (random.nextBool() && line.first > 1) {
          line[0]--;
        } else if (line.fold<int>(0, (a, b) => a + b) + line.length < room) {
          line[line.length - 1]++;
        } else {
          line.removeLast();
        }
        final damaged = NonogramClues.create(rows: rows, columns: cols);
        if (damaged is! SdkSuccess<NonogramClues>) continue;
        same(damaged.value, 'damaged $i');
        if (_referenceSolve(damaged.value) == null) contradictions++;
      }
      expect(contradictions, greaterThan(30));
    });
  });

  group('checker', () {
    final board = _bools(['##.#.', '.....', '#####', '..#..', '#.#.#']);

    test('the same picture is solved', () {
      final r =
          (NonogramChecker.check(_from(board), board)
                  as SdkSuccess<NonogramCheck>)
              .value;
      expect(r.wrongRows, isEmpty);
      expect(r.wrongColumns, isEmpty);
      expect(r.isSolved, isTrue);
    });

    test('a different picture with the same clues is also accepted', () {
      // Two cells swapped on a 5x5 with ambiguous clues.
      final ones = List.generate(5, (_) => [1]);
      final c = _clues(ones, ones);
      final diagonal = Grid<bool>.generate(5, 5, (p) => p.x == p.y);
      final other = Grid<bool>.generate(5, 5, (p) => p.x == 4 - p.y);
      for (final g in [diagonal, other]) {
        expect(
          (NonogramChecker.check(c, g) as SdkSuccess<NonogramCheck>)
              .value
              .isSolved,
          isTrue,
        );
      }
    });

    test('wrong rows and columns are listed in ascending order', () {
      final guess = _bools(['##.#.', '#....', '#####', '..#..', '#.#.#']);
      // Row 1 now has a cell; its column 0 gets [1,1,1,1]... ([4] from rows 1..4)
      final r =
          (NonogramChecker.check(_from(board), guess)
                  as SdkSuccess<NonogramCheck>)
              .value;
      expect(r.wrongRows, [1]);
      expect(r.wrongColumns, [0]);
      expect(r.isSolved, isFalse);
      final empty = Grid<bool>.filled(5, 5, false);
      final all =
          (NonogramChecker.check(_from(board), empty)
                  as SdkSuccess<NonogramCheck>)
              .value;
      expect(all.wrongRows, [0, 2, 3, 4]);
      expect(all.wrongColumns, [0, 1, 2, 3, 4]);
    });

    test('a run in the right place but a wrong length is wrong', () {
      final guess = _bools(['###.#', '.....', '#####', '..#..', '#.#.#']);
      final r =
          (NonogramChecker.check(_from(board), guess)
                  as SdkSuccess<NonogramCheck>)
              .value;
      expect(r.wrongRows, [0]);
      expect(r.wrongColumns, [2, 3, 4]);
    });

    test('a run that is too short is wrong, not just one that is too long', () {
      final guess = _bools(['#..#.', '.....', '#####', '..#..', '#.#.#']);
      final r =
          (NonogramChecker.check(_from(board), guess)
                  as SdkSuccess<NonogramCheck>)
              .value;
      expect(r.wrongRows, [0]);
      expect(r.wrongColumns, [1]);
    });

    test('a grid of another size is a validation failure', () {
      _invalid(
        NonogramChecker.check(_from(board), Grid<bool>.filled(5, 6, false)),
        'size',
      );
      _invalid(
        NonogramChecker.check(_from(board), Grid<bool>.filled(6, 5, false)),
        'size',
      );
    });
  });
}
