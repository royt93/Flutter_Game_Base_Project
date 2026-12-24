import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/nonogram.dart';
import 'package:roy_casual_kit/core/utils/nonogram_generator.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

SdkResult<NonogramPuzzle> _raw({
  int width = 5,
  int height = 5,
  int seed = 1,
  double density = 0.5,
  int maxAttempts = 100,
}) => NonogramGenerator.generate(
  width: width,
  height: height,
  seed: seed,
  density: density,
  maxAttempts: maxAttempts,
);

NonogramPuzzle _make({
  int width = 5,
  int height = 5,
  int seed = 1,
  double density = 0.5,
  int maxAttempts = 100,
}) =>
    (_raw(
              width: width,
              height: height,
              seed: seed,
              density: density,
              maxAttempts: maxAttempts,
            )
            as SdkSuccess<NonogramPuzzle>)
        .value;

List<String> _rows(Grid<bool> g) => [
  for (var y = 0; y < g.height; y++)
    [for (var x = 0; x < g.width; x++) g[GridPoint(x, y)] ? '#' : '.'].join(),
];

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

// Not refused for its arguments: either a puzzle or an exhausted-attempts
// failure.
void _accepted(SdkResult<Object?> r) {
  if (r is SdkFailure<Object?>) {
    expect(r.kind, isNot(SdkErrorKind.validation));
  }
}

void _exhausted(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, isNot(SdkErrorKind.validation));
  expect(f.retryable, isTrue);
  expect(f.message, contains('attempts'));
}

void main() {
  group('known puzzles', () {
    // Worked out separately in Python (same recipe: one seeded stream of
    // doubles, row by row, each attempt kept only when the picture is neither
    // empty nor full and line-by-line reasoning solves it).
    test('pictures and attempt counts match an independent computation', () {
      final cases = [
        (5, 5, 1, 0.5, 2, ['##.#.', '#.#.#', '.##..', '.###.', '#####']),
        (6, 5, 7, 0.6, 1, ['#.##.#', '####.#', '##....', '####..', '#####.']),
        (
          8,
          8,
          -3,
          0.5,
          2,
          [
            '#..####.',
            '##......',
            '...#....',
            '........',
            '.####.##',
            '#####..#',
            '...####.',
            '....#..#',
          ],
        ),
        (
          10,
          10,
          42,
          0.55,
          8,
          [
            '#.###.#.##',
            '###...##..',
            '###..##...',
            '.#..#####.',
            '.#.#.###.#',
            '#.#.....##',
            '###...#.#.',
            '#.#.#.###.',
            '.#..###...',
            '..#..#.#..',
          ],
        ),
        (
          7,
          9,
          123456789,
          0.45,
          2,
          [
            '##..#..',
            '.####.#',
            '#.#..#.',
            '##...#.',
            '#.#.#.#',
            '...#.#.',
            '.......',
            '.##....',
            '#.##..#',
          ],
        ),
      ];
      for (final (w, h, seed, density, attempts, rows) in cases) {
        final p = _make(width: w, height: h, seed: seed, density: density);
        expect(_rows(p.picture), rows, reason: 'seed $seed');
        expect(p.attempts, attempts, reason: 'seed $seed');
      }
    });

    test('an empty first draw is skipped, as is a full one', () {
      // Seed 15 at density 0.2 draws an empty 5x5 first, then two pictures the
      // solver cannot finish; the fifth is the first good one.
      final empty = _make(seed: 15, density: 0.2, maxAttempts: 5);
      expect(empty.attempts, 5);
      expect(_rows(empty.picture), [
        '....#',
        '.....',
        '.#...',
        '.###.',
        '.....',
      ]);
      _exhausted(_raw(seed: 15, density: 0.2, maxAttempts: 1));
      _exhausted(_raw(seed: 15, density: 0.2, maxAttempts: 4));
      // Seed 298 at density 0.8 draws a full picture first.
      final full = _make(seed: 298, density: 0.8, maxAttempts: 5);
      expect(full.attempts, 2);
      expect(_rows(full.picture), [
        '.####',
        '#.#.#',
        '.#.##',
        '.###.',
        '#####',
      ]);
      _exhausted(_raw(seed: 298, density: 0.8, maxAttempts: 1));
    });

    test('a picture the solver cannot finish is skipped', () {
      // Seed 1 at 8x8, density 0.5: the first picture is stuck.
      _exhausted(_raw(width: 8, height: 8, density: 0.5, maxAttempts: 1));
      final p = _make(width: 8, height: 8, density: 0.5, maxAttempts: 2);
      expect(p.attempts, 2);
      expect(_rows(p.picture), [
        '...##...',
        '#..#..##',
        '###.....',
        '.###..##',
        '.##.####',
        '....##.#',
        '##..####',
        '#.#.###.',
      ]);
    });
  });

  group('properties', () {
    test('every picture is solved by line reasoning and its clues match', () {
      for (var seed = 0; seed < 40; seed++) {
        final w = 5 + seed % 8, h = 5 + (seed * 3) % 7;
        final density = 0.3 + 0.4 * ((seed % 5) / 4);
        final tag = 'seed $seed $w x $h density $density';
        final p = _make(
          width: w,
          height: h,
          seed: seed,
          density: density,
          maxAttempts: 300,
        );
        expect(p.picture.width, w, reason: tag);
        expect(p.picture.height, h, reason: tag);
        var filled = 0;
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            if (p.picture[GridPoint(x, y)]) filled++;
          }
        }
        expect(filled, inExclusiveRange(0, w * h), reason: tag);
        final clues =
            (NonogramClues.fromGrid(p.picture) as SdkSuccess<NonogramClues>)
                .value;
        expect(p.clues.rows, clues.rows, reason: tag);
        expect(p.clues.columns, clues.columns, reason: tag);
        final r = NonogramSolver.solve(p.clues);
        expect(r.status, NonogramStatus.solved, reason: tag);
        for (var y = 0; y < h; y++) {
          for (var x = 0; x < w; x++) {
            expect(
              r.cells[GridPoint(x, y)],
              p.picture[GridPoint(x, y)]
                  ? NonogramCell.filled
                  : NonogramCell.empty,
              reason: '$tag cell $x,$y',
            );
          }
        }
        expect(p.attempts, inInclusiveRange(1, 300), reason: tag);
        // The picture satisfies its own clues.
        expect(
          (NonogramChecker.check(p.clues, p.picture)
                  as SdkSuccess<NonogramCheck>)
              .value
              .isSolved,
          isTrue,
          reason: tag,
        );
      }
    });

    test('the same arguments give the same puzzle; other seeds differ', () {
      final a = _make(width: 9, height: 9, seed: 11);
      final b = _make(width: 9, height: 9, seed: 11);
      expect(_rows(a.picture), _rows(b.picture));
      expect(a.attempts, b.attempts);
      expect(
        {
          for (var s = 0; s < 8; s++)
            _rows(_make(seed: s, width: 9, height: 9).picture).join(),
        }.length,
        greaterThan(5),
      );
    });

    test('density steers how much of the picture is filled', () {
      // 8 x 8: below about 0.4 most pictures on bigger boards need a guess.
      int filled(NonogramPuzzle p) =>
          _rows(p.picture).join().split('').where((c) => c == '#').length;
      var low = 0, high = 0;
      for (var seed = 0; seed < 8; seed++) {
        low += filled(
          _make(
            width: 8,
            height: 8,
            seed: seed,
            density: 0.3,
            maxAttempts: 800,
          ),
        );
        high += filled(
          _make(
            width: 8,
            height: 8,
            seed: seed,
            density: 0.7,
            maxAttempts: 800,
          ),
        );
      }
      expect(low / (8 * 64), inInclusiveRange(0.2, 0.4));
      expect(high / (8 * 64), inInclusiveRange(0.6, 0.85));
    });

    test('the largest board finishes or reports, never hangs', () {
      final r = _raw(
        width: 30,
        height: 30,
        seed: 3,
        density: 0.6,
        maxAttempts: 50,
      );
      if (r is SdkSuccess<NonogramPuzzle>) {
        expect(
          NonogramSolver.solve(r.value.clues).status,
          NonogramStatus.solved,
        );
      } else {
        _exhausted(r);
      }
    });
  });

  group('arguments', () {
    test('board sides are 5..30', () {
      for (final bad in [4, 31, 0, -1]) {
        _invalid(_raw(width: bad), 'width');
        _invalid(_raw(height: bad), 'height');
      }
      expect(_raw(width: 5, height: 5).isSuccess, isTrue);
      _accepted(_raw(width: 30, height: 5, maxAttempts: 1000));
      _accepted(_raw(width: 5, height: 30, maxAttempts: 1000));
    });

    test('density is 0.2..0.8, NaN and infinity are refused', () {
      for (final bad in [
        0.19,
        0.81,
        0.0,
        1.0,
        -0.5,
        double.nan,
        double.infinity,
      ]) {
        _invalid(_raw(density: bad), 'density');
      }
      for (final edge in [0.2, 0.8]) {
        _accepted(_raw(density: edge, maxAttempts: 200));
      }
    });

    test('maxAttempts is 1..1000', () {
      _invalid(_raw(maxAttempts: 0), 'maxAttempts');
      _invalid(_raw(maxAttempts: -3), 'maxAttempts');
      _invalid(_raw(maxAttempts: 1001), 'maxAttempts');
      for (final ok in [1, 1000]) {
        _accepted(_raw(maxAttempts: ok));
      }
    });

    test('any seed is accepted', () {
      for (final s in [0, -1, 1 << 40, -9999999999]) {
        _accepted(_raw(seed: s, maxAttempts: 100));
      }
    });
  });
}
