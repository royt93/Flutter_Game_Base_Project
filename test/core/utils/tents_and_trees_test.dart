import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/tents_and_trees.dart';

Grid<bool> _cells(int n, Set<(int, int)> at) =>
    Grid<bool>.generate(n, n, (p) => at.contains((p.x, p.y)));

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

String _sig(int n, Grid<bool> g) => [
  for (var i = 0; i < n * n; i++)
    if (g[GridPoint(i % n, i ~/ n)]) i,
].join(',');

/// Rules written separately from the library: pairing by trying every
/// permutation, everything else by plain loops.
bool _valid(
  int n,
  Grid<bool> trees,
  List<int> rows,
  List<int> cols,
  List<int> tents,
) {
  for (var a = 0; a < tents.length; a++) {
    for (var b = a + 1; b < tents.length; b++) {
      final dx = (tents[a] % n - tents[b] % n).abs();
      final dy = (tents[a] ~/ n - tents[b] ~/ n).abs();
      if (dx <= 1 && dy <= 1) return false;
    }
  }
  for (var k = 0; k < n; k++) {
    if (tents.where((t) => t ~/ n == k).length != rows[k]) return false;
    if (tents.where((t) => t % n == k).length != cols[k]) return false;
  }
  final treeCells = [
    for (var i = 0; i < n * n; i++)
      if (trees[GridPoint(i % n, i ~/ n)]) i,
  ];
  if (treeCells.length != tents.length) return false;
  bool beside(int t, int r) =>
      (t % n - r % n).abs() + (t ~/ n - r ~/ n).abs() == 1;
  bool pair(int i, Set<int> used) {
    if (i == tents.length) return true;
    for (final r in treeCells) {
      if (used.contains(r) || !beside(tents[i], r)) continue;
      used.add(r);
      if (pair(i + 1, used)) return true;
      used.remove(r);
    }
    return false;
  }

  return pair(0, <int>{});
}

/// Every valid placement, found by choosing which free cells hold the tents.
Set<String> _oracle(int n, Grid<bool> trees, List<int> rows, List<int> cols) {
  final free = [
    for (var i = 0; i < n * n; i++)
      if (!trees[GridPoint(i % n, i ~/ n)]) i,
  ];
  final k = rows.fold<int>(0, (a, b) => a + b);
  final out = <String>{};
  final chosen = <int>[];
  void pick(int from) {
    if (chosen.length == k) {
      if (_valid(n, trees, rows, cols, chosen)) out.add(chosen.join(','));
      return;
    }
    for (var i = from; i <= free.length - (k - chosen.length); i++) {
      chosen.add(free[i]);
      pick(i + 1);
      chosen.removeLast();
    }
  }

  pick(0);
  return out;
}

TentsAndTreesSolveResult _solve(
  int n,
  Grid<bool> trees,
  List<int> rows,
  List<int> cols, {
  int solutions = 100,
}) =>
    (TentsAndTrees.solve(
              size: n,
              trees: trees,
              rowCounts: rows,
              columnCounts: cols,
              maxSolutions: solutions,
              maxNodes: 10000000,
            )
            as SdkSuccess<TentsAndTreesSolveResult>)
        .value;

TentsAndTreesCheck _check(
  int n,
  Grid<bool> trees,
  List<int> rows,
  List<int> cols,
  Grid<bool> tents,
) =>
    (TentsAndTrees.check(
              size: n,
              trees: trees,
              rowCounts: rows,
              columnCounts: cols,
              tents: tents,
            )
            as SdkSuccess<TentsAndTreesCheck>)
        .value;

/// A random planted board: [k] tents that do not touch, each with a tree on a
/// free side-adjacent cell; the counts come from the tents.
(Grid<bool>, List<int>, List<int>)? _planted(Random rng, int n, int k) {
  final tents = <int>[];
  final treeCells = <int>{};
  for (var tries = 0; tries < 80 && tents.length < k; tries++) {
    final c = rng.nextInt(n * n);
    if (treeCells.contains(c) || tents.contains(c)) continue;
    if (tents.any(
      (t) => (t % n - c % n).abs() <= 1 && (t ~/ n - c ~/ n).abs() <= 1,
    )) {
      continue;
    }
    final homes = [
      for (final j in [
        if (c % n > 0) c - 1,
        if (c % n < n - 1) c + 1,
        if (c ~/ n > 0) c - n,
        if (c ~/ n < n - 1) c + n,
      ])
        if (!tents.contains(j) && !treeCells.contains(j)) j,
    ];
    if (homes.isEmpty) continue;
    tents.add(c);
    treeCells.add(homes[rng.nextInt(homes.length)]);
  }
  if (tents.length < 2) return null;
  return (
    Grid<bool>.generate(n, n, (p) => treeCells.contains(p.y * n + p.x)),
    [for (var q = 0; q < n; q++) tents.where((c) => c ~/ n == q).length],
    [for (var q = 0; q < n; q++) tents.where((c) => c % n == q).length],
  );
}

void main() {
  // 4 x 4, trees at (0,0) and (2,2); tents at (0,1) and (3,2).
  final trees = _cells(4, {(0, 0), (2, 2)});
  final rows = [0, 1, 1, 0];
  final cols = [1, 0, 0, 1];
  final good = _cells(4, {(0, 1), (3, 2)});

  group('TentsAndTrees.solve', () {
    test('rejects bad input without throwing', () {
      _invalid(
        TentsAndTrees.solve(
          size: 3,
          trees: trees,
          rowCounts: rows,
          columnCounts: cols,
        ),
        'board size',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 8,
          trees: trees,
          rowCounts: rows,
          columnCounts: cols,
        ),
        'board size',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 5,
          trees: trees,
          rowCounts: rows,
          columnCounts: cols,
        ),
        '5 x 5',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: [0, 1, 0],
          columnCounts: cols,
        ),
        '4 entries',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: rows,
          columnCounts: [1, 0, 0],
        ),
        '4 entries',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: [-1, 2, 0, 1],
          columnCounts: cols,
        ),
        'be 0..4',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: [0, 1, 0, 5],
          columnCounts: cols,
        ),
        'be 0..4',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: rows,
          columnCounts: [1, 0, 0, 5],
        ),
        'be 0..4',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: [0, 1, 0, 0],
          columnCounts: cols,
        ),
        'add up',
      );
      _invalid(
        TentsAndTrees.solve(
          size: 4,
          trees: trees,
          rowCounts: rows,
          columnCounts: [1, 0, 0, 0],
        ),
        'add up',
      );
      for (final (s, nodes) in [(0, 1), (101, 1), (1, 0), (1, 10000001)]) {
        _invalid(
          TentsAndTrees.solve(
            size: 4,
            trees: trees,
            rowCounts: rows,
            columnCounts: cols,
            maxSolutions: s,
            maxNodes: nodes,
          ),
        );
      }
    });

    test('finds the hand-made placement and agrees with the oracle', () {
      expect(_valid(4, trees, rows, cols, [4, 11]), isTrue);
      final got = _solve(4, trees, rows, cols);
      expect(got.complete, isTrue);
      final sigs = got.solutions.map((g) => _sig(4, g)).toSet();
      expect(sigs, _oracle(4, trees, rows, cols));
      expect(sigs, contains(_sig(4, good)));
    });

    test('matches the oracle on random boards from planted tents', () {
      final rng = Random(8);
      var checked = 0;
      for (var round = 0; round < 40 && checked < 14; round++) {
        final n = round.isEven ? 4 : 5;
        final board = _planted(rng, n, n == 4 ? 3 : 5);
        if (board == null) continue;
        final (t, r, c) = board;
        final want = _oracle(n, t, r, c);
        final got = _solve(n, t, r, c);
        expect(got.complete, isTrue);
        final sigs = got.solutions.map((g) => _sig(n, g)).toSet();
        expect(sigs.length, got.solutions.length);
        expect(sigs, want, reason: 'n=$n rows=$r cols=$c');
        checked++;
      }
      expect(checked, greaterThan(8));
    });

    test('counts that cannot be met have no solution', () {
      // One tree at a corner can only have a tent beside it.
      final t = _cells(4, {(0, 0)});
      final got = _solve(4, t, [0, 0, 0, 1], [1, 0, 0, 0]);
      expect(got.complete, isTrue);
      expect(got.solutions, isEmpty);
    });

    test(
      'tents touching at a corner are never a solution (both diagonals)',
      () {
        // The only placements that meet the counts and pair with the trees have
        // the two tents touching at a corner.
        final down = _solve(
          4,
          _cells(4, {(0, 1), (3, 2)}),
          [0, 1, 1, 0],
          [0, 1, 1, 0],
        );
        expect(down.complete, isTrue);
        expect(down.solutions, isEmpty);
        final up = _solve(
          4,
          _cells(4, {(3, 1), (0, 2)}),
          [0, 1, 1, 0],
          [0, 1, 1, 0],
        );
        expect(up.complete, isTrue);
        expect(up.solutions, isEmpty);
      },
    );

    test('a tent may sit beside two trees when the pairing still works', () {
      final t = _cells(4, {(0, 0), (2, 0)});
      final want = _oracle(4, t, [0, 2, 0, 0], [1, 0, 1, 0]);
      final got = _solve(4, t, [0, 2, 0, 0], [1, 0, 1, 0]);
      expect(got.solutions.map((g) => _sig(4, g)).toSet(), want);
    });

    test('maxSolutions caps the result exactly', () {
      final rng = Random(2);
      for (var round = 0; round < 600; round++) {
        final board = _planted(rng, 5, 4);
        if (board == null) continue;
        final (t, r, c) = board;
        final all = _oracle(5, t, r, c);
        if (all.length < 2) continue;
        for (final cap in [1, 2]) {
          expect(_solve(5, t, r, c, solutions: cap).solutions.length, cap);
        }
        expect(_solve(5, t, r, c).solutions.length, all.length);
        return;
      }
      fail('no board with several placements was found');
    });

    test('a tiny node budget reports an incomplete search', () {
      final got =
          (TentsAndTrees.solve(
                    size: 4,
                    trees: trees,
                    rowCounts: rows,
                    columnCounts: cols,
                    maxNodes: 1,
                  )
                  as SdkSuccess<TentsAndTreesSolveResult>)
              .value;
      expect(got.complete, isFalse);
    });
  });

  group('TentsAndTrees.check', () {
    test('a correct placement is solved', () {
      final r = _check(4, trees, rows, cols, good);
      expect(r.isSolved, isTrue);
      expect(r.touching, isEmpty);
      expect(r.wrongRows, isEmpty);
      expect(r.wrongColumns, isEmpty);
      expect(r.unmatchedTrees, isEmpty);
      expect(r.unmatchedTents, isEmpty);
    });

    test('an empty board leaves rows, columns and trees wrong', () {
      final r = _check(4, trees, rows, cols, _cells(4, {}));
      expect(r.isSolved, isFalse);
      expect(r.wrongRows, [1, 2]);
      expect(r.wrongColumns, [0, 3]);
      expect(r.unmatchedTrees, [const GridPoint(0, 0), const GridPoint(2, 2)]);
      expect(r.unmatchedTents, isEmpty);
    });

    test('tents touching at a side or a corner are both flagged', () {
      final r = _check(4, trees, rows, cols, _cells(4, {(0, 1), (1, 2)}));
      expect(r.touching, [const GridPoint(0, 1), const GridPoint(1, 2)]);
      final side = _check(4, trees, rows, cols, _cells(4, {(0, 1), (1, 1)}));
      expect(side.touching, [const GridPoint(0, 1), const GridPoint(1, 1)]);
    });

    test('isSolved needs the no-touching rule on its own', () {
      // Tents (1,1) and (2,2) each have their own tree and the counts match,
      // but the tents touch at a corner.
      final t = _cells(4, {(0, 1), (3, 2)});
      final r = _check(
        4,
        t,
        [0, 1, 1, 0],
        [0, 1, 1, 0],
        _cells(4, {(1, 1), (2, 2)}),
      );
      expect(r.wrongRows, isEmpty);
      expect(r.wrongColumns, isEmpty);
      expect(r.unmatchedTrees, isEmpty);
      expect(r.unmatchedTents, isEmpty);
      expect(r.touching.length, 2);
      expect(r.isSolved, isFalse);
    });

    test('a tent with no tree beside it is unmatched', () {
      final r = _check(4, trees, rows, cols, _cells(4, {(0, 1), (3, 3)}));
      expect(r.unmatchedTents, [const GridPoint(3, 3)]);
      expect(r.unmatchedTrees, [const GridPoint(2, 2)]);
      expect(r.isSolved, isFalse);
    });

    test('one tent beside two trees pairs with only one of them', () {
      final two = _cells(4, {(0, 0), (2, 0)});
      final r = _check(
        4,
        two,
        [1, 1, 0, 0],
        [0, 1, 0, 1],
        _cells(4, {(1, 0), (3, 1)}),
      );
      expect(r.unmatchedTrees.length, 1);
      expect(r.unmatchedTents.length, 1);
    });

    test('augmenting paths re-pair a tent to leave no tree unmatched', () {
      // Tent (0,0) touches both trees and is tried first, taking (1,0); the
      // tent at (2,0) can only use (1,0), so the first must move to (0,1).
      final t = _cells(4, {(0, 1), (1, 0)});
      final tents = _cells(4, {(0, 0), (2, 0)});
      final r = _check(4, t, [2, 0, 0, 0], [1, 0, 1, 0], tents);
      expect(r.unmatchedTrees, isEmpty);
      expect(r.unmatchedTents, isEmpty);
      expect(r.touching, isEmpty);
    });

    test('rejects a tent on a tree, bad sizes and bad counts', () {
      _invalid(
        TentsAndTrees.check(
          size: 4,
          trees: trees,
          rowCounts: rows,
          columnCounts: cols,
          tents: _cells(4, {(0, 0)}),
        ),
        'tree',
      );
      _invalid(
        TentsAndTrees.check(
          size: 4,
          trees: trees,
          rowCounts: rows,
          columnCounts: cols,
          tents: Grid<bool>.filled(5, 5, false),
        ),
        '4 x 4',
      );
      _invalid(
        TentsAndTrees.check(
          size: 4,
          trees: trees,
          rowCounts: [9, 9, 9, 9],
          columnCounts: cols,
          tents: good,
        ),
        'be 0..4',
      );
    });
  });

  group('TentsAndTreesGenerator', () {
    test('rejects bad input', () {
      _invalid(TentsAndTreesGenerator.generate(size: 3, seed: 1), 'board size');
      _invalid(TentsAndTreesGenerator.generate(size: 8, seed: 1), 'board size');
      _invalid(
        TentsAndTreesGenerator.generate(size: 5, seed: 1, maxAttempts: 0),
      );
      _invalid(
        TentsAndTreesGenerator.generate(size: 5, seed: 1, maxAttempts: 1001),
      );
      _invalid(
        TentsAndTreesGenerator.generate(size: 5, seed: 1, maxNodesPerCheck: 0),
      );
      _invalid(
        TentsAndTreesGenerator.generate(
          size: 5,
          seed: 1,
          maxNodesPerCheck: 10000001,
        ),
      );
    });

    test('a starved search budget fails as retryable, never throws', () {
      final r = TentsAndTreesGenerator.generate(
        size: 6,
        seed: 3,
        maxAttempts: 3,
        maxNodesPerCheck: 1,
      );
      expect(r, isA<SdkFailure<TentsAndTreesPuzzle>>());
      final f = r as SdkFailure<TentsAndTreesPuzzle>;
      expect(f.kind, SdkErrorKind.unknown);
      expect(f.retryable, isTrue);
    });

    test('same seed gives the same puzzle, other seeds differ', () {
      TentsAndTreesPuzzle make(int s) =>
          (TentsAndTreesGenerator.generate(size: 5, seed: s)
                  as SdkSuccess<TentsAndTreesPuzzle>)
              .value;
      String key(TentsAndTreesPuzzle p) =>
          '${_sig(5, p.solution)}|${_sig(5, p.trees)}|${p.rowCounts}|${p.columnCounts}';
      expect(key(make(11)), key(make(11)));
      expect({for (var s = 0; s < 8; s++) key(make(s))}.length, greaterThan(1));
    });

    test('size 7 is the largest supported side', () {
      expect(
        TentsAndTreesGenerator.generate(size: 7, seed: 1),
        isA<SdkSuccess<TentsAndTreesPuzzle>>(),
      );
    });

    test('every size 4..7 gives a valid, unique puzzle', () {
      for (var n = TentsAndTrees.minSize; n <= TentsAndTrees.maxSize; n++) {
        for (var seed = 0; seed < 10; seed++) {
          final p =
              (TentsAndTreesGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<TentsAndTreesPuzzle>)
                  .value;
          expect(p.size, n);
          expect(p.attempts, greaterThanOrEqualTo(1));
          expect(p.rowCounts.length, n);
          expect(p.columnCounts.length, n);
          final tentCells = [
            for (var i = 0; i < n * n; i++)
              if (p.solution[GridPoint(i % n, i ~/ n)]) i,
          ];
          expect(
            _valid(n, p.trees, p.rowCounts, p.columnCounts, tentCells),
            isTrue,
            reason: 'n=$n s=$seed',
          );
          expect(
            _check(
              n,
              p.trees,
              p.rowCounts,
              p.columnCounts,
              p.solution,
            ).isSolved,
            isTrue,
          );
          final solved = _solve(
            n,
            p.trees,
            p.rowCounts,
            p.columnCounts,
            solutions: 2,
          );
          expect(solved.complete, isTrue);
          expect(solved.solutions.length, 1);
          expect(_sig(n, solved.solutions.single), _sig(n, p.solution));
        }
      }
    });

    test('generated puzzles solve inside a small node budget', () {
      // Guards the pruning rules: without them these boards need several
      // times more nodes although the answers stay the same.
      for (final n in [6, 7]) {
        for (var seed = 0; seed < 12; seed++) {
          final p =
              (TentsAndTreesGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<TentsAndTreesPuzzle>)
                  .value;
          final r =
              (TentsAndTrees.solve(
                        size: n,
                        trees: p.trees,
                        rowCounts: p.rowCounts,
                        columnCounts: p.columnCounts,
                        maxNodes: 1000,
                      )
                      as SdkSuccess<TentsAndTreesSolveResult>)
                  .value;
          expect(r.complete, isTrue, reason: 'n=$n seed=$seed');
          expect(r.solutions.length, 1);
        }
      }
    });

    test('puzzles are never unique by luck: many seeds, real tent counts', () {
      for (var n = TentsAndTrees.minSize; n <= TentsAndTrees.maxSize; n++) {
        for (var seed = 100; seed < 140; seed++) {
          final p =
              (TentsAndTreesGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<TentsAndTreesPuzzle>)
                  .value;
          final tents = p.rowCounts.fold<int>(0, (a, b) => a + b);
          expect(tents, greaterThanOrEqualTo(n - 1), reason: 'n=$n s=$seed');
          expect(
            _solve(
              n,
              p.trees,
              p.rowCounts,
              p.columnCounts,
              solutions: 2,
            ).solutions.length,
            1,
            reason: 'n=$n s=$seed',
          );
        }
      }
    });

    test('the exhaustive oracle agrees the 4x4 and 5x5 puzzles are unique', () {
      for (final n in [4, 5]) {
        for (var seed = 0; seed < 8; seed++) {
          final p =
              (TentsAndTreesGenerator.generate(size: n, seed: seed)
                      as SdkSuccess<TentsAndTreesPuzzle>)
                  .value;
          expect(_oracle(n, p.trees, p.rowCounts, p.columnCounts), {
            [
              for (var i = 0; i < n * n; i++)
                if (p.solution[GridPoint(i % n, i ~/ n)]) i,
            ].join(','),
          });
        }
      }
    });
  });
}
