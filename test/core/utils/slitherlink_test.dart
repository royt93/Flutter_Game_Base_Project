import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/slitherlink.dart';

Grid<int> _clues(int n, List<int> v) =>
    Grid<int>.generate(n, n, (p) => v[p.y * n + p.x]);

Grid<int> _none(int n) => Grid<int>.filled(n, n, -1);

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

String _sig(int n, SlitherlinkEdges e) => [
  for (var y = 0; y <= n; y++)
    for (var x = 0; x < n; x++)
      if (e.horizontal[GridPoint(x, y)]) 'h$x,$y',
  for (var y = 0; y < n; y++)
    for (var x = 0; x <= n; x++)
      if (e.vertical[GridPoint(x, y)]) 'v$x,$y',
].join(' ');

/// The loop that outlines the cells set in [mask] (board border counts as
/// outside), or `null` when that outline is not one simple loop.
SlitherlinkEdges? _outlineOf(int n, int mask) {
  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < n && y < n && (mask >> (y * n + x)) & 1 == 1;
  final e = SlitherlinkEdges(
    Grid<bool>.generate(n, n + 1, (p) => at(p.x, p.y) != at(p.x, p.y - 1)),
    Grid<bool>.generate(n + 1, n, (p) => at(p.x, p.y) != at(p.x - 1, p.y)),
  );
  final w = n + 1;
  final deg = List<int>.filled(w * w, 0);
  final parent = List<int>.generate(w * w, (i) => i);
  int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
  void join(int a, int b) {
    deg[a]++;
    deg[b]++;
    parent[find(a)] = find(b);
  }

  var edges = 0;
  for (var y = 0; y <= n; y++) {
    for (var x = 0; x < n; x++) {
      if (e.horizontal[GridPoint(x, y)]) {
        join(y * w + x, y * w + x + 1);
        edges++;
      }
    }
  }
  for (var y = 0; y < n; y++) {
    for (var x = 0; x <= n; x++) {
      if (e.vertical[GridPoint(x, y)]) {
        join(y * w + x, (y + 1) * w + x);
        edges++;
      }
    }
  }
  if (edges == 0) return null;
  final roots = <int>{};
  for (var i = 0; i < w * w; i++) {
    if (deg[i] == 0) continue;
    if (deg[i] != 2) return null;
    roots.add(find(i));
  }
  return roots.length == 1 ? e : null;
}

int _sidesOn(int n, SlitherlinkEdges e, int x, int y) =>
    (e.horizontal[GridPoint(x, y)] ? 1 : 0) +
    (e.horizontal[GridPoint(x, y + 1)] ? 1 : 0) +
    (e.vertical[GridPoint(x, y)] ? 1 : 0) +
    (e.vertical[GridPoint(x + 1, y)] ? 1 : 0);

/// Every loop on an n x n board, found by trying every set of inside cells.
final _allLoops = <int, List<SlitherlinkEdges>>{
  for (final n in [3, 4])
    n: [for (var m = 1; m < 1 << (n * n); m++) ?_outlineOf(n, m)],
};

Set<String> _oracle(int n, Grid<int> clues) => {
  for (final e in _allLoops[n]!)
    if ([
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++)
          clues[GridPoint(x, y)] < 0 ||
              clues[GridPoint(x, y)] == _sidesOn(n, e, x, y),
    ].every((ok) => ok))
      _sig(n, e),
};

SlitherlinkSolveResult _solve(int n, Grid<int> clues, {int solutions = 100}) =>
    (Slitherlink.solve(
              size: n,
              clues: clues,
              maxSolutions: solutions,
              maxNodes: 10000000,
            )
            as SdkSuccess<SlitherlinkSolveResult>)
        .value;

SlitherlinkCheck _check(int n, Grid<int> c, SlitherlinkEdges e) =>
    (Slitherlink.check(size: n, clues: c, edges: e)
            as SdkSuccess<SlitherlinkCheck>)
        .value;

SlitherlinkEdges _drawn(
  int n, {
  Set<(int, int)> h = const {},
  Set<(int, int)> v = const {},
}) => SlitherlinkEdges(
  Grid<bool>.generate(n, n + 1, (p) => h.contains((p.x, p.y))),
  Grid<bool>.generate(n + 1, n, (p) => v.contains((p.x, p.y))),
);

void main() {
  test('the oracle sees the loop counts of small boards', () {
    // Guards the oracle helper itself against silently finding nothing.
    expect(_allLoops[3]!.length, greaterThan(50));
    expect(_allLoops[4]!.length, greaterThan(_allLoops[3]!.length));
  });

  group('Slitherlink.solve', () {
    test('rejects bad input without throwing', () {
      _invalid(Slitherlink.solve(size: 2, clues: _none(3)), 'board size');
      _invalid(Slitherlink.solve(size: 7, clues: _none(3)), 'board size');
      _invalid(Slitherlink.solve(size: 4, clues: _none(3)), '4 x 4');
      _invalid(
        Slitherlink.solve(
          size: 3,
          clues: _clues(3, [5, ...List.filled(8, -1)]),
        ),
        '0..4',
      );
      _invalid(
        Slitherlink.solve(
          size: 3,
          clues: _clues(3, [-2, ...List.filled(8, -1)]),
        ),
        '0..4',
      );
      _invalid(Slitherlink.solve(size: 3, clues: _none(3), maxSolutions: 0));
      _invalid(Slitherlink.solve(size: 3, clues: _none(3), maxSolutions: 101));
      _invalid(Slitherlink.solve(size: 3, clues: _none(3), maxNodes: 0));
      _invalid(Slitherlink.solve(size: 3, clues: _none(3), maxNodes: 10000001));
    });

    test('matches the cell-subset oracle on random 3x3 and 4x4 clue grids', () {
      final rng = Random(3);
      for (final n in [3, 3, 3, 4, 4, 4, 4, 4]) {
        final loops = _allLoops[n]!;
        for (var round = 0; round < 8; round++) {
          final base = loops[rng.nextInt(loops.length)];
          final v = [
            for (var i = 0; i < n * n; i++)
              rng.nextInt(100) < 55 ? _sidesOn(n, base, i % n, i ~/ n) : -1,
          ];
          if (round.isOdd) v[rng.nextInt(n * n)] = rng.nextInt(5);
          final c = _clues(n, v);
          final want = _oracle(n, c);
          final got = _solve(n, c);
          expect(got.complete, isTrue);
          final sigs = got.solutions.map((e) => _sig(n, e)).toSet();
          expect(sigs.length, got.solutions.length);
          if (want.length <= 100) {
            expect(sigs, want, reason: 'n=$n clues=$v');
          } else {
            expect(got.solutions.length, 100);
            expect(want.containsAll(sigs), isTrue);
          }
        }
      }
    });

    test('the number 4 forces a lone unit square', () {
      final v = List.filled(9, -1);
      v[4] = 4;
      final got = _solve(3, _clues(3, v));
      expect(got.solutions.length, 1);
      expect(_sig(3, got.solutions.single), 'h1,1 h1,2 v1,1 v2,1');
    });

    test('clues that are all zero leave no loop, not an empty one', () {
      final got = _solve(3, _clues(3, List.filled(9, 0)));
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('clues drawn from two separate loops never return two loops', () {
      final two = _drawn(
        4,
        h: {(0, 0), (0, 1), (2, 2), (2, 3)},
        v: {(0, 0), (1, 0), (2, 2), (3, 2)},
      );
      final c = Grid<int>.generate(4, 4, (p) => _sidesOn(4, two, p.x, p.y));
      final got = _solve(4, c);
      expect(got.complete, isTrue);
      expect({for (final e in got.solutions) _sig(4, e)}, _oracle(4, c));
      for (final e in got.solutions) {
        expect(_check(4, c, e).loopCount, 1);
      }
    });

    test('a contradictory clue set has no solution', () {
      final v = List.filled(9, -1);
      v[0] = 4;
      v[1] = 4;
      final got = _solve(3, _clues(3, v));
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('an all-blank board still finds every loop up to the cap', () {
      final got = _solve(3, _none(3), solutions: 5);
      expect(got.solutions.length, 5);
      for (final e in got.solutions) {
        expect(_check(3, _none(3), e).loopCount, 1);
      }
    });

    test('maxSolutions caps the result exactly', () {
      for (final cap in [1, 2, 3]) {
        expect(_solve(4, _none(4), solutions: cap).solutions.length, cap);
      }
    });

    test('a tiny node budget reports an incomplete search', () {
      final got =
          (Slitherlink.solve(size: 4, clues: _none(4), maxNodes: 1)
                  as SdkSuccess<SlitherlinkSolveResult>)
              .value;
      expect(got.complete, isFalse);
    });
  });

  group('Slitherlink.check', () {
    final square = _drawn(3, h: {(1, 1), (1, 2)}, v: {(1, 1), (2, 1)});
    final centre = _clues(3, [-1, -1, -1, -1, 4, -1, -1, -1, -1]);

    test('a correct loop is solved', () {
      final r = _check(3, centre, square);
      expect(r.isSolved, isTrue);
      expect(r.loopCount, 1);
      expect(r.edgeCount, 4);
      expect(r.badVertices, isEmpty);
      expect(r.wrongClues, isEmpty);
    });

    test('an empty drawing has wrong numbers and no loop', () {
      final r = _check(3, centre, SlitherlinkEdges.empty(3));
      expect(r.isSolved, isFalse);
      expect(r.loopCount, 0);
      expect(r.edgeCount, 0);
      expect(r.wrongClues, [const GridPoint(1, 1)]);
    });

    test('a zero clue is satisfied by an empty cell, not flagged', () {
      final c = _clues(3, [0, ...List.filled(8, -1)]);
      expect(_check(3, c, _drawn(3, h: {(2, 2)})).wrongClues, isEmpty);
      expect(_check(3, c, _drawn(3, h: {(0, 0)})).wrongClues, [
        const GridPoint(0, 0),
      ]);
    });

    test('a dangling edge makes both end points bad', () {
      final r = _check(3, _none(3), _drawn(3, h: {(0, 0)}));
      expect(r.badVertices, [const GridPoint(0, 0), const GridPoint(1, 0)]);
      expect(r.loopCount, 0);
      expect(r.isSolved, isFalse);
    });

    test('two squares touching at a corner make a degree-4 point', () {
      final e = _drawn(
        3,
        h: {(0, 0), (0, 1), (1, 1), (1, 2)},
        v: {(0, 0), (1, 0), (1, 1), (2, 1)},
      );
      final r = _check(3, _none(3), e);
      expect(r.badVertices, [const GridPoint(1, 1)]);
      expect(r.isSolved, isFalse);
    });

    test('two separate loops are counted and never solved', () {
      final e = _drawn(
        5,
        h: {(0, 0), (0, 1), (3, 3), (3, 4)},
        v: {(0, 0), (1, 0), (3, 3), (4, 3)},
      );
      final r = _check(5, _none(5), e);
      expect(r.badVertices, isEmpty);
      expect(r.loopCount, 2);
      expect(r.isSolved, isFalse);
    });

    test('rejects a bad size or mismatched edge grids', () {
      _invalid(
        Slitherlink.check(size: 3, clues: _none(4), edges: square),
        '3 x 3',
      );
      _invalid(
        Slitherlink.check(
          size: 3,
          clues: _none(3),
          edges: SlitherlinkEdges.empty(4),
        ),
        'horizontal',
      );
      _invalid(
        Slitherlink.check(
          size: 3,
          clues: _none(3),
          edges: SlitherlinkEdges(
            Grid<bool>.filled(3, 4, false),
            Grid<bool>.filled(3, 3, false),
          ),
        ),
        'vertical',
      );
    });
  });

  group('SlitherlinkGenerator', () {
    test('rejects bad input', () {
      _invalid(SlitherlinkGenerator.generate(size: 2, seed: 1), 'board size');
      _invalid(SlitherlinkGenerator.generate(size: 7, seed: 1), 'board size');
      _invalid(SlitherlinkGenerator.generate(size: 4, seed: 1, maxAttempts: 0));
      _invalid(
        SlitherlinkGenerator.generate(size: 4, seed: 1, maxAttempts: 1001),
      );
      _invalid(
        SlitherlinkGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 0),
      );
      _invalid(
        SlitherlinkGenerator.generate(
          size: 4,
          seed: 1,
          maxNodesPerCheck: 10000001,
        ),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = SlitherlinkGenerator.generate(
        size: 5,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<SlitherlinkPuzzle>>());
      final f = r as SdkFailure<SlitherlinkPuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      SlitherlinkPuzzle make(int s) =>
          (SlitherlinkGenerator.generate(size: 5, seed: s)
                  as SdkSuccess<SlitherlinkPuzzle>)
              .value;
      String key(SlitherlinkPuzzle p) =>
          '${_sig(5, p.solution)}|${[for (var i = 0; i < 25; i++) p.clues[GridPoint(i % 5, i ~/ 5)]]}';
      expect(key(make(11)), key(make(11)));
      expect({for (var s = 0; s < 8; s++) key(make(s))}.length, greaterThan(1));
    });

    test('the first drawn region is always a usable loop of real size', () {
      for (var n = 4; n <= Slitherlink.maxSize; n++) {
        for (var seed = 0; seed < 30; seed++) {
          final p =
              (SlitherlinkGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<SlitherlinkPuzzle>)
                  .value;
          expect(p.attempts, 1, reason: 'n=$n seed=$seed');
          expect(
            _check(n, p.clues, p.solution).edgeCount,
            greaterThanOrEqualTo(2 * n + 4),
          );
        }
      }
    });

    test('size 6 is the largest supported side', () {
      expect(
        SlitherlinkGenerator.generate(size: 6, seed: 1),
        isA<SdkSuccess<SlitherlinkPuzzle>>(),
      );
    });

    test('every size 3..6 gives a valid, unique puzzle', () {
      for (var n = Slitherlink.minSize; n <= Slitherlink.maxSize; n++) {
        for (var seed = 0; seed < 12; seed++) {
          final p =
              (SlitherlinkGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<SlitherlinkPuzzle>)
                  .value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          final chk = _check(n, p.clues, p.solution);
          expect(chk.isSolved, isTrue, reason: 'n=$n s=$seed');
          expect(chk.loopCount, 1);
          final solved = _solve(n, p.clues, solutions: 2);
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(_sig(n, solved.solutions.single), _sig(n, p.solution));
        }
      }
    });

    test('every kept clue is needed (dropping any one breaks uniqueness)', () {
      for (var seed = 0; seed < 6; seed++) {
        final p =
            (SlitherlinkGenerator.generate(size: 4, seed: seed)
                    as SdkSuccess<SlitherlinkPuzzle>)
                .value;
        for (var i = 0; i < 16; i++) {
          final pt = GridPoint(i % 4, i ~/ 4);
          if (p.clues[pt] < 0) continue;
          final fewer = Grid<int>.generate(
            4,
            4,
            (q) => q == pt ? -1 : p.clues[q],
          );
          expect(
            _solve(4, fewer, solutions: 2).solutions.length,
            2,
            reason: 'seed $seed clue $i is redundant',
          );
        }
      }
    });

    test(
      'the cell-subset oracle agrees the 3x3 and 4x4 puzzles are unique',
      () {
        for (final n in [3, 4]) {
          for (var seed = 0; seed < 10; seed++) {
            final p =
                (SlitherlinkGenerator.generate(size: n, seed: seed)
                        as SdkSuccess<SlitherlinkPuzzle>)
                    .value;
            expect(_oracle(n, p.clues), {_sig(n, p.solution)});
          }
        }
      },
    );
  });
}
