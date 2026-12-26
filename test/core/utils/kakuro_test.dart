import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/kakuro.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

Grid<int> _grid(List<List<int>> rows) => Grid<int>.fromRows(rows);

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

List<List<int>> _bruteForce3x3(
  List<int> rowSums,
  List<int> colSums,
  Grid<int> givens,
) {
  final out = <List<int>>[];
  final g = List<int>.filled(9, 0);
  void dfs(int i) {
    if (i == 9) {
      for (var y = 0; y < 3; y++) {
        if (g[y * 3] + g[y * 3 + 1] + g[y * 3 + 2] != rowSums[y]) return;
      }
      for (var x = 0; x < 3; x++) {
        if (g[x] + g[x + 3] + g[x + 6] != colSums[x]) return;
      }
      out.add(List.of(g));
      return;
    }
    final x = i % 3, y = i ~/ 3;
    final given = givens[GridPoint(x, y)];
    final start = given == 0 ? 1 : given;
    final end = given == 0 ? 9 : given;
    for (var d = start; d <= end; d++) {
      var clash = false;
      for (var k = 0; k < x; k++) {
        if (g[y * 3 + k] == d) clash = true;
      }
      for (var k = 0; k < y; k++) {
        if (g[k * 3 + x] == d) clash = true;
      }
      if (clash) continue;
      g[i] = d;
      dfs(i + 1);
      g[i] = 0;
    }
  }

  dfs(0);
  return out;
}

void main() {
  group('Kakuro.solve validation', () {
    test(
      'rejects bad size, bounds, sum lengths, out-of-range sums, budgets',
      () {
        _invalid(
          Kakuro.solve(
            size: 2,
            rowSums: const [6, 6],
            colSums: const [6, 6],
            givens: Grid.filled(2, 2, 0),
          ),
          'size',
        );
        _invalid(
          Kakuro.solve(
            size: 6,
            rowSums: const [15, 15, 15, 15, 15, 15],
            colSums: const [15, 15, 15, 15, 15, 15],
            givens: Grid.filled(6, 6, 0),
          ),
          'size',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [6, 6],
            colSums: const [6, 6, 6],
            givens: Grid.filled(3, 3, 0),
          ),
          'rowSums',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [6, 6, 6],
            colSums: const [6, 6],
            givens: Grid.filled(3, 3, 0),
          ),
          'colSums',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [5, 10, 12],
            colSums: const [10, 10, 7],
            givens: Grid.filled(3, 3, 0),
          ),
          'sum',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [15, 15, 15],
            colSums: const [25, 10, 10],
            givens: Grid.filled(3, 3, 0),
          ),
          'col sum',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [25, 10, 10],
            colSums: const [15, 15, 15],
            givens: Grid.filled(3, 3, 0),
          ),
          'sum',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [15, 15, 15],
            colSums: const [15, 15, 15],
            givens: Grid.filled(4, 3, 0),
          ),
          '3 x 3',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [15, 15, 15],
            colSums: const [15, 15, 15],
            givens: Grid.filled(3, 3, 10),
          ),
          '0..9',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [15, 15, 15],
            colSums: const [15, 15, 15],
            givens: Grid.filled(3, 3, 0),
            maxSolutions: 0,
          ),
          'maxSolutions',
        );
        _invalid(
          Kakuro.solve(
            size: 3,
            rowSums: const [15, 15, 15],
            colSums: const [15, 15, 15],
            givens: Grid.filled(3, 3, 0),
            maxNodes: 0,
          ),
          'maxNodes',
        );
      },
    );
  });

  group('Kakuro.solve vs brute force', () {
    test('solves unique hand-crafted 3x3 board', () {
      // Board:
      // 1 2 9 -> 12
      // 3 8 4 -> 15
      // 9 5 2 -> 16
      // cols: 13 15 15
      final givens = _grid([
        [1, 0, 0],
        [0, 8, 0],
        [0, 0, 2],
      ]);
      const rs = [12, 15, 16];
      const cs = [13, 15, 15];
      final expected = _bruteForce3x3(rs, cs, givens);
      expect(expected.length, 1);

      final r =
          (Kakuro.solve(
                    size: 3,
                    rowSums: rs,
                    colSums: cs,
                    givens: givens,
                    maxSolutions: 10,
                  )
                  as SdkSuccess<KakuroSolveResult>)
              .value;
      expect(r.complete, isTrue);
      expect(r.solutions.length, 1);
      final sol = r.solutions.single;
      expect([
        for (var i = 0; i < 9; i++) sol[GridPoint(i % 3, i ~/ 3)],
      ], expected.single);
    });

    test(
      'matches brute force across random 3x3 boards with/without givens',
      () {
        final rng = Random(9);
        for (var t = 0; t < 15; t++) {
          final rs = [for (var i = 0; i < 3; i++) 6 + rng.nextInt(19)];
          final cs = [for (var i = 0; i < 3; i++) 6 + rng.nextInt(19)];
          final givens = Grid<int>.generate(
            3,
            3,
            (_) => rng.nextInt(5) == 0 ? 1 + rng.nextInt(9) : 0,
          );
          final expected = _bruteForce3x3(rs, cs, givens);
          final r =
              (Kakuro.solve(
                        size: 3,
                        rowSums: rs,
                        colSums: cs,
                        givens: givens,
                        maxSolutions: 100,
                      )
                      as SdkSuccess<KakuroSolveResult>)
                  .value;
          expect(r.complete, isTrue);
          expect(r.solutions.length, min(expected.length, 100));
        }
      },
    );

    test('detects conflicting givens and stops cleanly on maxNodes budget', () {
      final bad = _grid([
        [5, 5, 0],
        [0, 0, 0],
        [0, 0, 0],
      ]);
      final r =
          (Kakuro.solve(
                    size: 3,
                    rowSums: const [15, 15, 15],
                    colSums: const [15, 15, 15],
                    givens: bad,
                  )
                  as SdkSuccess<KakuroSolveResult>)
              .value;
      expect(r.complete, isTrue);
      expect(r.solutions, isEmpty);

      final budgeted =
          (Kakuro.solve(
                    size: 5,
                    rowSums: const [25, 25, 25, 25, 25],
                    colSums: const [25, 25, 25, 25, 25],
                    givens: Grid.filled(5, 5, 0),
                    maxSolutions: 10,
                    maxNodes: 3,
                  )
                  as SdkSuccess<KakuroSolveResult>)
              .value;
      expect(budgeted.complete, isFalse);
    });
  });

  group('Kakuro.check', () {
    test('flags row/col duplicates, wrong sums, given changes, and solved', () {
      final givens = _grid([
        [1, 0, 0],
        [0, 8, 0],
        [0, 0, 2],
      ]);
      const rs = [12, 15, 16];
      const cs = [13, 15, 15];

      // Duplicate in column (1 at (0,0) and (0,1)), wrong row sum for row 0
      // and row 1, changed given at (0,1) doesn't apply but (0,0) matches.
      final partial = _grid([
        [1, 2, 3],
        [1, 8, 4],
        [9, 0, 2],
      ]);
      final c1 =
          (Kakuro.check(
                    size: 3,
                    rowSums: rs,
                    colSums: cs,
                    givens: givens,
                    board: partial,
                  )
                  as SdkSuccess<KakuroCheck>)
              .value;
      expect(c1.isFilled, isFalse);
      expect(c1.isSolved, isFalse);
      expect(
        c1.conflicts,
        containsAll([const GridPoint(0, 0), const GridPoint(0, 1)]),
      );
      expect(c1.wrongRows, [0, 1]);
      expect(c1.wrongCols, [0, 2]);
      expect(c1.givenMismatches, isEmpty);

      // Row duplicate check: (0,0) and (2,0) both 1.
      final rowDup = _grid([
        [1, 9, 1],
        [3, 8, 4],
        [9, 5, 2],
      ]);
      final cRowDup =
          (Kakuro.check(
                    size: 3,
                    rowSums: rs,
                    colSums: cs,
                    givens: givens,
                    board: rowDup,
                  )
                  as SdkSuccess<KakuroCheck>)
              .value;
      expect(
        cRowDup.conflicts,
        containsAll([const GridPoint(0, 0), const GridPoint(2, 0)]),
      );
      expect(cRowDup.isSolved, isFalse);

      // Valid Latin sums except changed given at (0,0) must not solve.
      final wrongGiven = _grid([
        [2, 1, 9],
        [3, 8, 4],
        [8, 6, 2],
      ]);
      final cWrongGiven =
          (Kakuro.check(
                    size: 3,
                    rowSums: rs,
                    colSums: cs,
                    givens: givens,
                    board: wrongGiven,
                  )
                  as SdkSuccess<KakuroCheck>)
              .value;
      expect(cWrongGiven.isFilled, isTrue);
      expect(cWrongGiven.wrongRows, isEmpty);
      expect(cWrongGiven.wrongCols, isEmpty);
      expect(cWrongGiven.givenMismatches, [const GridPoint(0, 0)]);
      expect(cWrongGiven.isSolved, isFalse);

      final solved = _grid([
        [1, 2, 9],
        [3, 8, 4],
        [9, 5, 2],
      ]);
      final cOk =
          (Kakuro.check(
                    size: 3,
                    rowSums: rs,
                    colSums: cs,
                    givens: givens,
                    board: solved,
                  )
                  as SdkSuccess<KakuroCheck>)
              .value;
      expect(cOk.isFilled, isTrue);
      expect(cOk.conflicts, isEmpty);
      expect(cOk.wrongRows, isEmpty);
      expect(cOk.wrongCols, isEmpty);
      expect(cOk.givenMismatches, isEmpty);
      expect(cOk.isSolved, isTrue);
    });
  });

  test(
    'solver completions match independent enumeration for consistent sums',
    () {
      for (var seed = 0; seed < 10; seed++) {
        final p = KakuroGenerator.generate(size: 3, seed: seed).value!;
        final expected = _bruteForce3x3(p.rowSums, p.colSums, p.givens);
        final solved = Kakuro.solve(
          size: 3,
          rowSums: p.rowSums,
          colSums: p.colSums,
          givens: p.givens,
        ).value!;
        expect(solved.complete, isTrue);
        expect(solved.solutions.length, expected.length);
        expect([
          for (var i = 0; i < 9; i++)
            solved.solutions.single[GridPoint(i % 3, i ~/ 3)],
        ], expected.single);
      }
      final empty = Grid.filled(3, 3, 0);
      final expected = _bruteForce3x3([6, 6, 6], [6, 6, 6], empty);
      final solved = Kakuro.solve(
        size: 3,
        rowSums: [6, 6, 6],
        colSums: [6, 6, 6],
        givens: empty,
        maxSolutions: 100,
      ).value!;
      expect(expected.length, 12);
      expect(solved.solutions.length, 12);
      expect(solved.complete, isTrue);
    },
  );

  group('KakuroGenerator', () {
    test('validates arguments and never throws', () {
      _invalid(KakuroGenerator.generate(size: 2, seed: 1), 'size');
      _invalid(KakuroGenerator.generate(size: 6, seed: 1), 'size');
      _invalid(
        KakuroGenerator.generate(size: 3, seed: 1, maxAttempts: 0),
        'maxAttempts',
      );
      _invalid(
        KakuroGenerator.generate(size: 3, seed: 1, maxNodesPerCheck: 0),
        'maxNodesPerCheck',
      );
    });

    test('same seed gives identical puzzle with proven unique solution', () {
      for (final n in [3, 4, 5]) {
        final a =
            (KakuroGenerator.generate(size: n, seed: 77)
                    as SdkSuccess<KakuroPuzzle>)
                .value;
        final b =
            (KakuroGenerator.generate(size: n, seed: 77)
                    as SdkSuccess<KakuroPuzzle>)
                .value;
        expect(a.rowSums, b.rowSums);
        expect(a.colSums, b.colSums);
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final p = GridPoint(x, y);
            expect(a.givens[p], b.givens[p]);
            expect(a.solution[p], b.solution[p]);
          }
        }
        final solved =
            (Kakuro.solve(
                      size: n,
                      rowSums: a.rowSums,
                      colSums: a.colSums,
                      givens: a.givens,
                      maxSolutions: 2,
                    )
                    as SdkSuccess<KakuroSolveResult>)
                .value;
        expect(solved.complete, isTrue);
        expect(solved.solutions.length, 1);
        for (var y = 0; y < n; y++) {
          for (var x = 0; x < n; x++) {
            final p = GridPoint(x, y);
            expect(solved.solutions.single[p], a.solution[p]);
          }
        }
        if (n == 3) {
          expect(_bruteForce3x3(a.rowSums, a.colSums, a.givens).length, 1);
        }
      }
    });

    test('different seeds produce different puzzles', () {
      final p1 =
          (KakuroGenerator.generate(size: 4, seed: 10)
                  as SdkSuccess<KakuroPuzzle>)
              .value;
      final p2 =
          (KakuroGenerator.generate(size: 4, seed: 20)
                  as SdkSuccess<KakuroPuzzle>)
              .value;
      expect(p1.rowSums, isNot(p2.rowSums));
    });
  });
}
