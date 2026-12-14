import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/solvable_puzzle_generator.dart';
import 'package:roy_casual_kit/core/utils/swipe_classifier.dart';

List<int> _cells(SlidingPuzzle p) => [
  for (var y = 0; y < p.size; y++)
    for (var x = 0; x < p.size; x++) p.board[GridPoint(x, y)],
];

// Reference implementation applies the blank's move, independent of the
// generator's internal scramble logic.
List<int> _move(List<int> cells, int size, SwipeDirection d) {
  final out = [...cells];
  final z = out.indexOf(0), x = z % size, y = z ~/ size;
  final (dx, dy) = switch (d) {
    SwipeDirection.left => (-1, 0),
    SwipeDirection.right => (1, 0),
    SwipeDirection.up => (0, -1),
    SwipeDirection.down => (0, 1),
  };
  final nx = x + dx, ny = y + dy;
  if (nx < 0 || ny < 0 || nx >= size || ny >= size) return out;
  final to = ny * size + nx;
  out[z] = out[to];
  out[to] = 0;
  return out;
}

bool _isSolved(List<int> cells) =>
    cells.asMap().entries.every((e) => e.value == (e.key + 1) % cells.length);

void _invalid(SdkResult<SlidingPuzzle> r) {
  expect(r, isA<SdkFailure<SlidingPuzzle>>());
  expect((r as SdkFailure<SlidingPuzzle>).kind, SdkErrorKind.validation);
}

void main() {
  group('configuration', () {
    test('size is 2..5 and scrambleMoves is 0..10000', () {
      for (final size in [-1, 0, 1, 6, 100]) {
        _invalid(SlidingPuzzleGenerator.generate(size: size, seed: 1));
      }
      for (final count in [-1, 10001, 1 << 30]) {
        _invalid(
          SlidingPuzzleGenerator.generate(
            size: 3,
            seed: 1,
            scrambleMoves: count,
          ),
        );
      }
      for (final size in [2, 3, 4, 5]) {
        expect(
          SlidingPuzzleGenerator.generate(size: size, seed: 1),
          isA<SdkSuccess<SlidingPuzzle>>(),
        );
      }
      for (final count in [0, 1, 10000]) {
        expect(
          SlidingPuzzleGenerator.generate(
            size: 2,
            seed: 1,
            scrambleMoves: count,
          ),
          isA<SdkSuccess<SlidingPuzzle>>(),
        );
      }
    });
  });

  group('generated puzzle', () {
    test('seeded boards match independently computed examples', () {
      for (final (size, seed, count, expected) in [
        (2, 0, 12, [1, 2, 0, 3]),
        (3, 42, 10, [4, 1, 3, 7, 0, 2, 8, 6, 5]),
        (4, -7, 8, [1, 3, 0, 4, 6, 2, 7, 8, 5, 10, 11, 12, 9, 13, 14, 15]),
        (
          5,
          123,
          5,
          [
            1,
            2,
            3,
            4,
            5,
            6,
            7,
            8,
            9,
            10,
            11,
            12,
            13,
            14,
            15,
            16,
            17,
            23,
            18,
            19,
            21,
            0,
            22,
            24,
            20,
          ],
        ),
      ]) {
        final p =
            (SlidingPuzzleGenerator.generate(
                      size: size,
                      seed: seed,
                      scrambleMoves: count,
                    )
                    as SdkSuccess<SlidingPuzzle>)
                .value;
        expect(_cells(p), expected, reason: '$size, $seed, $count');
      }
    });

    test('contains each tile exactly once, including one empty cell', () {
      for (final size in [2, 3, 4, 5]) {
        final p =
            (SlidingPuzzleGenerator.generate(size: size, seed: size * 19)
                    as SdkSuccess<SlidingPuzzle>)
                .value;
        expect(p.board.width, size);
        expect(p.board.height, size);
        final values = _cells(p)..sort();
        expect(values, [for (var i = 0; i < size * size; i++) i]);
        expect(_cells(p).where((v) => v == 0).length, 1);
        expect(p.board[p.empty], 0);
      }
    });

    test('the supplied solution replays the board to the goal', () {
      for (final size in [2, 3, 4, 5]) {
        for (var seed = 0; seed < 50; seed++) {
          final p =
              (SlidingPuzzleGenerator.generate(
                        size: size,
                        seed: seed,
                        scrambleMoves: 100,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          var cells = _cells(p);
          for (final move in p.solution) {
            final next = _move(cells, size, move);
            expect(next, isNot(cells), reason: 'illegal solution step: $move');
            cells = next;
          }
          expect(_isSolved(cells), isTrue, reason: 'size $size seed $seed');
          expect(p.solution.length, 100);
        }
      }
    });

    test('a completed shuffle cycle gets exactly one extra legal move', () {
      for (final count in [12, 24, 9996]) {
        for (final seed in [0, 1, -7]) {
          final p =
              (SlidingPuzzleGenerator.generate(
                        size: 2,
                        seed: seed,
                        scrambleMoves: count,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          var cells = _cells(p);
          expect(_isSolved(cells), isFalse);
          expect(p.scrambleMoves, count + 1);
          expect(p.solution.length, count + 1);
          for (final move in p.solution) {
            final next = _move(cells, 2, move);
            expect(next, isNot(cells));
            cells = next;
          }
          expect(_isSolved(cells), isTrue);
          var forward = [1, 2, 3, 0];
          SwipeDirection? previous;
          for (final move in p.scramble) {
            if (previous != null) expect(move, isNot(_opposite(previous)));
            final next = _move(forward, 2, move);
            expect(next, isNot(forward));
            forward = next;
            previous = move;
          }
          expect(forward, _cells(p));
        }
      }
    });

    test('positive shuffles never return a solved board', () {
      for (final size in [2, 3, 4, 5]) {
        for (var count = 1; count <= 100; count++) {
          final p =
              (SlidingPuzzleGenerator.generate(
                        size: size,
                        seed: count,
                        scrambleMoves: count,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          expect(_isSolved(_cells(p)), isFalse);
          expect(p.scrambleMoves, inInclusiveRange(count, count + 1));
        }
      }
    });

    test('zero scramble moves returns solved board and empty solution', () {
      for (final size in [2, 3, 4, 5]) {
        final p =
            (SlidingPuzzleGenerator.generate(
                      size: size,
                      seed: 99,
                      scrambleMoves: 0,
                    )
                    as SdkSuccess<SlidingPuzzle>)
                .value;
        expect(_isSolved(_cells(p)), isTrue);
        expect(p.solution, isEmpty);
        expect(p.scrambleMoves, 0);
      }
    });

    test(
      'same size, seed and scramble length give exactly the same puzzle',
      () {
        for (final size in [2, 3, 4, 5]) {
          final a =
              (SlidingPuzzleGenerator.generate(
                        size: size,
                        seed: -123456789,
                        scrambleMoves: 80,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          final b =
              (SlidingPuzzleGenerator.generate(
                        size: size,
                        seed: -123456789,
                        scrambleMoves: 80,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          expect(_cells(a), _cells(b));
          expect(a.solution, b.solution);
        }
      },
    );

    test('different seeds usually give different boards', () {
      final boards = <String>{};
      for (var seed = 0; seed < 50; seed++) {
        final p =
            (SlidingPuzzleGenerator.generate(
                      size: 3,
                      seed: seed,
                      scrambleMoves: 30,
                    )
                    as SdkSuccess<SlidingPuzzle>)
                .value;
        boards.add(_cells(p).join(','));
      }
      expect(boards.length, greaterThan(45));
    });

    test(
      'scramble moves are legal, actually move, and do not immediately undo',
      () {
        for (var seed = 0; seed < 100; seed++) {
          final p =
              (SlidingPuzzleGenerator.generate(
                        size: 2,
                        seed: seed,
                        scrambleMoves: 100,
                      )
                      as SdkSuccess<SlidingPuzzle>)
                  .value;
          var cells = [1, 2, 3, 0];
          SwipeDirection? previous;
          for (final move in p.scramble) {
            expect(previous == null || move != _opposite(previous), isTrue);
            final next = _move(cells, 2, move);
            expect(next, isNot(cells), reason: 'illegal move: $move');
            cells = next;
            previous = move;
          }
          expect(_cells(p), cells);
        }
      },
    );

    test('the default scramble count is size squared times ten', () {
      for (final size in [2, 3, 4, 5]) {
        final p =
            (SlidingPuzzleGenerator.generate(size: size, seed: 3)
                    as SdkSuccess<SlidingPuzzle>)
                .value;
        expect(p.scrambleMoves, size * size * 10);
        expect(p.scramble, hasLength(p.scrambleMoves));
        expect(p.solution, hasLength(p.scrambleMoves));
      }
    });

    test('the board is a normal Grid<int> with immutable solution lists', () {
      final p =
          (SlidingPuzzleGenerator.generate(size: 3, seed: 1)
                  as SdkSuccess<SlidingPuzzle>)
              .value;
      expect(p.board, isA<Grid<int>>());
      expect(() => p.scramble.add(SwipeDirection.left), throwsUnsupportedError);
      expect(() => p.solution.add(SwipeDirection.left), throwsUnsupportedError);
    });
  });
}

SwipeDirection _opposite(SwipeDirection d) => switch (d) {
  SwipeDirection.left => SwipeDirection.right,
  SwipeDirection.right => SwipeDirection.left,
  SwipeDirection.up => SwipeDirection.down,
  SwipeDirection.down => SwipeDirection.up,
};
