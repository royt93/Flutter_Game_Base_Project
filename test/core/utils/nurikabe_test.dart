import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/nurikabe.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<int> _clues(int n, List<int> v) =>
    Grid<int>.generate(n, n, (p) => v[p.y * n + p.x]);

Grid<int> _none(int n) => Grid<int>.filled(n, n, 0);

Grid<bool> _sea(int n, Set<(int, int)> cells) =>
    Grid<bool>.generate(n, n, (p) => cells.contains((p.x, p.y)));

Grid<bool> _mask(int n, int bits) =>
    Grid<bool>.generate(n, n, (p) => (bits >> (p.y * n + p.x)) & 1 == 1);

int _bits(int n, Grid<bool> g) {
  var bits = 0;
  for (var i = 0; i < n * n; i++) {
    if (g[GridPoint(i % n, i ~/ n)]) bits |= 1 << i;
  }
  return bits;
}

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

/// Rule check written separately from the library: union-find over each
/// colour, plus a plain scan for 2x2 sea blocks.
bool _valid(int n, Grid<int> clues, Grid<bool> sea) {
  bool wet(int x, int y) => sea[GridPoint(x, y)];
  for (var y = 0; y + 1 < n; y++) {
    for (var x = 0; x + 1 < n; x++) {
      if (wet(x, y) && wet(x + 1, y) && wet(x, y + 1) && wet(x + 1, y + 1)) {
        return false;
      }
    }
  }
  final parent = List<int>.generate(n * n, (i) => i);
  int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (x + 1 < n && wet(x, y) == wet(x + 1, y)) {
        parent[find(y * n + x)] = find(y * n + x + 1);
      }
      if (y + 1 < n && wet(x, y) == wet(x, y + 1)) {
        parent[find(y * n + x)] = find((y + 1) * n + x);
      }
    }
  }
  final seaRoots = <int>{};
  final size = <int, int>{};
  final numbers = <int, List<int>>{};
  for (var i = 0; i < n * n; i++) {
    final x = i % n, y = i ~/ n;
    final r = find(i);
    if (wet(x, y)) {
      seaRoots.add(r);
      if (clues[GridPoint(x, y)] > 0) return false;
    } else {
      size[r] = (size[r] ?? 0) + 1;
      if (clues[GridPoint(x, y)] > 0) {
        (numbers[r] ??= []).add(clues[GridPoint(x, y)]);
      }
    }
  }
  if (seaRoots.length > 1) return false;
  for (final r in size.keys) {
    final nums = numbers[r] ?? const [];
    if (nums.length != 1 || nums.single != size[r]) return false;
  }
  return true;
}

final _all4 = [for (var b = 0; b < 1 << 16; b++) _mask(4, b)];

Set<int> _oracle(int n, Grid<int> clues) => {
  for (final g in _all4)
    if (_valid(n, clues, g)) _bits(n, g),
};

NurikabeSolveResult _solve(int n, Grid<int> c, {int solutions = 100}) =>
    (Nurikabe.solve(
              size: n,
              clues: c,
              maxSolutions: solutions,
              maxNodes: 10000000,
            )
            as SdkSuccess<NurikabeSolveResult>)
        .value;

NurikabeCheck _check(int n, Grid<int> c, Grid<bool> s) =>
    (Nurikabe.check(size: n, clues: c, sea: s) as SdkSuccess<NurikabeCheck>)
        .value;

void main() {
  group('Nurikabe.solve', () {
    test('rejects bad input without throwing', () {
      _invalid(Nurikabe.solve(size: 3, clues: _none(4)), 'board size');
      _invalid(Nurikabe.solve(size: 8, clues: _none(4)), 'board size');
      _invalid(Nurikabe.solve(size: 5, clues: _none(4)), '5 x 5');
      _invalid(
        Nurikabe.solve(size: 4, clues: _clues(4, [-1, ...List.filled(15, 0)])),
        'clues must',
      );
      _invalid(
        Nurikabe.solve(size: 4, clues: _clues(4, [17, ...List.filled(15, 0)])),
        'clues must',
      );
      _invalid(
        Nurikabe.solve(
          size: 4,
          clues: _clues(4, [9, 8, ...List.filled(14, 0)]),
        ),
        'add up',
      );
      _invalid(Nurikabe.solve(size: 4, clues: _none(4), maxSolutions: 0));
      _invalid(Nurikabe.solve(size: 4, clues: _none(4), maxSolutions: 101));
      _invalid(Nurikabe.solve(size: 4, clues: _none(4), maxNodes: 0));
      _invalid(Nurikabe.solve(size: 4, clues: _none(4), maxNodes: 10000001));
    });

    test('matches the exhaustive oracle on random 4x4 clue grids', () {
      final rng = Random(4);
      var checked = 0;
      for (var round = 0; round < 14; round++) {
        final base = _all4[rng.nextInt(_all4.length)];
        // Put one number on each white group of `base`, sized to the group.
        final v = List<int>.filled(16, 0);
        final seen = List<bool>.filled(16, false);
        for (var i = 0; i < 16; i++) {
          if (base[GridPoint(i % 4, i ~/ 4)] || seen[i]) continue;
          final cells = <int>[i];
          seen[i] = true;
          for (var k = 0; k < cells.length; k++) {
            final c = cells[k];
            for (final j in [
              if (c % 4 > 0) c - 1,
              if (c % 4 < 3) c + 1,
              if (c ~/ 4 > 0) c - 4,
              if (c ~/ 4 < 3) c + 4,
            ]) {
              if (!base[GridPoint(j % 4, j ~/ 4)] && !seen[j]) {
                seen[j] = true;
                cells.add(j);
              }
            }
          }
          if (rng.nextInt(100) < 85) {
            v[cells[rng.nextInt(cells.length)]] = cells.length;
          }
        }
        if (round.isOdd) v[rng.nextInt(16)] = 1 + rng.nextInt(4);
        if (v.fold<int>(0, (a, b) => a + b) > 16) continue;
        final c = _clues(4, v);
        final want = _oracle(4, c);
        final got = _solve(4, c);
        expect(got.complete, isTrue);
        final bits = got.solutions.map((g) => _bits(4, g)).toSet();
        expect(bits.length, got.solutions.length);
        if (want.length <= 100) {
          expect(bits, want, reason: 'clues=$v');
        } else {
          expect(got.solutions.length, 100);
          expect(want.containsAll(bits), isTrue);
        }
        checked++;
      }
      expect(checked, greaterThan(8));
    });

    test('a number as large as the board leaves no sea at all', () {
      final v = List.filled(16, 0);
      v[5] = 16;
      final got = _solve(4, _clues(4, v));
      expect(got.solutions.length, 1);
      expect(_bits(4, got.solutions.single), 0);
    });

    test('numbers that cannot all fit have no solution', () {
      final v = List.filled(16, 0);
      v[0] = 3;
      v[1] = 3;
      final got = _solve(4, _clues(4, v));
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('a board with no numbers has no solution', () {
      final got = _solve(4, _none(4));
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('maxSolutions caps the result exactly', () {
      // Found by search: this board has several shadings.
      final many = _clues(4, [1, 0, 2, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0]);
      final all = _oracle(4, many);
      expect(all.length, greaterThanOrEqualTo(3));
      for (final cap in [1, 2, 3]) {
        expect(_solve(4, many, solutions: cap).solutions.length, cap);
      }
      expect(_solve(4, many).solutions.length, all.length);
    });

    test('a tiny node budget reports an incomplete search', () {
      final v = List.filled(16, 0);
      v[0] = 2;
      v[15] = 2;
      final got =
          (Nurikabe.solve(size: 4, clues: _clues(4, v), maxNodes: 1)
                  as SdkSuccess<NurikabeSolveResult>)
              .value;
      expect(got.complete, isFalse);
    });
  });

  group('Nurikabe.check', () {
    // 2 . S 1
    // S S S S
    // 3 . . S
    // S S S S
    final c = _clues(4, [2, 0, 0, 1, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0]);
    final good = _sea(4, {
      (2, 0),
      (0, 1),
      (1, 1),
      (2, 1),
      (3, 1),
      (3, 2),
      (0, 3),
      (1, 3),
      (2, 3),
      (3, 3),
    });

    test('a correct shading is solved and found by the solver', () {
      expect(_valid(4, c, good), isTrue);
      final r = _check(4, c, good);
      expect(r.isSolved, isTrue);
      expect(r.pools, isEmpty);
      expect(r.wrongIslands, isEmpty);
      expect(r.splitSea, isEmpty);
      expect(
        _solve(4, c).solutions.map((g) => _bits(4, g)),
        contains(_bits(4, good)),
      );
    });

    test('a 2x2 block of sea is flagged cell by cell', () {
      final r = _check(
        4,
        _clues(4, [1, ...List.filled(15, 0)]),
        _sea(4, {(1, 1), (2, 1), (1, 2), (2, 2)}),
      );
      expect(r.pools, [
        const GridPoint(1, 1),
        const GridPoint(2, 1),
        const GridPoint(1, 2),
        const GridPoint(2, 2),
      ]);
      expect(r.isSolved, isFalse);
    });

    test('a shaded numbered cell is wrong', () {
      final r = _check(
        4,
        _clues(4, [2, ...List.filled(15, 0)]),
        _sea(4, {(0, 0)}),
      );
      expect(r.wrongIslands, contains(const GridPoint(0, 0)));
    });

    test('an island with the wrong size, two numbers or none is wrong', () {
      // Wrong size: the number 3 on a group of one cell.
      var r = _check(
        4,
        _clues(4, [3, ...List.filled(15, 0)]),
        _sea(4, {(1, 0), (0, 1), (1, 1)}),
      );
      expect(r.wrongIslands, contains(const GridPoint(0, 0)));
      // Two numbers in one white group.
      r = _check(
        4,
        _clues(4, [2, 0, 1, ...List.filled(13, 0)]),
        _sea(4, {(0, 1), (1, 1), (2, 1), (3, 1)}),
      );
      expect(r.wrongIslands.map((p) => p.y), contains(0));
      // A white group without any number.
      r = _check(4, _none(4), _sea(4, {(0, 0)}));
      expect(r.wrongIslands.length, 15);
      // The right size is accepted.
      r = _check(4, c, good);
      expect(r.wrongIslands, isEmpty);
    });

    test('isSolved needs the pool rule on its own', () {
      // One island of 12 around a 2x2 sea block: only the pool is wrong.
      final v = List.filled(16, 0);
      v[0] = 12;
      final r = _check(
        4,
        _clues(4, v),
        _sea(4, {(1, 1), (2, 1), (1, 2), (2, 2)}),
      );
      expect(r.wrongIslands, isEmpty);
      expect(r.splitSea, isEmpty);
      expect(r.pools.length, 4);
      expect(r.isSolved, isFalse);
    });

    test('isSolved needs the single sea piece on its own', () {
      // One island of 14 and two sea cells in opposite corners.
      final v = List.filled(16, 0);
      v[5] = 14;
      final r = _check(4, _clues(4, v), _sea(4, {(0, 0), (3, 3)}));
      expect(r.wrongIslands, isEmpty);
      expect(r.pools, isEmpty);
      expect(r.splitSea, [const GridPoint(3, 3)]);
      expect(r.isSolved, isFalse);
    });

    test('sea cut in two is reported against the later piece', () {
      final r = _check(4, _none(4), _sea(4, {(0, 0), (3, 3)}));
      expect(r.splitSea, [const GridPoint(3, 3)]);
      expect(r.pools, isEmpty);
    });

    test('a connected sea reports no split', () {
      final r = _check(4, _none(4), _sea(4, {(0, 0), (1, 0), (2, 0)}));
      expect(r.splitSea, isEmpty);
    });

    test('rejects a bad size or mismatched shading', () {
      _invalid(
        Nurikabe.check(size: 4, clues: _none(5), sea: _sea(4, {})),
        '4 x 4',
      );
      _invalid(
        Nurikabe.check(
          size: 4,
          clues: _none(4),
          sea: Grid<bool>.filled(5, 5, false),
        ),
        '4 x 4',
      );
    });
  });

  group('NurikabeGenerator', () {
    test('rejects bad input', () {
      _invalid(NurikabeGenerator.generate(size: 3, seed: 1), 'board size');
      _invalid(NurikabeGenerator.generate(size: 8, seed: 1), 'board size');
      _invalid(NurikabeGenerator.generate(size: 5, seed: 1, maxAttempts: 0));
      _invalid(NurikabeGenerator.generate(size: 5, seed: 1, maxAttempts: 1001));
      _invalid(
        NurikabeGenerator.generate(size: 5, seed: 1, maxNodesPerCheck: 0),
      );
      _invalid(
        NurikabeGenerator.generate(
          size: 5,
          seed: 1,
          maxNodesPerCheck: 10000001,
        ),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = NurikabeGenerator.generate(
        size: 6,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<NurikabePuzzle>>());
      final f = r as SdkFailure<NurikabePuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      NurikabePuzzle make(int s) =>
          (NurikabeGenerator.generate(size: 5, seed: s)
                  as SdkSuccess<NurikabePuzzle>)
              .value;
      String key(NurikabePuzzle p) =>
          '${_bits(5, p.solution)}|${[for (var i = 0; i < 25; i++) p.clues[GridPoint(i % 5, i ~/ 5)]]}';
      expect(key(make(11)), key(make(11)));
      expect({for (var s = 0; s < 8; s++) key(make(s))}.length, greaterThan(1));
    });

    test('size 7 is the largest supported side', () {
      expect(
        NurikabeGenerator.generate(size: 7, seed: 1),
        isA<SdkSuccess<NurikabePuzzle>>(),
      );
    });

    test('every size 4..7 gives a valid, unique puzzle', () {
      for (var n = Nurikabe.minSize; n <= Nurikabe.maxSize; n++) {
        for (var seed = 0; seed < 8; seed++) {
          final p =
              (NurikabeGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<NurikabePuzzle>)
                  .value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          expect(
            _valid(n, p.clues, p.solution),
            isTrue,
            reason: 'n=$n s=$seed',
          );
          expect(_check(n, p.clues, p.solution).isSolved, isTrue);
          final solved = _solve(n, p.clues, solutions: 2);
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(_bits(n, solved.solutions.single), _bits(n, p.solution));
          for (var i = 0; i < n * n; i++) {
            final pt = GridPoint(i % n, i ~/ n);
            if (p.clues[pt] > 0) {
              expect(p.solution[pt], isFalse, reason: 'numbers sit on land');
            }
          }
        }
      }
    });

    test('generated puzzles solve inside a small node budget', () {
      // Guards the pruning rules: without them these boards need many times
      // more nodes although the answers stay the same.
      for (final n in [6, 7]) {
        for (var seed = 0; seed < 6; seed++) {
          final p =
              (NurikabeGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<NurikabePuzzle>)
                  .value;
          final r =
              (Nurikabe.solve(size: n, clues: p.clues, maxNodes: 3000)
                      as SdkSuccess<NurikabeSolveResult>)
                  .value;
          expect(r.complete, isTrue, reason: 'n=$n seed=$seed');
          expect(r.solutions.length, 1);
        }
      }
    });

    test('the exhaustive oracle agrees the 4x4 puzzles are unique', () {
      for (var seed = 0; seed < 10; seed++) {
        final p =
            (NurikabeGenerator.generate(size: 4, seed: seed)
                    as SdkSuccess<NurikabePuzzle>)
                .value;
        expect(_oracle(4, p.clues), {_bits(4, p.solution)});
      }
    });
  });
}
