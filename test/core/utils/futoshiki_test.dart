import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/futoshiki.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<int> _grid(List<String> rows) => Grid<int>.generate(
  rows.first.length,
  rows.length,
  (p) => int.parse(rows[p.y][p.x]),
);

List<String> _rows(Grid<int> g) => [
  for (var y = 0; y < g.height; y++)
    [for (var x = 0; x < g.width; x++) g[GridPoint(x, y)]].join(),
];

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

List<List<int>> _latinSquares(int n) {
  final out = <List<int>>[];
  final g = List<int>.filled(n * n, 0);
  void go(int i) {
    if (i == n * n) {
      out.add(List.of(g));
      return;
    }
    final x = i % n, y = i ~/ n;
    for (var d = 1; d <= n; d++) {
      var clash = false;
      for (var k = 0; k < x && !clash; k++) {
        clash = g[y * n + k] == d;
      }
      for (var k = 0; k < y && !clash; k++) {
        clash = g[k * n + x] == d;
      }
      if (clash) continue;
      g[i] = d;
      go(i + 1);
      g[i] = 0;
    }
  }

  go(0);
  return out;
}

final _squares = {3: _latinSquares(3), 4: _latinSquares(4)};

List<List<int>> _bruteForce(
  int n,
  Grid<int> givens,
  List<FutoshikiConstraint> constraints,
) => [
  for (final sq in _squares[n]!)
    if (() {
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          final g = givens[GridPoint(x, y)];
          if (g != 0 && sq[y * n + x] != g) return false;
        }
      }
      for (final c in constraints) {
        if (sq[c.greater.y * n + c.greater.x] <=
            sq[c.lesser.y * n + c.lesser.x]) {
          return false;
        }
      }
      return true;
    }())
      sq,
];

void main() {
  group('Futoshiki.solve validation', () {
    test('rejects bad size, bounds, non-adjacent, contradictory, budgets', () {
      _invalid(
        Futoshiki.solve(
          size: 2,
          givens: Grid.filled(2, 2, 0),
          constraints: const [],
        ),
        'size',
      );
      _invalid(
        Futoshiki.solve(
          size: 7,
          givens: Grid.filled(7, 7, 0),
          constraints: const [],
        ),
        'size',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(3, 4, 0),
          constraints: const [],
        ),
        '4 x 4',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 5),
          constraints: const [],
        ),
        '0..4',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [
            FutoshikiConstraint(GridPoint(0, 0), GridPoint(2, 0)),
          ],
        ),
        'adjacent',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [
            FutoshikiConstraint(GridPoint(0, 0), GridPoint(1, 1)),
          ],
        ),
        'adjacent',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [
            FutoshikiConstraint(GridPoint(0, 0), GridPoint(1, 0)),
            FutoshikiConstraint(GridPoint(0, 0), GridPoint(1, 0)),
          ],
        ),
        'duplicate',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [
            FutoshikiConstraint(GridPoint(0, 0), GridPoint(1, 0)),
            FutoshikiConstraint(GridPoint(1, 0), GridPoint(0, 0)),
          ],
        ),
        'contradictory',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [
            FutoshikiConstraint(GridPoint(-1, 0), GridPoint(0, 0)),
          ],
        ),
        'outside',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [],
          maxSolutions: 0,
        ),
        'maxSolutions',
      );
      _invalid(
        Futoshiki.solve(
          size: 4,
          givens: Grid.filled(4, 4, 0),
          constraints: const [],
          maxNodes: 0,
        ),
        'maxNodes',
      );
    });
  });

  group('Futoshiki.solve accuracy vs brute force', () {
    test('solves hand-crafted 4x4 with unique solution', () {
      // Unique 4x4:
      // 1 2 3 4
      // 2 1 4 3
      // 3 4 1 2
      // 4 3 2 1
      final givens = _grid(['0004', '0000', '0010', '4000']);
      const constraints = [
        FutoshikiConstraint(GridPoint(1, 0), GridPoint(0, 0)), // 2 > 1
        FutoshikiConstraint(GridPoint(2, 0), GridPoint(1, 0)), // 3 > 2
        FutoshikiConstraint(GridPoint(0, 1), GridPoint(1, 1)), // 2 > 1
        FutoshikiConstraint(GridPoint(2, 1), GridPoint(3, 1)), // 4 > 3
        FutoshikiConstraint(GridPoint(1, 2), GridPoint(0, 2)), // 4 > 3
        FutoshikiConstraint(GridPoint(0, 2), GridPoint(0, 1)), // 3 > 2
        FutoshikiConstraint(GridPoint(2, 3), GridPoint(3, 3)), // 2 > 1
      ];
      final expected = _bruteForce(4, givens, constraints);
      final r = Futoshiki.solve(
        size: 4,
        givens: givens,
        constraints: constraints,
        maxSolutions: 10,
      );
      expect(r, isA<SdkSuccess<FutoshikiSolveResult>>());
      final res = (r as SdkSuccess<FutoshikiSolveResult>).value;
      expect(res.complete, isTrue);
      expect(res.solutions.length, expected.length);
      expect(expected.length, 1);
      expect(_rows(res.solutions.single), ['1234', '2143', '3412', '4321']);
    });

    test('matches brute force on random 3x3 and 4x4 constraint boards', () {
      final rng = Random(42);
      for (final n in [3, 4]) {
        for (var t = 0; t < 20; t++) {
          final sq = _squares[n]![rng.nextInt(_squares[n]!.length)];
          final givens = Grid<int>.generate(
            n,
            n,
            (p) => rng.nextInt(5) == 0 ? sq[p.y * n + p.x] : 0,
          );
          final cs = <FutoshikiConstraint>[];
          for (var y = 0; y < n; y++) {
            for (var x = 0; x < n; x++) {
              if (x + 1 < n && rng.nextInt(3) == 0) {
                final a = GridPoint(x, y), b = GridPoint(x + 1, y);
                cs.add(
                  sq[y * n + x] > sq[y * n + x + 1]
                      ? FutoshikiConstraint(a, b)
                      : FutoshikiConstraint(b, a),
                );
              }
              if (y + 1 < n && rng.nextInt(3) == 0) {
                final a = GridPoint(x, y), b = GridPoint(x, y + 1);
                cs.add(
                  sq[y * n + x] > sq[(y + 1) * n + x]
                      ? FutoshikiConstraint(a, b)
                      : FutoshikiConstraint(b, a),
                );
              }
            }
          }
          final expected = _bruteForce(n, givens, cs);
          final r =
              Futoshiki.solve(
                    size: n,
                    givens: givens,
                    constraints: cs,
                    maxSolutions: 100,
                  )
                  as SdkSuccess<FutoshikiSolveResult>;
          expect(r.value.complete, isTrue);
          expect(r.value.solutions.length, min(expected.length, 100));
        }
      }
    });

    test('detects unsolvable board when givens violate inequality', () {
      final givens = _grid(['4300', '0000', '0000', '0000']);
      const cs = [
        FutoshikiConstraint(
          GridPoint(1, 0),
          GridPoint(0, 0),
        ), // 3 > 4 impossible
      ];
      final r =
          Futoshiki.solve(size: 4, givens: givens, constraints: cs)
              as SdkSuccess<FutoshikiSolveResult>;
      expect(r.value.complete, isTrue);
      expect(r.value.solutions, isEmpty);
    });

    test('stops cleanly on maxNodes budget', () {
      final r =
          Futoshiki.solve(
                size: 6,
                givens: Grid.filled(6, 6, 0),
                constraints: const [],
                maxSolutions: 10,
                maxNodes: 5,
              )
              as SdkSuccess<FutoshikiSolveResult>;
      expect(r.value.complete, isFalse);
    });
  });

  group('Futoshiki.check', () {
    test('flags conflicts, broken constraints, given mismatches and solved', () {
      final givens = _grid(['1000', '0000', '0000', '0000']);
      const cs = [FutoshikiConstraint(GridPoint(1, 0), GridPoint(0, 0))];
      final partial = _grid(['2100', '0000', '0000', '0000']);
      final check =
          (Futoshiki.check(
                    size: 4,
                    givens: givens,
                    constraints: cs,
                    board: partial,
                  )
                  as SdkSuccess<FutoshikiCheck>)
              .value;
      expect(check.isFilled, isFalse);
      expect(check.isSolved, isFalse);
      expect(check.givenMismatches, [const GridPoint(0, 0)]);
      expect(check.brokenConstraints, [0]); // 1 > 2 broken
      expect(check.conflicts, isEmpty);

      final dup = _grid(['1123', '2341', '3412', '4234']);
      final dupCheck =
          (Futoshiki.check(
                    size: 4,
                    givens: givens,
                    constraints: const [],
                    board: dup,
                  )
                  as SdkSuccess<FutoshikiCheck>)
              .value;
      expect(dupCheck.conflicts, isNotEmpty);
      expect(dupCheck.isSolved, isFalse);

      final colDup = _grid(['1234', '1342', '2413', '3124']);
      final colCheck =
          (Futoshiki.check(
                    size: 4,
                    givens: Grid.filled(4, 4, 0),
                    constraints: const [
                      FutoshikiConstraint(
                        GridPoint(0, 0),
                        GridPoint(0, 1),
                      ), // 1 > 1 equal
                    ],
                    board: colDup,
                  )
                  as SdkSuccess<FutoshikiCheck>)
              .value;
      expect(
        colCheck.conflicts,
        containsAll([const GridPoint(0, 0), const GridPoint(0, 1)]),
      );
      expect(colCheck.brokenConstraints, [0]);
      expect(colCheck.isSolved, isFalse);

      // Valid Latin square & constraints, but changes a given clue: must not solve.
      final wrongGiven = _grid(['2143', '1234', '3412', '4321']);
      final wrongGivenCheck =
          (Futoshiki.check(
                    size: 4,
                    givens: givens,
                    constraints: const [
                      FutoshikiConstraint(GridPoint(0, 0), GridPoint(1, 0)),
                    ],
                    board: wrongGiven,
                  )
                  as SdkSuccess<FutoshikiCheck>)
              .value;
      expect(wrongGivenCheck.isFilled, isTrue);
      expect(wrongGivenCheck.conflicts, isEmpty);
      expect(wrongGivenCheck.brokenConstraints, isEmpty);
      expect(wrongGivenCheck.givenMismatches, [const GridPoint(0, 0)]);
      expect(wrongGivenCheck.isSolved, isFalse);

      final solved = _grid(['1234', '2143', '3412', '4321']);
      final ok =
          (Futoshiki.check(
                    size: 4,
                    givens: givens,
                    constraints: cs,
                    board: solved,
                  )
                  as SdkSuccess<FutoshikiCheck>)
              .value;
      expect(ok.isFilled, isTrue);
      expect(ok.conflicts, isEmpty);
      expect(ok.brokenConstraints, isEmpty);
      expect(ok.givenMismatches, isEmpty);
      expect(ok.isSolved, isTrue);
    });
  });

  group('FutoshikiGenerator', () {
    test('validates arguments and never throws', () {
      _invalid(FutoshikiGenerator.generate(size: 2, seed: 1), 'size');
      _invalid(FutoshikiGenerator.generate(size: 7, seed: 1), 'size');
      _invalid(
        FutoshikiGenerator.generate(size: 4, seed: 1, maxAttempts: 0),
        'maxAttempts',
      );
      _invalid(
        FutoshikiGenerator.generate(size: 4, seed: 1, maxNodesPerCheck: 0),
        'maxNodesPerCheck',
      );
    });

    test('same seed gives identical puzzle with proven unique solution', () {
      for (final n in [3, 4, 5]) {
        final a =
            (FutoshikiGenerator.generate(size: n, seed: 2026)
                    as SdkSuccess<FutoshikiPuzzle>)
                .value;
        final b =
            (FutoshikiGenerator.generate(size: n, seed: 2026)
                    as SdkSuccess<FutoshikiPuzzle>)
                .value;
        expect(_rows(a.givens), _rows(b.givens));
        expect(_rows(a.solution), _rows(b.solution));
        expect(a.constraints.length, b.constraints.length);
        for (var i = 0; i < a.constraints.length; i++) {
          expect(a.constraints[i], b.constraints[i]);
        }

        final solved =
            (Futoshiki.solve(
                      size: n,
                      givens: a.givens,
                      constraints: a.constraints,
                      maxSolutions: 2,
                    )
                    as SdkSuccess<FutoshikiSolveResult>)
                .value;
        expect(solved.complete, isTrue);
        expect(solved.solutions.length, 1);
        expect(_rows(solved.solutions.single), _rows(a.solution));

        if (n <= 4) {
          final bf = _bruteForce(n, a.givens, a.constraints);
          expect(bf.length, 1);
        }
      }
    });

    test('different seeds produce different puzzles and size 6 works', () {
      final p1 =
          (FutoshikiGenerator.generate(size: 4, seed: 1)
                  as SdkSuccess<FutoshikiPuzzle>)
              .value;
      final p2 =
          (FutoshikiGenerator.generate(size: 4, seed: 2)
                  as SdkSuccess<FutoshikiPuzzle>)
              .value;
      expect(_rows(p1.solution), isNot(_rows(p2.solution)));

      final p6 =
          (FutoshikiGenerator.generate(size: 6, seed: 11)
                  as SdkSuccess<FutoshikiPuzzle>)
              .value;
      final s6 =
          (Futoshiki.solve(
                    size: 6,
                    givens: p6.givens,
                    constraints: p6.constraints,
                    maxSolutions: 2,
                  )
                  as SdkSuccess<FutoshikiSolveResult>)
              .value;
      expect(s6.complete, isTrue);
      expect(s6.solutions.length, 1);
    });
  });
}
