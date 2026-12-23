import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/sudoku.dart';

Grid<int> _grid(String digits) => Grid<int>.generate(
  9,
  9,
  (p) => int.parse(digits[p.y * 9 + p.x] == '.' ? '0' : digits[p.y * 9 + p.x]),
);

String _text(Grid<int> g) => [
  for (var y = 0; y < 9; y++)
    for (var x = 0; x < 9; x++) g[GridPoint(x, y)],
].join();

SudokuPuzzle _make(int seed, [int givens = 30, int budget = 100000]) =>
    (SudokuGenerator.generate(
              seed: seed,
              givens: givens,
              maxNodesPerCheck: budget,
            )
            as SdkSuccess<SudokuPuzzle>)
        .value;

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

// A deliberately plain solver, nothing like the one under test: fill the first
// empty cell with each digit in turn, counting completions up to [limit].
int _countSolutions(List<int> cells, {int limit = 2}) {
  var found = 0;
  bool ok(int i, int d) {
    final r = i ~/ 9, c = i % 9;
    for (var k = 0; k < 9; k++) {
      if (cells[r * 9 + k] == d || cells[k * 9 + c] == d) return false;
    }
    final br = r ~/ 3 * 3, bc = c ~/ 3 * 3;
    for (var y = br; y < br + 3; y++) {
      for (var x = bc; x < bc + 3; x++) {
        if (cells[y * 9 + x] == d) return false;
      }
    }
    return true;
  }

  void go(int from) {
    if (found >= limit) return;
    var i = from;
    while (i < 81 && cells[i] != 0) {
      i++;
    }
    if (i == 81) {
      found++;
      return;
    }
    for (var d = 1; d <= 9; d++) {
      if (ok(i, d)) {
        cells[i] = d;
        go(i + 1);
        cells[i] = 0;
      }
    }
  }

  go(0);
  return found;
}

bool _validSolution(String s) {
  for (var u = 0; u < 9; u++) {
    final row = <String>{}, col = <String>{}, box = <String>{};
    for (var k = 0; k < 9; k++) {
      row.add(s[u * 9 + k]);
      col.add(s[k * 9 + u]);
      box.add(s[((u ~/ 3) * 3 + k ~/ 3) * 9 + (u % 3) * 3 + k % 3]);
    }
    if (row.length != 9 || col.length != 9 || box.length != 9) return false;
    if (row.contains('0')) return false;
  }
  return true;
}

const _wiki =
    '53..7....6..195....98....6.8...6...34..8.3..17...2...6.6....28....419..5....8..79';
const _wikiSolution =
    '534678912672195348198342567859761423426853791713924856961537284287419635345286179';

void main() {
  group('solve', () {
    test('finds the one known solution of a classic puzzle', () {
      final r =
          (Sudoku.solve(_grid(_wiki)) as SdkSuccess<SudokuSolveResult>).value;
      expect(r.complete, isTrue);
      expect(r.solutions.length, 1);
      expect(_text(r.solutions.single), _wikiSolution);
    });

    test('stops at maxSolutions and says it is complete', () {
      final r =
          (Sudoku.solve(Grid<int>.filled(9, 9, 0), maxSolutions: 3)
                  as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(r.solutions.length, 3);
      expect(r.complete, isTrue);
      for (final s in r.solutions) {
        expect(_validSolution(_text(s)), isTrue);
      }
      expect({for (final s in r.solutions) _text(s)}.length, 3);
      final one =
          (Sudoku.solve(Grid<int>.filled(9, 9, 0), maxSolutions: 1)
                  as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(one.solutions.length, 1);
    });

    test('a budget that runs out gives an incomplete answer, not a hang', () {
      final r =
          (Sudoku.solve(_grid(_wiki), maxNodes: 1)
                  as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(r.complete, isFalse);
      expect(r.solutions, isEmpty);
      final e =
          (Sudoku.solve(Grid<int>.filled(9, 9, 0), maxNodes: 5)
                  as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(e.complete, isFalse);
      expect(e.solutions, isEmpty);
    });

    test('a budget of exactly the nodes needed still completes', () {
      // A full board needs no placements at all.
      final full = _grid(_wikiSolution);
      final r =
          (Sudoku.solve(full, maxNodes: 1) as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(r.complete, isTrue);
      expect(_text(r.solutions.single), _wikiSolution);
      // One missing digit: exactly one placement.
      final almost = _grid(_wikiSolution)..[const GridPoint(0, 0)] = 0;
      final a =
          (Sudoku.solve(almost, maxNodes: 1) as SdkSuccess<SudokuSolveResult>)
              .value;
      expect(a.complete, isTrue);
      expect(a.solutions.length, 1);
    });

    test('a board with a repeated digit has no solutions', () {
      final board = _grid(_wiki)..[const GridPoint(2, 0)] = 5; // 5 twice in row
      final r = (Sudoku.solve(board) as SdkSuccess<SudokuSolveResult>).value;
      expect(r.solutions, isEmpty);
      expect(r.complete, isTrue);
      final col = _grid(_wiki)..[const GridPoint(0, 8)] = 5; // column of (0,0)
      expect(
        (Sudoku.solve(col) as SdkSuccess<SudokuSolveResult>).value.solutions,
        isEmpty,
      );
      final box = _grid(_wiki)..[const GridPoint(1, 1)] = 5; // box of (0,0)
      expect(
        (Sudoku.solve(box) as SdkSuccess<SudokuSolveResult>).value.solutions,
        isEmpty,
      );
    });

    test(
      'a repeated digit rules a board out even when it could be filled in',
      () {
        // Nothing else forbids completing these boards: only the repeated digit
        // does.
        for (final (a, b) in const [
          (GridPoint(0, 0), GridPoint(1, 0)), // row, side by side
          (GridPoint(0, 0), GridPoint(0, 4)), // column
          (GridPoint(0, 0), GridPoint(1, 1)), // box
        ]) {
          final board = Grid<int>.filled(9, 9, 0)
            ..[a] = 5
            ..[b] = 5;
          final r =
              (Sudoku.solve(board) as SdkSuccess<SudokuSolveResult>).value;
          expect(r.solutions, isEmpty, reason: '$a $b');
          expect(r.complete, isTrue, reason: '$a $b');
        }
      },
    );

    test('the node budget is exact: n forced digits need exactly n nodes', () {
      Grid<int> missing(int n) {
        final g = _grid(_wikiSolution);
        for (final p in const [
          GridPoint(0, 0),
          GridPoint(4, 4),
          GridPoint(8, 8),
        ].take(n)) {
          g[p] = 0;
        }
        return g;
      }

      for (var n = 1; n <= 3; n++) {
        final enough =
            (Sudoku.solve(missing(n), maxNodes: n)
                    as SdkSuccess<SudokuSolveResult>)
                .value;
        expect(enough.complete, isTrue, reason: '$n nodes');
        expect(enough.solutions.length, 1, reason: '$n nodes');
        final short =
            (Sudoku.solve(missing(n), maxNodes: n - 1 < 1 ? 1 : n - 1)
                    as SdkSuccess<SudokuSolveResult>)
                .value;
        if (n > 1) {
          expect(short.complete, isFalse, reason: '${n - 1} nodes');
          expect(short.solutions, isEmpty, reason: '${n - 1} nodes');
        }
      }
    });

    test('a board that cannot be finished has no solutions, completely', () {
      // Row 0 holds 1..8 and column 8 holds a 9 below it: cell (8,0) has no digit.
      final board = Grid<int>.filled(9, 9, 0);
      for (var x = 0; x < 8; x++) {
        board[GridPoint(x, 0)] = x + 1;
      }
      board[const GridPoint(8, 1)] = 9;
      final r = (Sudoku.solve(board) as SdkSuccess<SudokuSolveResult>).value;
      expect(r.solutions, isEmpty);
      expect(r.complete, isTrue);
    });

    test('bad arguments are validation failures', () {
      _invalid(Sudoku.solve(Grid<int>.filled(8, 9, 0)), '9 x 9');
      _invalid(Sudoku.solve(Grid<int>.filled(9, 8, 0)), '9 x 9');
      _invalid(Sudoku.solve(Grid<int>.filled(9, 9, 10)), '0..9');
      _invalid(Sudoku.solve(Grid<int>.filled(9, 9, -1)), '0..9');
      final nine = Grid<int>.filled(9, 9, 0)..[const GridPoint(8, 8)] = 9;
      expect(Sudoku.solve(nine).isSuccess, isTrue);
      final empty = Grid<int>.filled(9, 9, 0);
      _invalid(Sudoku.solve(empty, maxSolutions: 0), 'maxSolutions');
      _invalid(Sudoku.solve(empty, maxSolutions: 101), 'maxSolutions');
      expect(Sudoku.solve(empty, maxSolutions: 100).isSuccess, isTrue);
      expect(Sudoku.solve(empty, maxSolutions: 1).isSuccess, isTrue);
      _invalid(Sudoku.solve(empty, maxNodes: 0), 'maxNodes');
      _invalid(Sudoku.solve(empty, maxNodes: 10000001), 'maxNodes');
      expect(Sudoku.solve(empty, maxNodes: 10000000).isSuccess, isTrue);
      expect(Sudoku.solve(empty, maxNodes: 1).isSuccess, isTrue);
    });
  });

  group('conflicts', () {
    test('lists each clashing cell once, in reading order', () {
      expect((Sudoku.conflicts(_grid(_wiki)) as SdkSuccess).value, isEmpty);
      expect(
        (Sudoku.conflicts(_grid(_wikiSolution)) as SdkSuccess).value,
        isEmpty,
      );
      final board = Grid<int>.filled(9, 9, 0)
        ..[const GridPoint(0, 0)] = 7
        ..[const GridPoint(5, 0)] =
            7 // same row as (0,0)
        ..[const GridPoint(0, 6)] =
            7 // same column as (0,0)
        ..[const GridPoint(4, 4)] = 3
        ..[const GridPoint(5, 5)] =
            3 // same box
        ..[const GridPoint(8, 8)] =
            3 // different box, row, column: no clash
        ..[const GridPoint(7, 2)] = 1
        ..[const GridPoint(1, 8)] =
            1 // different everything: no clash
        ..[const GridPoint(3, 7)] = 6
        ..[const GridPoint(4, 7)] = 6; // side by side in a row
      expect((Sudoku.conflicts(board) as SdkSuccess<List<GridPoint>>).value, [
        const GridPoint(0, 0),
        const GridPoint(5, 0),
        const GridPoint(4, 4),
        const GridPoint(5, 5),
        const GridPoint(0, 6),
        const GridPoint(3, 7),
        const GridPoint(4, 7),
      ]);
    });

    test('same digit in a row, a column and a box each count', () {
      Grid<int> two(GridPoint a, GridPoint b) => Grid<int>.filled(9, 9, 0)
        ..[a] = 4
        ..[b] = 4;
      for (final (a, b) in const [
        (GridPoint(0, 3), GridPoint(8, 3)),
        (GridPoint(2, 0), GridPoint(2, 8)),
        (GridPoint(3, 3), GridPoint(5, 5)),
        (GridPoint(2, 2), GridPoint(0, 0)),
      ]) {
        expect(
          (Sudoku.conflicts(two(a, b)) as SdkSuccess<List<GridPoint>>).value,
          hasLength(2),
          reason: '$a $b',
        );
      }
      for (final (a, b) in const [
        (GridPoint(2, 2), GridPoint(3, 3)),
        (GridPoint(0, 0), GridPoint(1, 3)),
      ]) {
        expect(
          (Sudoku.conflicts(two(a, b)) as SdkSuccess<List<GridPoint>>).value,
          isEmpty,
          reason: '$a $b',
        );
      }
    });

    test('bad boards are validation failures', () {
      _invalid(Sudoku.conflicts(Grid<int>.filled(9, 10, 0)));
      _invalid(Sudoku.conflicts(Grid<int>.filled(9, 9, 12)));
    });
  });

  group('nextHint', () {
    // The same rule written out plainly, to compare against.
    (GridPoint, int, SudokuHintKind)? reference(List<int> cells) {
      Set<int> cand(int i) {
        final r = i ~/ 9, c = i % 9, br = r ~/ 3 * 3, bc = c ~/ 3 * 3;
        final seen = <int>{};
        for (var k = 0; k < 9; k++) {
          seen
            ..add(cells[r * 9 + k])
            ..add(cells[k * 9 + c])
            ..add(cells[(br + k ~/ 3) * 9 + bc + k % 3]);
        }
        return {
          for (var d = 1; d <= 9; d++)
            if (!seen.contains(d)) d,
        };
      }

      for (var i = 0; i < 81; i++) {
        if (cells[i] != 0) continue;
        final c = cand(i);
        if (c.length == 1) {
          return (
            GridPoint(i % 9, i ~/ 9),
            c.single,
            SudokuHintKind.nakedSingle,
          );
        }
      }
      final units = <List<int>>[
        for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) r * 9 + c],
        for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c],
        for (var b = 0; b < 9; b++)
          [
            for (var k = 0; k < 9; k++)
              ((b ~/ 3) * 3 + k ~/ 3) * 9 + (b % 3) * 3 + k % 3,
          ],
      ];
      for (final unit in units) {
        for (var d = 1; d <= 9; d++) {
          final spots = [
            for (final i in unit)
              if (cells[i] == 0 && cand(i).contains(d)) i,
          ];
          if (spots.length == 1) {
            return (
              GridPoint(spots.single % 9, spots.single ~/ 9),
              d,
              SudokuHintKind.hiddenSingle,
            );
          }
        }
      }
      return null;
    }

    test('first naked single in reading order, with its digit', () {
      final h =
          (Sudoku.nextHint(_grid(_wiki)) as SdkSuccess<SudokuHint?>).value!;
      final want = reference(
        _wiki.replaceAll('.', '0').split('').map(int.parse).toList(),
      )!;
      expect((h.cell, h.value, h.kind), want);
      expect(h.kind, SudokuHintKind.nakedSingle);
      expect(_wikiSolution[h.cell.y * 9 + h.cell.x], '${h.value}');
    });

    test('hidden single when no naked single exists', () {
      // Digit 5 has a single home in row 0 only through blocking, while no
      // cell has a lone candidate: found by search over derived boards.
      var seen = 0;
      final random = Random(3);
      for (var seed = 0; seed < 60 && seen < 3; seed++) {
        final p = _make(seed, 28);
        final cells = _text(p.puzzle).split('').map(int.parse).toList();
        final sol = _text(p.solution).split('').map(int.parse).toList();
        for (var step = 0; step < 40; step++) {
          final got =
              (Sudoku.nextHint(_grid(cells.join())) as SdkSuccess<SudokuHint?>)
                  .value;
          final want = reference(cells);
          expect(
            got == null ? null : (got.cell, got.value, got.kind),
            want,
            reason: 'seed $seed step $step',
          );
          if (got == null) break;
          expect(sol[got.cell.y * 9 + got.cell.x], got.value);
          if (got.kind == SudokuHintKind.hiddenSingle) seen++;
          cells[got.cell.y * 9 + got.cell.x] = got.value;
          // Sometimes fill an unrelated cell with its true digit.
          final extra = random.nextInt(81);
          if (random.nextInt(3) == 0 && cells[extra] == 0) {
            cells[extra] = sol[extra];
          }
        }
      }
      expect(seen, greaterThan(0), reason: 'a hidden single must occur');
    });

    test('null for an empty board, a full board and a dead end', () {
      expect(
        (Sudoku.nextHint(Grid<int>.filled(9, 9, 0)) as SdkSuccess).value,
        isNull,
      );
      expect(
        (Sudoku.nextHint(_grid(_wikiSolution)) as SdkSuccess).value,
        isNull,
      );
      // Cell (8,0) has no candidate (row holds 1..8, column holds 9), and no
      // other cell is forced.
      final dead = Grid<int>.filled(9, 9, 0);
      for (var x = 0; x < 8; x++) {
        dead[GridPoint(x, 0)] = x + 1;
      }
      dead[const GridPoint(8, 1)] = 9;
      final got = (Sudoku.nextHint(dead) as SdkSuccess<SudokuHint?>).value;
      final want = reference(_text(dead).split('').map(int.parse).toList());
      expect(got == null ? null : (got.cell, got.value, got.kind), want);
    });

    test('a board with a conflict or bad shape is a validation failure', () {
      final bad = _grid(_wiki)..[const GridPoint(2, 0)] = 5;
      _invalid(Sudoku.nextHint(bad), 'conflicting');
      final col = _grid(_wiki)..[const GridPoint(0, 8)] = 5;
      _invalid(Sudoku.nextHint(col), 'conflicting');
      final box = _grid(_wiki)..[const GridPoint(1, 1)] = 5;
      _invalid(Sudoku.nextHint(box), 'conflicting');
      _invalid(Sudoku.nextHint(Grid<int>.filled(9, 8, 0)), '9 x 9');
      _invalid(Sudoku.nextHint(Grid<int>.filled(9, 9, 11)), '0..9');
    });
  });

  group('generate', () {
    test('matches an independent computation of the algorithm', () {
      // Worked out separately in Python (same recipe: seeded fill, shuffled
      // removal order, uniqueness by a different search).
      final cases = [
        (
          1,
          30,
          30,
          '210950007809173000706004009645000000000000010300000400102000004093040800000520600',
          '214956387859173246736284159645317928928465713371892465162738594593641872487529631',
        ),
        (
          7,
          40,
          40,
          '000600597570004300069805042908051600610009005050308020800407206046000059001506080',
          '184632597572914368369875142928751634613249875457368921835497216246183759791526483',
        ),
        (
          -3,
          25,
          25,
          '300000058040000000700098203000000000019045000070030906006059700000000005000403020',
          '392674158845321697761598243238916574619745382574832916486259731923187465157463829',
        ),
        (
          123456789,
          22,
          25,
          '000000000006508100070030020068351009090600000000400008407000500002000306050000700',
          '321974865946528137875136924268351479594687213713492658437269581182745396659813742',
        ),
        (
          42,
          60,
          60,
          '413020965560003172002561483387259040641078250200014038820036517105702896796105024',
          '413827965568493172972561483387259641641378259259614738824936517135742896796185324',
        ),
        (
          0,
          22,
          24,
          '004050392080000000070420005043007200000000904000600000067200000000500043000006000',
          '614758392582963471379421865143897256756312984298645137967234518821579643435186729',
        ),
      ];
      for (final (seed, target, real, puzzle, solution) in cases) {
        final p = _make(seed, target);
        expect(_text(p.puzzle), puzzle, reason: 'seed $seed');
        expect(_text(p.solution), solution, reason: 'seed $seed');
        expect(p.givens, real, reason: 'seed $seed');
      }
    });

    test('each puzzle has exactly one solution and matches its answer', () {
      for (var seed = 0; seed < 12; seed++) {
        for (final target in [24, 32, 45]) {
          final p = _make(seed, target);
          final cells = _text(p.puzzle).split('').map(int.parse).toList();
          final tag = 'seed $seed target $target';
          expect(_validSolution(_text(p.solution)), isTrue, reason: tag);
          expect(cells.where((v) => v != 0).length, p.givens, reason: tag);
          for (var i = 0; i < 81; i++) {
            if (cells[i] != 0) {
              expect(cells[i], int.parse(_text(p.solution)[i]), reason: tag);
            }
          }
          expect(_countSolutions(List.of(cells)), 1, reason: tag);
          expect(p.givens, greaterThanOrEqualTo(target), reason: tag);
          if (target >= 32) expect(p.givens, target, reason: tag);
        }
      }
    });

    test('no remaining clue could be removed without losing uniqueness', () {
      // The puzzle is minimal when the target is out of reach.
      final p = _make(0, 22);
      expect(p.givens, greaterThan(22));
      final cells = _text(p.puzzle).split('').map(int.parse).toList();
      for (var i = 0; i < 81; i++) {
        if (cells[i] == 0) continue;
        final copy = List.of(cells)..[i] = 0;
        expect(_countSolutions(copy), greaterThan(1), reason: 'clue $i');
      }
    });

    test('same arguments give the same puzzle; other seeds differ', () {
      expect(_text(_make(9).puzzle), _text(_make(9).puzzle));
      expect({for (var s = 0; s < 8; s++) _text(_make(s).puzzle)}.length, 8);
      expect(_text(_make(9, 30).puzzle), isNot(_text(_make(9, 31).puzzle)));
    });

    test('every search budget still gives a unique puzzle', () {
      // A check that runs out of budget after seeing one solution proves
      // nothing; sweeping small budgets reaches that case.
      for (var budget = 1; budget <= 60; budget++) {
        for (var seed = 0; seed < 3; seed++) {
          final p = _make(seed, 30, budget);
          final cells = _text(p.puzzle).split('').map(int.parse).toList();
          expect(
            _countSolutions(cells),
            1,
            reason: 'budget $budget seed $seed',
          );
        }
      }
    });

    test('a tiny search budget keeps more clues but stays unique', () {
      final p = _make(5, 30, 1);
      expect(p.givens, greaterThan(30));
      final cells = _text(p.puzzle).split('').map(int.parse).toList();
      expect(_countSolutions(cells), 1);
    });

    test('bad arguments are validation failures', () {
      _invalid(SudokuGenerator.generate(seed: 1, givens: 21), 'givens');
      _invalid(SudokuGenerator.generate(seed: 1, givens: 61), 'givens');
      expect(SudokuGenerator.generate(seed: 1, givens: 22).isSuccess, isTrue);
      expect(SudokuGenerator.generate(seed: 1, givens: 60).isSuccess, isTrue);
      _invalid(
        SudokuGenerator.generate(seed: 1, maxNodesPerCheck: 0),
        'maxNodesPerCheck',
      );
      _invalid(
        SudokuGenerator.generate(seed: 1, maxNodesPerCheck: 1000001),
        'maxNodesPerCheck',
      );
      expect(
        SudokuGenerator.generate(seed: 1, maxNodesPerCheck: 1000000).isSuccess,
        isTrue,
      );
      expect(
        SudokuGenerator.generate(seed: 1, maxNodesPerCheck: 1).isSuccess,
        isTrue,
      );
    });

    test('any seed is accepted', () {
      for (final s in [0, -1, 1 << 40, -9999999999]) {
        expect(SudokuGenerator.generate(seed: s).isSuccess, isTrue);
      }
    });
  });
}
