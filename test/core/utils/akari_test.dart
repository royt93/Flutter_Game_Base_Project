import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/akari.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

/// Rows of '#' (black), digits (numbered black) and '.' (white).
(Grid<bool>, Grid<int>) _board(List<String> rows) {
  final w = rows.first.length, h = rows.length;
  bool black(GridPoint p) => rows[p.y][p.x] != '.';
  int clue(GridPoint p) {
    final c = rows[p.y][p.x];
    return c == '.' || c == '#' ? -1 : int.parse(c);
  }

  return (Grid<bool>.generate(w, h, black), Grid<int>.generate(w, h, clue));
}

Grid<bool> _bulbs(int n, Set<(int, int)> cells) =>
    Grid<bool>.generate(n, n, (p) => cells.contains((p.x, p.y)));

Grid<bool> _mask(int n, List<int> whites, int bits) {
  final on = <int>{
    for (var k = 0; k < whites.length; k++)
      if ((bits >> k) & 1 == 1) whites[k],
  };
  return Grid<bool>.generate(n, n, (p) => on.contains(p.y * n + p.x));
}

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

/// Rule check written separately from the library: for every white cell walk
/// out in all four directions until a wall.
bool _valid(int n, Grid<bool> black, Grid<int> clues, Grid<bool> bulb) {
  bool wall(int x, int y) => black[GridPoint(x, y)];
  bool has(int x, int y) => bulb[GridPoint(x, y)];
  bool sees(int x, int y, bool Function(int, int) hit) {
    for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      var a = x + dx, b = y + dy;
      while (a >= 0 && b >= 0 && a < n && b < n && !wall(a, b)) {
        if (hit(a, b)) return true;
        a += dx;
        b += dy;
      }
    }
    return false;
  }

  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (wall(x, y)) {
        final need = clues[GridPoint(x, y)];
        if (need >= 0) {
          var have = 0;
          for (final (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final a = x + dx, b = y + dy;
            if (a >= 0 && b >= 0 && a < n && b < n && has(a, b)) have++;
          }
          if (have != need) return false;
        }
      } else if (has(x, y)) {
        if (sees(x, y, has)) return false;
      } else if (!sees(x, y, has)) {
        return false;
      }
    }
  }
  return true;
}

Set<int> _bruteForce(int n, Grid<bool> black, Grid<int> clues) {
  final whites = [
    for (var i = 0; i < n * n; i++)
      if (!black[GridPoint(i % n, i ~/ n)]) i,
  ];
  return {
    for (var bits = 0; bits < (1 << whites.length); bits++)
      if (_valid(n, black, clues, _mask(n, whites, bits))) bits,
  };
}

int _bitsOf(int n, Grid<bool> black, Grid<bool> g) {
  var bits = 0, k = 0;
  for (var i = 0; i < n * n; i++) {
    final p = GridPoint(i % n, i ~/ n);
    if (black[p]) continue;
    if (g[p]) bits |= 1 << k;
    k++;
  }
  return bits;
}

void main() {
  group('Akari.solve', () {
    test('rejects bad input without throwing', () {
      final (b, c) = _board(['..#', '.1.', '...']);
      _invalid(Akari.solve(size: 2, black: b, clues: c), 'board size');
      _invalid(Akari.solve(size: 8, black: b, clues: c), 'board size');
      _invalid(Akari.solve(size: 4, black: b, clues: c), '4 x 4');
      final (b4, c4) = _board(['....', '....', '....', '....']);
      _invalid(Akari.solve(size: 3, black: b, clues: c4), 'clue grid');
      _invalid(Akari.solve(size: 3, black: b4, clues: c), '3 x 3');
      final (w, wc) = _board(['...', '...', '...']);
      final bad = Grid<int>.generate(
        3,
        3,
        (p) => p.x == 1 && p.y == 1 ? 2 : -1,
      );
      _invalid(Akari.solve(size: 3, black: w, clues: bad), 'white cells');
      final (_, c5) = _board(['..#', '.5.', '...']);
      _invalid(Akari.solve(size: 3, black: b, clues: c5), '0..4');
      final (_, cNeg) = _board(['..#', '.1.', '...']);
      final neg = Grid<int>.generate(
        3,
        3,
        (p) => p.x == 2 && p.y == 0 ? -2 : cNeg[p],
      );
      _invalid(Akari.solve(size: 3, black: b, clues: neg), '0..4');
      final (allBlack, allClues) = _board(['###', '###', '###']);
      _invalid(
        Akari.solve(size: 3, black: allBlack, clues: allClues),
        'white cell',
      );
      _invalid(Akari.solve(size: 3, black: w, clues: wc, maxSolutions: 0));
      _invalid(Akari.solve(size: 3, black: w, clues: wc, maxSolutions: 101));
      _invalid(Akari.solve(size: 3, black: w, clues: wc, maxNodes: 0));
      _invalid(Akari.solve(size: 3, black: w, clues: wc, maxNodes: 10000001));
    });

    test('matches brute force on random 3x3 to 5x5 boards', () {
      final rng = Random(5);
      for (final n in [3, 3, 3, 4, 4, 4, 4, 5, 5]) {
        for (var round = 0; round < 6; round++) {
          final black = Grid<bool>.generate(n, n, (_) => rng.nextInt(100) < 25);
          if (black.hashCode == 0) continue;
          var whites = 0;
          for (var i = 0; i < n * n; i++) {
            if (!black[GridPoint(i % n, i ~/ n)]) whites++;
          }
          if (whites == 0 || whites > 18) continue;
          final clues = Grid<int>.generate(
            n,
            n,
            (p) => black[p] && rng.nextInt(100) < 60 ? rng.nextInt(3) : -1,
          );
          final want = _bruteForce(n, black, clues);
          final res = Akari.solve(
            size: n,
            black: black,
            clues: clues,
            maxSolutions: 100,
            maxNodes: 10000000,
          );
          final got = (res as SdkSuccess<AkariSolveResult>).value;
          final gotBits = got.solutions
              .map((g) => _bitsOf(n, black, g))
              .toSet();
          expect(got.complete, isTrue);
          expect(gotBits.length, got.solutions.length);
          if (want.length <= 100) {
            expect(gotBits, want);
          } else {
            expect(got.solutions.length, 100);
            expect(want.containsAll(gotBits), isTrue);
          }
        }
      }
    });

    test('a clue its neighbours cannot satisfy gives no solution', () {
      // A numbered wall with no white neighbour can never reach its number.
      final (b, c) = _board(['2#.', '#..', '...']);
      final got =
          (Akari.solve(size: 3, black: b, clues: c)
                  as SdkSuccess<AkariSolveResult>)
              .value;
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('maxSolutions caps the result exactly', () {
      final (b, c) = _board(['....', '....', '....', '....']);
      for (final cap in [1, 2, 3]) {
        final got =
            (Akari.solve(size: 4, black: b, clues: c, maxSolutions: cap)
                    as SdkSuccess<AkariSolveResult>)
                .value;
        expect(got.solutions.length, cap);
      }
    });

    test('a tiny node budget reports an incomplete search', () {
      final (b, c) = _board(['....', '....', '....', '....']);
      final got =
          (Akari.solve(size: 4, black: b, clues: c, maxNodes: 1)
                  as SdkSuccess<AkariSolveResult>)
              .value;
      expect(got.complete, isFalse);
    });
  });

  group('Akari.check', () {
    final (b, c) = _board(['.1.', '...', '...']);

    test('an empty board leaves everything unlit', () {
      final r =
          (Akari.check(size: 3, black: b, clues: c, lights: _bulbs(3, {}))
                  as SdkSuccess<AkariCheck>)
              .value;
      expect(r.unlit.length, 8);
      expect(r.conflicts, isEmpty);
      expect(r.wrongClues, [const GridPoint(1, 0)]);
      expect(r.isSolved, isFalse);
    });

    test('two bulbs in sight of each other are both flagged', () {
      final r =
          (Akari.check(
                    size: 3,
                    black: b,
                    clues: c,
                    lights: _bulbs(3, {(0, 1), (2, 1)}),
                  )
                  as SdkSuccess<AkariCheck>)
              .value;
      expect(r.conflicts, [const GridPoint(0, 1), const GridPoint(2, 1)]);
    });

    test('a wall blocks the light: bulbs either side do not conflict', () {
      final (bb, cc) = _board(['.#.']);
      // 1x3 is not a legal size, use 3x3 with a wall row.
      final (b3, c3) = _board(['.#.', '...', '...']);
      final r =
          (Akari.check(
                    size: 3,
                    black: b3,
                    clues: c3,
                    lights: _bulbs(3, {(0, 0), (2, 0)}),
                  )
                  as SdkSuccess<AkariCheck>)
              .value;
      expect(r.conflicts, isEmpty);
      expect(bb.width, 3);
      expect(cc.width, 3);
    });

    test(
      'a bulb lights its column too, and the clue counts side neighbours',
      () {
        final r =
            (Akari.check(
                      size: 3,
                      black: b,
                      clues: c,
                      lights: _bulbs(3, {(0, 0)}),
                    )
                    as SdkSuccess<AkariCheck>)
                .value;
        expect(r.wrongClues, isEmpty);
        expect(r.unlit, isNot(contains(const GridPoint(0, 2))));
        expect(r.unlit, contains(const GridPoint(2, 2)));
      },
    );

    test('a solved board reports isSolved', () {
      final (bb, cc) = _board(['...', '...', '...']);
      final r =
          (Akari.check(
                    size: 3,
                    black: bb,
                    clues: cc,
                    lights: _bulbs(3, {(0, 0), (1, 1), (2, 2)}),
                  )
                  as SdkSuccess<AkariCheck>)
              .value;
      expect(r.conflicts, isEmpty);
      expect(r.unlit, isEmpty);
      expect(r.isSolved, isTrue);
    });

    test('rejects a bulb on a black cell and a size mismatch', () {
      _invalid(
        Akari.check(size: 3, black: b, clues: c, lights: _bulbs(3, {(1, 0)})),
        'black',
      );
      _invalid(
        Akari.check(
          size: 3,
          black: b,
          clues: c,
          lights: Grid<bool>.filled(4, 4, false),
        ),
        '3 x 3',
      );
    });
  });

  group('AkariGenerator', () {
    test('rejects bad input', () {
      _invalid(AkariGenerator.generate(size: 2, seed: 1), 'board size');
      _invalid(AkariGenerator.generate(size: 8, seed: 1), 'board size');
      _invalid(AkariGenerator.generate(size: 4, seed: 1, maxAttempts: 0));
      _invalid(AkariGenerator.generate(size: 4, seed: 1, maxAttempts: 1001));
      _invalid(AkariGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 0));
      _invalid(
        AkariGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 10000001),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = AkariGenerator.generate(
        size: 6,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<AkariPuzzle>>());
      final f = r as SdkFailure<AkariPuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      AkariPuzzle make(int seed) =>
          (AkariGenerator.generate(size: 5, seed: seed)
                  as SdkSuccess<AkariPuzzle>)
              .value;
      String key(AkariPuzzle p) => [
        for (var i = 0; i < 25; i++)
          '${p.black[GridPoint(i % 5, i ~/ 5)] ? 1 : 0}'
              '${p.clues[GridPoint(i % 5, i ~/ 5)]}'
              '${p.solution[GridPoint(i % 5, i ~/ 5)] ? 1 : 0}',
      ].join(',');
      expect(key(make(11)), key(make(11)));
      expect({for (var s = 0; s < 8; s++) key(make(s))}.length, greaterThan(1));
    });

    test('size 7 is the largest supported side', () {
      expect(
        AkariGenerator.generate(size: 7, seed: 1),
        isA<SdkSuccess<AkariPuzzle>>(),
      );
    });

    test('every size 3..7 gives a valid, unique puzzle', () {
      for (var n = Akari.minSize; n <= Akari.maxSize; n++) {
        for (var seed = 0; seed < 12; seed++) {
          final p =
              (AkariGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<AkariPuzzle>)
                  .value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          for (var i = 0; i < n * n; i++) {
            final pt = GridPoint(i % n, i ~/ n);
            final clue = p.clues[pt];
            if (!p.black[pt]) {
              expect(clue, -1, reason: 'white cells carry no clue');
              continue;
            }
            expect(clue, inInclusiveRange(-1, 4));
            expect(p.solution[pt], isFalse, reason: 'no bulb on a wall');
          }
          expect(
            _valid(n, p.black, p.clues, p.solution),
            isTrue,
            reason: 'n=$n s=$seed',
          );
          final chk =
              (Akari.check(
                        size: n,
                        black: p.black,
                        clues: p.clues,
                        lights: p.solution,
                      )
                      as SdkSuccess<AkariCheck>)
                  .value;
          expect(chk.isSolved, isTrue);
          final solved =
              (Akari.solve(
                        size: n,
                        black: p.black,
                        clues: p.clues,
                        maxSolutions: 2,
                        maxNodes: 10000000,
                      )
                      as SdkSuccess<AkariSolveResult>)
                  .value;
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(
            _bitsOf(n, p.black, solved.solutions.single),
            _bitsOf(n, p.black, p.solution),
          );
        }
      }
    });

    test('every kept clue is needed (dropping any one breaks uniqueness)', () {
      for (var seed = 0; seed < 8; seed++) {
        final p =
            (AkariGenerator.generate(size: 5, seed: seed)
                    as SdkSuccess<AkariPuzzle>)
                .value;
        for (var i = 0; i < 25; i++) {
          final pt = GridPoint(i % 5, i ~/ 5);
          if (p.clues[pt] < 0) continue;
          final fewer = Grid<int>.generate(
            5,
            5,
            (q) => q == pt ? -1 : p.clues[q],
          );
          final r =
              (Akari.solve(
                        size: 5,
                        black: p.black,
                        clues: fewer,
                        maxSolutions: 2,
                        maxNodes: 10000000,
                      )
                      as SdkSuccess<AkariSolveResult>)
                  .value;
          expect(
            r.solutions.length,
            2,
            reason: 'seed $seed clue $i is redundant',
          );
        }
      }
    });

    test('brute force agrees the 3x3 and 4x4 puzzles are unique', () {
      for (final n in [3, 4]) {
        for (var seed = 0; seed < 10; seed++) {
          final p =
              (AkariGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<AkariPuzzle>)
                  .value;
          expect(_bruteForce(n, p.black, p.clues), {
            _bitsOf(n, p.black, p.solution),
          });
        }
      }
    });
  });
}
