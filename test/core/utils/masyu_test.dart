import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/masyu.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<int> _circles(int n, Map<(int, int), int> at) =>
    Grid<int>.generate(n, n, (p) => at[(p.x, p.y)] ?? 0);

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

String _sig(int n, MasyuEdges e) => [
  for (var y = 0; y < n; y++)
    for (var x = 0; x < n - 1; x++)
      if (e.horizontal[GridPoint(x, y)]) 'h$x,$y',
  for (var y = 0; y < n - 1; y++)
    for (var x = 0; x < n; x++)
      if (e.vertical[GridPoint(x, y)]) 'v$x,$y',
].join(' ');

MasyuEdges _drawn(
  int n, {
  Set<(int, int)> h = const {},
  Set<(int, int)> v = const {},
}) => MasyuEdges(
  Grid<bool>.generate(n - 1, n, (p) => h.contains((p.x, p.y))),
  Grid<bool>.generate(n, n - 1, (p) => v.contains((p.x, p.y))),
);

/// Edge directions (dx, dy) that leave cell (x, y) along a drawn edge.
List<(int, int)> _out(int n, MasyuEdges e, int x, int y) => [
  if (x > 0 && e.horizontal[GridPoint(x - 1, y)]) (-1, 0),
  if (x < n - 1 && e.horizontal[GridPoint(x, y)]) (1, 0),
  if (y > 0 && e.vertical[GridPoint(x, y - 1)]) (0, -1),
  if (y < n - 1 && e.vertical[GridPoint(x, y)]) (0, 1),
];

bool _straight(List<(int, int)> d) =>
    d.length == 2 && d[0].$1 == -d[1].$1 && d[0].$2 == -d[1].$2;

/// The Masyu rule for a circle of [kind] at (x, y), written separately from
/// the library: neighbours are inspected through their own drawn directions.
bool _ruleHolds(int n, MasyuEdges e, int x, int y, int kind) {
  final d = _out(n, e, x, y);
  if (d.length != 2) return false;
  bool throughStraight(int nx, int ny) => _straight(_out(n, e, nx, ny));
  if (kind == Masyu.white) {
    if (!_straight(d)) return false;
    return d.any((v) => !throughStraight(x + v.$1, y + v.$2));
  }
  if (_straight(d)) return false;
  return d.every((v) => throughStraight(x + v.$1, y + v.$2));
}

/// The loop that outlines the (n-1)x(n-1) region cells set in [mask], or null
/// when the outline is not one simple loop.
MasyuEdges? _loopOf(int n, int mask) {
  final m = n - 1;
  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < m && y < m && (mask >> (y * m + x)) & 1 == 1;
  final e = MasyuEdges(
    Grid<bool>.generate(m, n, (p) => at(p.x, p.y) != at(p.x, p.y - 1)),
    Grid<bool>.generate(n, m, (p) => at(p.x, p.y) != at(p.x - 1, p.y)),
  );
  final deg = List<int>.filled(n * n, 0);
  final parent = List<int>.generate(n * n, (i) => i);
  int find(int a) => parent[a] == a ? a : parent[a] = find(parent[a]);
  void join(int a, int b) {
    deg[a]++;
    deg[b]++;
    parent[find(a)] = find(b);
  }

  var edges = 0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n - 1; x++) {
      if (e.horizontal[GridPoint(x, y)]) {
        join(y * n + x, y * n + x + 1);
        edges++;
      }
    }
  }
  for (var y = 0; y < n - 1; y++) {
    for (var x = 0; x < n; x++) {
      if (e.vertical[GridPoint(x, y)]) {
        join(y * n + x, (y + 1) * n + x);
        edges++;
      }
    }
  }
  if (edges == 0) return null;
  final roots = <int>{};
  for (var i = 0; i < n * n; i++) {
    if (deg[i] == 0) continue;
    if (deg[i] != 2) return null;
    roots.add(find(i));
  }
  return roots.length == 1 ? e : null;
}

/// Every loop on an n x n board of cell centres.
final _allLoops = <int, List<MasyuEdges>>{
  for (final n in [4, 5])
    n: [
      for (var mask = 1; mask < 1 << ((n - 1) * (n - 1)); mask++)
        ?_loopOf(n, mask),
    ],
};

Set<String> _oracle(int n, Grid<int> circles) => {
  for (final e in _allLoops[n]!)
    if ([
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++)
          circles[GridPoint(x, y)] == 0 ||
              _ruleHolds(n, e, x, y, circles[GridPoint(x, y)]),
    ].every((ok) => ok))
      _sig(n, e),
};

MasyuSolveResult _solve(int n, Grid<int> c, {int solutions = 100}) =>
    (Masyu.solve(
              size: n,
              circles: c,
              maxSolutions: solutions,
              maxNodes: 10000000,
            )
            as SdkSuccess<MasyuSolveResult>)
        .value;

MasyuCheck _check(int n, Grid<int> c, MasyuEdges e) =>
    (Masyu.check(size: n, circles: c, edges: e) as SdkSuccess<MasyuCheck>)
        .value;

/// The 12 border cells of a 4 x 4 board as one loop.
final _ring = _drawn(
  4,
  h: {(0, 0), (1, 0), (2, 0), (0, 3), (1, 3), (2, 3)},
  v: {(0, 0), (0, 1), (0, 2), (3, 0), (3, 1), (3, 2)},
);

void main() {
  test('the oracle finds the loops of small boards', () {
    expect(_allLoops[4]!.length, greaterThan(20));
    expect(_allLoops[5]!.length, greaterThan(_allLoops[4]!.length));
    expect(_sig(4, _ring), _sig(4, _loopOf(4, 0x1ff)!));
  });

  group('Masyu.solve', () {
    test('rejects bad input without throwing', () {
      _invalid(Masyu.solve(size: 3, circles: _circles(4, {})), 'board size');
      _invalid(Masyu.solve(size: 7, circles: _circles(4, {})), 'board size');
      _invalid(Masyu.solve(size: 5, circles: _circles(4, {})), '5 x 5');
      _invalid(
        Masyu.solve(size: 4, circles: _circles(4, {(0, 0): 3})),
        'circles must',
      );
      _invalid(
        Masyu.solve(size: 4, circles: _circles(4, {(0, 0): -1})),
        'circles must',
      );
      _invalid(Masyu.solve(size: 4, circles: _circles(4, {}), maxSolutions: 0));
      _invalid(
        Masyu.solve(size: 4, circles: _circles(4, {}), maxSolutions: 101),
      );
      _invalid(Masyu.solve(size: 4, circles: _circles(4, {}), maxNodes: 0));
      _invalid(
        Masyu.solve(size: 4, circles: _circles(4, {}), maxNodes: 10000001),
      );
    });

    test('matches the region oracle on random 4x4 and 5x5 circle grids', () {
      final rng = Random(9);
      for (final n in [4, 4, 4, 5, 5]) {
        final loops = _allLoops[n]!;
        for (var round = 0; round < 6; round++) {
          final base = loops[rng.nextInt(loops.length)];
          final at = <(int, int), int>{};
          for (var y = 0; y < n; y++) {
            for (var x = 0; x < n; x++) {
              for (final kind in [Masyu.white, Masyu.black]) {
                if (_ruleHolds(n, base, x, y, kind) && rng.nextInt(100) < 70) {
                  at[(x, y)] = kind;
                }
              }
            }
          }
          if (round.isOdd) {
            at[(rng.nextInt(n), rng.nextInt(n))] = 1 + rng.nextInt(2);
          }
          final c = _circles(n, at);
          final want = _oracle(n, c);
          final got = _solve(n, c);
          expect(got.complete, isTrue);
          final sigs = got.solutions.map((e) => _sig(n, e)).toSet();
          expect(sigs.length, got.solutions.length);
          if (want.length <= 100) {
            expect(sigs, want, reason: 'n=$n circles=$at');
          } else {
            expect(got.solutions.length, 100);
            expect(want.containsAll(sigs), isTrue);
          }
        }
      }
    });

    test('a white circle in a corner can never be straight', () {
      final got = _solve(4, _circles(4, {(0, 0): Masyu.white}));
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('two touching black circles contradict each other', () {
      final got = _solve(
        4,
        _circles(4, {(1, 1): Masyu.black, (2, 1): Masyu.black}),
      );
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test('a circle the loop could skip is still forced onto the loop', () {
      final got = _solve(4, _circles(4, {(1, 1): Masyu.black}), solutions: 100);
      expect(got.solutions, isNotEmpty);
      for (final e in got.solutions) {
        expect(_out(4, e, 1, 1).length, 2);
        expect(_ruleHolds(4, e, 1, 1, Masyu.black), isTrue);
      }
    });

    test('with no circles the empty drawing is not a solution', () {
      final got = _solve(4, _circles(4, {}));
      for (final e in got.solutions) {
        expect(_check(4, _circles(4, {}), e).loopCount, 1);
      }
      expect(got.solutions.length, 100, reason: 'more than 100 loops exist');
    });

    test('maxSolutions caps the result exactly', () {
      for (final cap in [1, 2, 3]) {
        expect(
          _solve(4, _circles(4, {}), solutions: cap).solutions.length,
          cap,
        );
      }
    });

    test('a tiny node budget reports an incomplete search', () {
      final got =
          (Masyu.solve(size: 4, circles: _circles(4, {}), maxNodes: 1)
                  as SdkSuccess<MasyuSolveResult>)
              .value;
      expect(got.complete, isFalse);
    });
  });

  group('Masyu.check', () {
    final ok = _circles(4, {(0, 0): Masyu.black, (1, 0): Masyu.white});

    test('a correct loop is solved', () {
      final r = _check(4, ok, _ring);
      expect(r.isSolved, isTrue);
      expect(r.loopCount, 1);
      expect(r.edgeCount, 12);
      expect(r.badCells, isEmpty);
      expect(r.wrongCircles, isEmpty);
    });

    test('a circle the loop does not reach is wrong', () {
      final r = _check(4, _circles(4, {(1, 1): Masyu.white}), _ring);
      expect(r.wrongCircles, [const GridPoint(1, 1)]);
      expect(r.isSolved, isFalse);
    });

    test(
      'a black circle on a straight stretch and a white on a corner fail',
      () {
        final r = _check(
          4,
          _circles(4, {(1, 0): Masyu.black, (0, 0): Masyu.white}),
          _ring,
        );
        expect(r.wrongCircles, [const GridPoint(0, 0), const GridPoint(1, 0)]);
      },
    );

    test('a white circle needs a turn next to it', () {
      // A 2-cell-wide ring keeps the whole top row straight: no turn beside
      // (1, 0) when its neighbours (0, 0) and (2, 0) both run straight.
      final straightRow = _drawn(
        4,
        h: {(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1)},
        v: {(0, 0), (3, 0)},
      );
      final r = _check(4, _circles(4, {(1, 0): Masyu.white}), straightRow);
      expect(r.badCells, isEmpty);
      expect(r.loopCount, 1);
      expect(r.wrongCircles, isEmpty);
      final r2 = _check(4, _circles(4, {(2, 0): Masyu.white}), straightRow);
      expect(r2.wrongCircles, isEmpty);
      final r3 = _check(
        4,
        _circles(4, {(1, 0): Masyu.white}),
        _drawn(
          4,
          h: {(0, 0), (1, 0), (2, 0)},
          v: {(0, 0), (1, 0), (2, 0), (3, 0)},
        ),
      );
      expect(r3.wrongCircles, [const GridPoint(1, 0)]);
    });

    test('a black circle needs straight cells on both sides', () {
      final bent = _drawn(
        4,
        h: {(0, 0), (0, 1), (1, 1)},
        v: {(0, 0), (1, 0), (2, 0)},
      );
      final r = _check(4, _circles(4, {(0, 0): Masyu.black}), bent);
      expect(r.wrongCircles, [const GridPoint(0, 0)]);
    });

    test('an empty drawing has wrong circles and no loop', () {
      final r = _check(4, ok, MasyuEdges.empty(4));
      expect(r.wrongCircles.length, 2);
      expect(r.loopCount, 0);
      expect(r.edgeCount, 0);
      expect(r.isSolved, isFalse);
    });

    test('a dangling edge makes both end cells bad', () {
      final r = _check(4, _circles(4, {}), _drawn(4, h: {(0, 0)}));
      expect(r.badCells, [const GridPoint(0, 0), const GridPoint(1, 0)]);
      expect(r.loopCount, 0);
    });

    test('a cross makes a degree-4 cell', () {
      final r = _check(
        4,
        _circles(4, {}),
        _drawn(4, h: {(0, 1), (1, 1)}, v: {(1, 0), (1, 1)}),
      );
      expect(r.badCells, contains(const GridPoint(1, 1)));
      expect(r.isSolved, isFalse);
    });

    test('two separate loops are counted and never solved', () {
      final two = _drawn(
        4,
        h: {(0, 0), (0, 1), (2, 2), (2, 3)},
        v: {(0, 0), (1, 0), (2, 2), (3, 2)},
      );
      final r = _check(4, _circles(4, {}), two);
      expect(r.badCells, isEmpty);
      expect(r.loopCount, 2);
      expect(r.isSolved, isFalse);
    });

    test('rejects a bad size or mismatched edge grids', () {
      _invalid(
        Masyu.check(size: 4, circles: _circles(5, {}), edges: _ring),
        '4 x 4',
      );
      _invalid(
        Masyu.check(
          size: 4,
          circles: _circles(4, {}),
          edges: MasyuEdges.empty(5),
        ),
        'horizontal',
      );
      _invalid(
        Masyu.check(
          size: 4,
          circles: _circles(4, {}),
          edges: MasyuEdges(
            Grid<bool>.filled(3, 4, false),
            Grid<bool>.filled(3, 3, false),
          ),
        ),
        'vertical',
      );
    });
  });

  group('MasyuGenerator', () {
    test('rejects bad input', () {
      _invalid(MasyuGenerator.generate(size: 3, seed: 1), 'board size');
      _invalid(MasyuGenerator.generate(size: 7, seed: 1), 'board size');
      _invalid(MasyuGenerator.generate(size: 5, seed: 1, maxAttempts: 0));
      _invalid(MasyuGenerator.generate(size: 5, seed: 1, maxAttempts: 1001));
      _invalid(MasyuGenerator.generate(size: 5, seed: 1, maxNodesPerCheck: 0));
      _invalid(
        MasyuGenerator.generate(size: 5, seed: 1, maxNodesPerCheck: 10000001),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = MasyuGenerator.generate(
        size: 6,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<MasyuPuzzle>>());
      final f = r as SdkFailure<MasyuPuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      MasyuPuzzle make(int s) =>
          (MasyuGenerator.generate(size: 5, seed: s) as SdkSuccess<MasyuPuzzle>)
              .value;
      String key(MasyuPuzzle p) =>
          '${_sig(5, p.solution)}|${[for (var i = 0; i < 25; i++) p.circles[GridPoint(i % 5, i ~/ 5)]]}';
      expect(key(make(11)), key(make(11)));
      expect({for (var s = 0; s < 8; s++) key(make(s))}.length, greaterThan(1));
    });

    test('size 6 is the largest supported side', () {
      expect(
        MasyuGenerator.generate(size: 6, seed: 1),
        isA<SdkSuccess<MasyuPuzzle>>(),
      );
    });

    test('every size 4..6 gives a valid, unique puzzle', () {
      for (var n = Masyu.minSize; n <= Masyu.maxSize; n++) {
        for (var seed = 0; seed < 10; seed++) {
          final p =
              (MasyuGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<MasyuPuzzle>)
                  .value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          final chk = _check(n, p.circles, p.solution);
          expect(chk.isSolved, isTrue, reason: 'n=$n s=$seed');
          expect(chk.loopCount, 1);
          for (var i = 0; i < n * n; i++) {
            final kind = p.circles[GridPoint(i % n, i ~/ n)];
            expect(kind, inInclusiveRange(0, 2));
            if (kind != 0) {
              expect(_ruleHolds(n, p.solution, i % n, i ~/ n, kind), isTrue);
            }
          }
          final solved = _solve(n, p.circles, solutions: 2);
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(_sig(n, solved.solutions.single), _sig(n, p.solution));
        }
      }
    });

    test(
      'every kept circle is needed (dropping any one breaks uniqueness)',
      () {
        for (var seed = 0; seed < 6; seed++) {
          final p =
              (MasyuGenerator.generate(size: 5, seed: seed)
                      as SdkSuccess<MasyuPuzzle>)
                  .value;
          for (var i = 0; i < 25; i++) {
            final pt = GridPoint(i % 5, i ~/ 5);
            if (p.circles[pt] == 0) continue;
            final fewer = Grid<int>.generate(
              5,
              5,
              (q) => q == pt ? 0 : p.circles[q],
            );
            expect(
              _solve(5, fewer, solutions: 2).solutions.length,
              2,
              reason: 'seed $seed circle $i is redundant',
            );
          }
        }
      },
    );

    test('the region oracle agrees the 4x4 and 5x5 puzzles are unique', () {
      for (final n in [4, 5]) {
        for (var seed = 0; seed < 8; seed++) {
          final p =
              (MasyuGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<MasyuPuzzle>)
                  .value;
          expect(_oracle(n, p.circles), {_sig(n, p.solution)});
        }
      }
    });
  });
}
