import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/word_search_generator.dart';

const _az = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

WordSearchPuzzle _gen({
  int size = 6,
  List<String> words = const ['CAT', 'HORSE', 'DOG', 'BIRD'],
  String alphabet = _az,
  int seed = 1,
  int directions = 8,
  int maxAttempts = 100,
}) =>
    (WordSearchGenerator.generate(
              size: size,
              words: words,
              alphabet: alphabet,
              seed: seed,
              directions: directions,
              maxAttempts: maxAttempts,
            )
            as SdkSuccess<WordSearchPuzzle>)
        .value;

SdkResult<WordSearchPuzzle> _raw({
  int size = 6,
  List<String> words = const ['CAT', 'DOG'],
  String alphabet = _az,
  int seed = 1,
  int directions = 8,
  int maxAttempts = 100,
}) => WordSearchGenerator.generate(
  size: size,
  words: words,
  alphabet: alphabet,
  seed: seed,
  directions: directions,
  maxAttempts: maxAttempts,
);

List<String> _rows(WordSearchPuzzle p) => [
  for (var y = 0; y < p.grid.height; y++)
    [for (var x = 0; x < p.grid.width; x++) p.grid[GridPoint(x, y)]].join(),
];

String _read(WordSearchPuzzle p, PlacedWord w) =>
    w.cells.map((c) => p.grid[c]).join();

void _invalid(SdkResult<WordSearchPuzzle> r, [String? why]) {
  expect(r, isA<SdkFailure<WordSearchPuzzle>>());
  final f = r as SdkFailure<WordSearchPuzzle>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

void main() {
  group('bad arguments are validation failures', () {
    test('size', () {
      _invalid(_raw(size: 3), 'size');
      _invalid(_raw(size: 31), 'size');
      expect(_raw(size: 4).isSuccess, isTrue);
      expect(_raw(size: 30, words: ['CAT']).isSuccess, isTrue);
    });
    test('directions and attempts', () {
      _invalid(_raw(directions: 0), 'directions');
      _invalid(_raw(directions: 5), 'directions');
      _invalid(_raw(directions: 6), 'directions');
      expect(_raw(directions: 4).isSuccess, isTrue);
      _invalid(_raw(maxAttempts: 0), 'maxAttempts');
      _invalid(_raw(maxAttempts: 10001), 'maxAttempts');
      expect(_raw(maxAttempts: 1).isSuccess, isTrue);
      expect(_raw(maxAttempts: 10000).isSuccess, isTrue);
    });
    test('alphabet', () {
      _invalid(_raw(alphabet: ''), 'alphabet must have');
      _invalid(_raw(alphabet: 'ABCA', words: ['AB', 'BC']), 'different');
      _invalid(
        _raw(
          alphabet: String.fromCharCodes(List.generate(201, (i) => 0x4E00 + i)),
          words: ['AB'],
        ),
        'alphabet must have',
      );
      final ok = String.fromCharCodes(List.generate(200, (i) => 0x4E00 + i));
      expect(_raw(alphabet: ok, words: [ok.substring(0, 3)]).isSuccess, isTrue);
    });
    test('words', () {
      _invalid(_raw(words: []), 'words');
      _invalid(_raw(words: ['CAT', 'CAT']), 'different');
      _invalid(_raw(words: ['A']), 'letters');
      _invalid(_raw(words: ['']), 'letters');
      _invalid(_raw(size: 4, words: ['ABCDE']), 'letters');
      expect(_raw(size: 4, words: ['ABCD']).isSuccess, isTrue);
      _invalid(_raw(words: ['CA1']), 'not in the alphabet');
      _invalid(_raw(words: ['cat']), 'not in the alphabet');
      final many = [
        for (var i = 0; i < 101; i++) 'W${i.toString().padLeft(3, '0')}',
      ];
      _invalid(_raw(size: 30, words: many, alphabet: 'W0123456789'), 'words');
      expect(
        _raw(
          size: 30,
          words: many.take(100).toList(),
          alphabet: 'W0123456789',
        ).isSuccess,
        isTrue,
      );
    });
  });

  group('known boards', () {
    // Worked out separately in Python from the documented algorithm and the
    // SeededRandom recipe.
    test('8 directions, everything fits', () {
      final p = _gen();
      expect(_rows(p), [
        'ZBKAJE',
        'KHCSQD',
        'UOBARI',
        'FRMITV',
        'TSBABC',
        'SEKDOG',
      ]);
      expect(
        [
          for (final w in p.placed)
            (w.word, w.start.x, w.start.y, w.direction.index),
        ],
        [
          ('CAT', 2, 1, 4),
          ('HORSE', 1, 1, 1),
          ('DOG', 3, 5, 0),
          ('BIRD', 2, 4, 7),
        ],
      );
      expect(p.skipped, isEmpty);
    });
    test('4 directions, negative seed', () {
      final p = _gen(
        size: 7,
        words: ['ALPHA', 'BRAVO', 'ECHO', 'DELTA', 'GOLF'],
        seed: -9,
        directions: 4,
      );
      expect(_rows(p), [
        'XAAXOOZ',
        'IHTKCVG',
        'CPLJLAO',
        'ELEVHRL',
        'CADMGBF',
        'HTFNVQD',
        'OTHEVOD',
      ]);
      expect(
        [
          for (final w in p.placed)
            (w.word, w.start.x, w.start.y, w.direction.index),
        ],
        [
          ('ALPHA', 1, 4, 3),
          ('BRAVO', 5, 4, 3),
          ('ECHO', 0, 3, 1),
          ('DELTA', 2, 4, 3),
          ('GOLF', 6, 1, 1),
        ],
      );
    });
    test('words that do not fit are skipped, in the order given', () {
      final p = _gen(
        size: 4,
        words: ['ABCD', 'EFGH', 'IJKL', 'MNOP', 'QRST'],
        alphabet: 'ABCDEFGHIJKLMNOPQRST',
        seed: 5,
        maxAttempts: 3,
      );
      expect(_rows(p), ['DASI', 'EBMJ', 'OCSK', 'IDDL']);
      expect([for (final w in p.placed) w.word], ['ABCD', 'IJKL']);
      expect(p.skipped, ['EFGH', 'MNOP', 'QRST']);
    });
  });

  group('properties', () {
    test('every placed word reads back, stays inside, and nothing is lost', () {
      for (var seed = 0; seed < 60; seed++) {
        for (final dirs in [4, 8]) {
          final words = [
            'SUN',
            'MOON',
            'STAR',
            'COMET',
            'EARTH',
            'MARS',
            'VENUS',
          ];
          final p = _gen(size: 8, words: words, seed: seed, directions: dirs);
          final tag = 'seed $seed dirs $dirs';
          for (final w in p.placed) {
            expect(_read(p, w), w.word, reason: tag);
            for (final c in w.cells) {
              expect(p.grid.contains(c), isTrue, reason: tag);
            }
            if (dirs == 4) {
              expect(w.direction.index, lessThan(4), reason: tag);
            }
          }
          expect(p.placed.length + p.skipped.length, words.length, reason: tag);
          expect(
            {...p.placed.map((w) => w.word), ...p.skipped},
            words.toSet(),
            reason: tag,
          );
          final order = p.placed.map((w) => words.indexOf(w.word)).toList();
          expect(
            order,
            [...order]..sort(),
            reason: 'placed keeps the given order',
          );
          expect([
            for (final w in p.skipped) words.indexOf(w),
          ], [for (final w in p.skipped) words.indexOf(w)]..sort());
          for (final row in _rows(p)) {
            for (final ch in row.split('')) {
              expect(_az.contains(ch), isTrue, reason: tag);
            }
          }
        }
      }
    });

    test('a roomy board places everything', () {
      for (var seed = 0; seed < 30; seed++) {
        final p = _gen(
          size: 12,
          words: ['ONE', 'TWO', 'THREE', 'FOUR', 'FIVE'],
          seed: seed,
        );
        expect(p.skipped, isEmpty, reason: 'seed $seed');
      }
    });

    test('crossings happen and share a letter', () {
      // A tiny alphabet and a small board force words to cross.
      var crossings = 0;
      for (var seed = 0; seed < 40; seed++) {
        final p = _gen(
          size: 5,
          words: ['ABABA', 'BABAB', 'AABBA', 'BBAAB'],
          alphabet: 'AB',
          seed: seed,
        );
        final used = <GridPoint>{};
        for (final w in p.placed) {
          expect(_read(p, w), w.word);
          for (final c in w.cells) {
            if (!used.add(c)) crossings++;
          }
        }
      }
      expect(crossings, greaterThan(0));
    });

    test('the same arguments give the same board; other seeds differ', () {
      final a = _rows(_gen(seed: 11));
      expect(_rows(_gen(seed: 11)), a);
      expect(
        {for (var s = 0; s < 10; s++) _rows(_gen(seed: s)).join()}.length,
        greaterThan(5),
      );
    });

    test(
      'the filler uses only the alphabet, and every letter of it can show up',
      () {
        final seen = <String>{};
        for (var seed = 0; seed < 30; seed++) {
          seen.addAll(
            _rows(
              _gen(size: 10, words: ['AB'], alphabet: 'ABXYZ', seed: seed),
            ).join().split(''),
          );
        }
        expect(seen, {'A', 'B', 'X', 'Y', 'Z'});
      },
    );

    test('words order does not change what is placed first: longest wins', () {
      final p = _gen(
        size: 4,
        words: ['AB', 'ABCD'],
        alphabet: 'ABCDEFGH',
        seed: 3,
        maxAttempts: 1,
      );
      expect(p.placed.map((w) => w.word), contains('ABCD'));
    });

    test('letters are code points: accents, Japanese and emoji', () {
      const alphabet = 'aàáảãạâấbcdđeêfghiklmnoôơpqrstuưvxy';
      final p = _gen(
        size: 8,
        words: ['việt', 'đẹp'],
        alphabet: 'việtđẹp$alphabet'.split('').toSet().join(),
        seed: 4,
      );
      for (final w in p.placed) {
        expect(_read(p, w), w.word);
      }
      final jp = _gen(
        size: 6,
        words: ['さくら', 'ねこ'],
        alphabet: 'さくらねこいぬ',
        seed: 2,
      );
      expect(jp.skipped, isEmpty);
      for (final w in jp.placed) {
        expect(_read(jp, w), w.word);
      }
      final emoji = _gen(size: 5, words: ['😀😁'], alphabet: '😀😁😂', seed: 1);
      expect(_read(emoji, emoji.placed.single), '😀😁');
      expect(emoji.placed.single.cells.length, 2);
    });
  });
}
