import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/hitori.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<int> _nums(List<String> rows) => Grid<int>.generate(
  rows.first.length,
  rows.length,
  (p) => int.parse(rows[p.y][p.x]),
);

Grid<bool> _mask(int n, int bits) =>
    Grid<bool>.generate(n, n, (p) => (bits >> (p.y * n + p.x)) & 1 == 1);

Grid<bool> _shade(int n, Set<(int, int)> cells) =>
    Grid<bool>.generate(n, n, (p) => cells.contains((p.x, p.y)));

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

/// Rule check written separately from the library: union-find for the
/// connected region, plain pairwise loops for the rest.
bool _valid(int n, Grid<int> nums, Grid<bool> dark) {
  bool d(int x, int y) => dark[GridPoint(x, y)];
  int v(int x, int y) => nums[GridPoint(x, y)];
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (d(x, y)) {
        if (x + 1 < n && d(x + 1, y)) return false;
        if (y + 1 < n && d(x, y + 1)) return false;
      } else {
        for (var k = x + 1; k < n; k++) {
          if (!d(k, y) && v(k, y) == v(x, y)) return false;
        }
        for (var k = y + 1; k < n; k++) {
          if (!d(x, k) && v(x, k) == v(x, y)) return false;
        }
      }
    }
  }
  final parent = List<int>.generate(n * n, (i) => i);
  int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
  var open = 0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (d(x, y)) continue;
      open++;
      if (x + 1 < n && !d(x + 1, y)) {
        parent[find(y * n + x)] = find(y * n + x + 1);
      }
      if (y + 1 < n && !d(x, y + 1)) {
        parent[find(y * n + x)] = find((y + 1) * n + x);
      }
    }
  }
  if (open == 0) return false;
  final roots = <int>{
    for (var y = 0; y < n; y++)
      for (var x = 0; x < n; x++)
        if (!d(x, y)) find(y * n + x),
  };
  return roots.length == 1;
}

Set<int> _bruteForce(int n, Grid<int> nums) => {
  for (var bits = 0; bits < (1 << (n * n)); bits++)
    if (_valid(n, nums, _mask(n, bits))) bits,
};

int _bitsOf(int n, Grid<bool> g) {
  var bits = 0;
  for (var i = 0; i < n * n; i++) {
    if (g[GridPoint(i % n, i ~/ n)]) bits |= 1 << i;
  }
  return bits;
}

void main() {
  group('Hitori.solve', () {
    test('rejects bad input without throwing', () {
      final ok = _nums(['112', '231', '323']);
      _invalid(Hitori.solve(size: 2, numbers: ok), 'board size');
      _invalid(Hitori.solve(size: 8, numbers: ok), 'board size');
      _invalid(Hitori.solve(size: 4, numbers: ok), '4 x 4');
      _invalid(Hitori.solve(size: 3, numbers: _nums(['102', '231', '323'])));
      _invalid(Hitori.solve(size: 3, numbers: _nums(['142', '231', '323'])));
      _invalid(Hitori.solve(size: 3, numbers: ok, maxSolutions: 0));
      _invalid(Hitori.solve(size: 3, numbers: ok, maxSolutions: 101));
      _invalid(Hitori.solve(size: 3, numbers: ok, maxNodes: 0));
      _invalid(Hitori.solve(size: 3, numbers: ok, maxNodes: 10000001));
    });

    test('matches brute force on random 3x3 and 4x4 boards', () {
      final rng = Random(7);
      for (final n in [3, 3, 3, 4, 4, 4, 4, 4]) {
        for (var round = 0; round < 6; round++) {
          final nums = Grid<int>.generate(n, n, (_) => 1 + rng.nextInt(n));
          final want = _bruteForce(n, nums);
          final res = Hitori.solve(
            size: n,
            numbers: nums,
            maxSolutions: 100,
            maxNodes: 10000000,
          );
          final got = (res as SdkSuccess<HitoriSolveResult>).value;
          final gotBits = got.solutions.map((g) => _bitsOf(n, g)).toSet();
          expect(got.complete, isTrue);
          expect(gotBits.length, got.solutions.length);
          if (want.length <= 100) {
            expect(gotBits, want, reason: 'n=$n nums=${nums.hashCode}');
          } else {
            expect(got.solutions.length, 100);
            expect(want.containsAll(gotBits), isTrue);
          }
        }
      }
    });

    test('a board with no repeats has only the all-open style solutions', () {
      // 3x3 Latin square: shading nothing is valid, so there is >= 1 solution.
      final res = Hitori.solve(
        size: 3,
        numbers: _nums(['123', '231', '312']),
        maxSolutions: 100,
      );
      final got = (res as SdkSuccess<HitoriSolveResult>).value;
      expect(got.solutions, isNotEmpty);
      expect(
        got.solutions.any((g) => _bitsOf(3, g) == 0),
        isTrue,
        reason: 'no shading is valid when nothing repeats',
      );
    });

    test('maxSolutions caps the result exactly', () {
      final latin = _nums(['1234', '2341', '3412', '4123']);
      for (final cap in [1, 2, 3]) {
        final res = Hitori.solve(size: 4, numbers: latin, maxSolutions: cap);
        expect(
          (res as SdkSuccess<HitoriSolveResult>).value.solutions.length,
          cap,
        );
      }
    });

    test('reports an unsolvable board as complete with no solution', () {
      // Whole board one number: every row/column repeats, needs shading that
      // either touches or disconnects.
      final res = Hitori.solve(size: 3, numbers: _nums(['111', '111', '111']));
      final got = (res as SdkSuccess<HitoriSolveResult>).value;
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('a tiny node budget reports an incomplete search', () {
      final res = Hitori.solve(
        size: 4,
        numbers: _nums(['1123', '2314', '3441', '4232']),
        maxNodes: 1,
      );
      final got = (res as SdkSuccess<HitoriSolveResult>).value;
      expect(got.complete, isFalse);
    });
  });

  group('Hitori.check', () {
    final nums = _nums(['112', '231', '323']);

    test('flags repeats among unshaded cells only', () {
      final r =
          (Hitori.check(size: 3, numbers: nums, shaded: _shade(3, {}))
                  as SdkSuccess<HitoriCheck>)
              .value;
      expect(r.duplicates, [
        const GridPoint(0, 0),
        const GridPoint(1, 0),
        const GridPoint(0, 2),
        const GridPoint(2, 2),
      ]);
      expect(r.adjacentShaded, isEmpty);
      expect(r.disconnected, isEmpty);
      expect(r.isSolved, isFalse);
    });

    test('flags column repeats too', () {
      final r =
          (Hitori.check(
                    size: 3,
                    numbers: _nums(['123', '312', '132']),
                    shaded: _shade(3, {}),
                  )
                  as SdkSuccess<HitoriCheck>)
              .value;
      expect(r.duplicates, [
        const GridPoint(0, 0),
        const GridPoint(2, 1),
        const GridPoint(0, 2),
        const GridPoint(2, 2),
      ]);
    });

    test('flags touching shaded cells', () {
      final r =
          (Hitori.check(
                    size: 3,
                    numbers: nums,
                    shaded: _shade(3, {(0, 0), (1, 0)}),
                  )
                  as SdkSuccess<HitoriCheck>)
              .value;
      expect(r.adjacentShaded, [const GridPoint(0, 0), const GridPoint(1, 0)]);
      expect(r.duplicates, [const GridPoint(0, 2), const GridPoint(2, 2)]);
      expect(r.disconnected, isEmpty);
    });

    test('flags unshaded cells cut off from the first unshaded cell', () {
      final r =
          (Hitori.check(
                    size: 3,
                    numbers: nums,
                    shaded: _shade(3, {(1, 0), (0, 1)}),
                  )
                  as SdkSuccess<HitoriCheck>)
              .value;
      expect(r.adjacentShaded, isEmpty);
      expect(r.disconnected, [
        const GridPoint(2, 0),
        const GridPoint(1, 1),
        const GridPoint(2, 1),
        const GridPoint(0, 2),
        const GridPoint(1, 2),
        const GridPoint(2, 2),
      ]);
    });

    test('an all-shaded board is never solved', () {
      final all = Grid<bool>.filled(3, 3, true);
      final r =
          (Hitori.check(size: 3, numbers: nums, shaded: all)
                  as SdkSuccess<HitoriCheck>)
              .value;
      expect(r.adjacentShaded.length, 9);
      expect(r.disconnected, isEmpty);
      expect(r.isSolved, isFalse);
    });

    test('rejects a mismatched shading size and bad numbers', () {
      _invalid(
        Hitori.check(
          size: 3,
          numbers: nums,
          shaded: Grid<bool>.filled(4, 4, false),
        ),
        '3 x 3',
      );
      _invalid(
        Hitori.check(
          size: 3,
          numbers: _nums(['100', '231', '323']),
          shaded: _shade(3, {}),
        ),
      );
    });
  });

  group('HitoriGenerator', () {
    test('rejects bad input', () {
      _invalid(HitoriGenerator.generate(size: 2, seed: 1), 'board size');
      _invalid(HitoriGenerator.generate(size: 8, seed: 1), 'board size');
      _invalid(HitoriGenerator.generate(size: 4, seed: 1, maxAttempts: 0));
      _invalid(HitoriGenerator.generate(size: 4, seed: 1, maxAttempts: 1001));
      _invalid(HitoriGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 0));
      _invalid(
        HitoriGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 10000001),
      );
    });

    test('size 7 is the largest supported side', () {
      expect(
        HitoriGenerator.generate(size: 7, seed: 1),
        isA<SdkSuccess<HitoriPuzzle>>(),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = HitoriGenerator.generate(
        size: 5,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<HitoriPuzzle>>());
      final f = r as SdkFailure<HitoriPuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      HitoriPuzzle make(int seed) =>
          (HitoriGenerator.generate(size: 5, seed: seed)
                  as SdkSuccess<HitoriPuzzle>)
              .value;
      final a = make(11), b = make(11);
      expect(_bitsOf(5, a.solution), _bitsOf(5, b.solution));
      expect(
        [for (var i = 0; i < 25; i++) a.numbers[GridPoint(i % 5, i ~/ 5)]],
        [for (var i = 0; i < 25; i++) b.numbers[GridPoint(i % 5, i ~/ 5)]],
      );
      final layouts = {
        for (var s = 0; s < 8; s++) _bitsOf(5, make(s).solution),
      };
      expect(layouts.length, greaterThan(1));
    });

    test('every size 3..7 gives a valid, justified, unique puzzle', () {
      for (var n = Hitori.minSize; n <= Hitori.maxSize; n++) {
        for (var seed = 0; seed < 12; seed++) {
          final r = HitoriGenerator.generate(size: n, seed: seed);
          final p = (r as SdkSuccess<HitoriPuzzle>).value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          for (var i = 0; i < n * n; i++) {
            final v = p.numbers[GridPoint(i % n, i ~/ n)];
            expect(v, inInclusiveRange(1, n));
          }
          expect(
            _valid(n, p.numbers, p.solution),
            isTrue,
            reason: 'n=$n s=$seed',
          );
          final chk =
              (Hitori.check(size: n, numbers: p.numbers, shaded: p.solution)
                      as SdkSuccess<HitoriCheck>)
                  .value;
          expect(chk.isSolved, isTrue);
          for (var y = 0; y < n; y++) {
            for (var x = 0; x < n; x++) {
              if (!p.solution[GridPoint(x, y)]) continue;
              final v = p.numbers[GridPoint(x, y)];
              final twin = [
                for (var k = 0; k < n; k++)
                  if (k != x && !p.solution[GridPoint(k, y)])
                    p.numbers[GridPoint(k, y)],
                for (var k = 0; k < n; k++)
                  if (k != y && !p.solution[GridPoint(x, k)])
                    p.numbers[GridPoint(x, k)],
              ];
              expect(
                twin,
                contains(v),
                reason: 'shaded cell must repeat a visible number',
              );
            }
          }
          final solved =
              (Hitori.solve(
                        size: n,
                        numbers: p.numbers,
                        maxSolutions: 2,
                        maxNodes: 10000000,
                      )
                      as SdkSuccess<HitoriSolveResult>)
                  .value;
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(_bitsOf(n, solved.solutions.single), _bitsOf(n, p.solution));
        }
      }
    });

    test('brute force agrees the 3x3 and 4x4 puzzles are unique', () {
      for (final n in [3, 4]) {
        for (var seed = 0; seed < 10; seed++) {
          final p =
              (HitoriGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<HitoriPuzzle>)
                  .value;
          expect(_bruteForce(n, p.numbers), {_bitsOf(n, p.solution)});
        }
      }
    });
  });
}
