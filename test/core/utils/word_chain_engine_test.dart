import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/word_chain_engine.dart';

Grid<String> _board(List<String> rows) => Grid<String>.generate(
  rows.first.length,
  rows.length,
  (p) => rows[p.y][p.x],
);

SdkResult<WordChainEngine> _raw({
  Grid<String>? board,
  Set<String>? dictionary,
  int minLength = 3,
  int directions = 8,
}) => WordChainEngine.create(
  board: board ?? _board(['CAT', 'ODE', 'WSR']),
  dictionary: dictionary ?? {'CAT', 'COW', 'CODE', 'CODES', 'ODE', 'DOES'},
  minLength: minLength,
  directions: directions,
);

WordChainEngine _make({
  Grid<String>? board,
  Set<String>? dictionary,
  int minLength = 3,
  int directions = 8,
}) =>
    (_raw(
              board: board,
              dictionary: dictionary,
              minLength: minLength,
              directions: directions,
            )
            as SdkSuccess<WordChainEngine>)
        .value;

bool _select(WordChainEngine e, int x, int y) =>
    (e.select(GridPoint(x, y)) as SdkSuccess<bool>).value;

void _path(WordChainEngine e, List<(int, int)> cells) {
  for (final (x, y) in cells) {
    expect(_select(e, x, y), isTrue, reason: 'select $x,$y');
  }
}

void _invalid(SdkResult<Object?> r, [String? why]) {
  expect(r, isA<SdkFailure<Object?>>());
  final f = r as SdkFailure<Object?>;
  expect(f.kind, SdkErrorKind.validation);
  if (why != null) expect(f.message, contains(why));
}

void main() {
  group('settings', () {
    test('board sides are 2..12, cells are 1..4 characters', () {
      for (final bad in [1, 13, 40]) {
        _invalid(_raw(board: Grid<String>.filled(bad, 3, 'A')), 'board');
        _invalid(_raw(board: Grid<String>.filled(3, bad, 'A')), 'board');
      }
      expect(_raw(board: Grid<String>.filled(2, 2, 'A')).isSuccess, isTrue);
      expect(_raw(board: Grid<String>.filled(12, 12, 'A')).isSuccess, isTrue);
      _invalid(
        _raw(
          board: _board(['CAT', 'O.E', 'WSR'])..[const GridPoint(1, 1)] = '',
        ),
        'cell',
      );
      expect(
        _raw(
          board: _board(['CAT', 'ODE', 'WSR'])
            ..[const GridPoint(1, 1)] = 'QUIT',
        ).isSuccess,
        isTrue,
      );
      _invalid(
        _raw(
          board: _board(['CAT', 'ODE', 'WSR'])
            ..[const GridPoint(1, 1)] = 'QUITE',
        ),
        'cell',
      );
    });

    test('a cell may be a cluster, counted in code points', () {
      expect(
        _raw(
          board: _board(['CAT', 'ODE', 'WSR'])
            ..[const GridPoint(0, 0)] = '😀😀😀😀',
        ).isSuccess,
        isTrue,
      );
      _invalid(
        _raw(
          board: _board(['CAT', 'ODE', 'WSR'])
            ..[const GridPoint(0, 0)] = '😀😀😀😀😀',
        ),
        'cell',
      );
    });

    test('minLength 2..20, directions 4 or 8, dictionary bounds', () {
      _invalid(_raw(minLength: 1), 'minLength');
      _invalid(_raw(minLength: 21), 'minLength');
      expect(_raw(minLength: 2).isSuccess, isTrue);
      expect(_raw(minLength: 20).isSuccess, isTrue);
      for (final bad in [0, 3, 5, 6, 9]) {
        _invalid(_raw(directions: bad), 'directions');
      }
      expect(_raw(directions: 4).isSuccess, isTrue);
      _invalid(_raw(dictionary: {''}), 'dictionary');
      _invalid(_raw(dictionary: <String>{}), 'dictionary');
      _invalid(
        _raw(dictionary: {for (var i = 0; i < 200001; i++) 'w$i'}),
        'dictionary',
      );
      expect(
        _raw(dictionary: {for (var i = 0; i < 200000; i++) 'w$i'}).isSuccess,
        isTrue,
      );
    });

    test('the board and dictionary are copied', () {
      final grid = _board(['CAT', 'ODE', 'WSR']);
      final dict = {'CAT', 'COW'};
      final e = _make(board: grid, dictionary: dict);
      grid[const GridPoint(0, 0)] = 'X';
      dict.add('ODE');
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(e.word, 'CAT'); // the original board, not the edited one
      e.clear();
      _path(e, [(0, 1), (1, 1), (2, 1)]); // ODE: only in the edited dictionary
      expect(e.submit(), WordSubmitResult.notInDictionary);
    });
  });

  group('selecting', () {
    test(
      'cells chain through neighbours, with diagonals only in 8 directions',
      () {
        final e = _make();
        _path(e, [(0, 0), (1, 1)]); // C then the diagonal D
        expect(e.word, 'CD');
        final four = _make(directions: 4);
        _path(four, [(0, 0)]);
        expect(_select(four, 1, 1), isFalse); // diagonal refused
        expect(_select(four, 1, 0), isTrue);
        expect(four.word, 'CA');
      },
    );

    test('a far cell and a used cell are refused without change', () {
      final e = _make();
      _path(e, [(0, 0), (1, 0), (2, 0)]); // C A T, ending in a corner
      expect(_select(e, 0, 2), isFalse); // W is two columns and two rows away
      expect(_select(e, 0, 0), isFalse); // C is already in the chain
      expect(_select(e, 1, 0), isFalse); // so is A, in the middle
      expect(e.word, 'CAT');
      expect(e.path.length, 3);
    });

    test('tapping the last cell steps back one, only the last', () {
      final e = _make();
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(_select(e, 1, 0), isFalse); // a middle cell does nothing
      expect(e.word, 'CAT');
      expect(_select(e, 2, 0), isTrue);
      expect(e.word, 'CA');
      expect(_select(e, 1, 0), isTrue);
      expect(_select(e, 0, 0), isTrue);
      expect(e.path, isEmpty);
      expect(e.word, '');
      // Starting again from anywhere is fine.
      expect(_select(e, 2, 2), isTrue);
    });

    test('the first cell can be anywhere; a far second cell is refused', () {
      final e = _make();
      expect(_select(e, 2, 2), isTrue);
      expect(_select(e, 0, 0), isFalse);
      expect(e.word, 'R');
    });

    test('cells off the board are validation failures', () {
      final e = _make();
      for (final (x, y) in [(-1, 0), (0, -1), (3, 0), (0, 3), (9, 9)]) {
        _invalid(e.select(GridPoint(x, y)));
      }
      expect(e.path, isEmpty);
      expect(() => e.cellAt(const GridPoint(3, 0)), throwsRangeError);
      expect(e.cellAt(const GridPoint(2, 2)), 'R');
    });

    test('a cluster cell adds all its letters', () {
      final board = _board(['CAT', 'ODE', 'WSR'])
        ..[const GridPoint(1, 0)] = 'QU';
      final e = _make(board: board, dictionary: {'CQUT'});
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(e.word, 'CQUT');
      expect(e.submit(), WordSubmitResult.accepted);
    });

    test('path is read-only', () {
      final e = _make();
      _path(e, [(0, 0)]);
      expect(() => e.path.add(const GridPoint(1, 0)), throwsUnsupportedError);
    });
  });

  group('submitting', () {
    test('accepted words are listed once and clear the path', () {
      final e = _make();
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(e.submit(), WordSubmitResult.accepted);
      expect(e.foundWords, ['CAT']);
      expect(e.path, isEmpty);
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(e.submit(), WordSubmitResult.alreadyFound);
      expect(e.path.length, 3); // left for the player to change
      expect(e.foundWords, ['CAT']);
    });

    test(
      'too short, empty, and not in the dictionary leave the path alone',
      () {
        final e = _make();
        expect(e.submit(), WordSubmitResult.tooShort); // empty
        _path(e, [(0, 0), (1, 0)]);
        expect(e.submit(), WordSubmitResult.tooShort);
        expect(e.path.length, 2);
        _select(e, 2, 0);
        _select(e, 2, 1);
        expect(e.word, 'CATE');
        expect(e.submit(), WordSubmitResult.notInDictionary);
        expect(e.path.length, 4);
        expect(e.foundWords, isEmpty);
      },
    );

    test(
      'minLength counts cells, so a short word of long cells still passes',
      () {
        final board = _board(['CAT', 'ODE', 'WSR'])
          ..[const GridPoint(0, 0)] = 'QU'
          ..[const GridPoint(1, 0)] = 'IT';
        final e = _make(board: board, dictionary: {'QUIT'}, minLength: 2);
        _path(e, [(0, 0), (1, 0)]);
        expect(e.submit(), WordSubmitResult.accepted);
        final strict = _make(board: board, dictionary: {'QUIT'}, minLength: 3);
        _path(strict, [(0, 0), (1, 0)]);
        expect(strict.submit(), WordSubmitResult.tooShort);
      },
    );

    test('words match exactly: no case folding, accents stay as given', () {
      final board = _board(['cát', 'odê', 'wsr']);
      final e = _make(board: board, dictionary: {'cát', 'CÁT', 'cat'});
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      expect(e.word, 'cát');
      expect(e.submit(), WordSubmitResult.accepted);
      final f = _make(board: board, dictionary: {'CÁT', 'cat'});
      _path(f, [(0, 0), (1, 0), (2, 0)]);
      expect(f.submit(), WordSubmitResult.notInDictionary);
    });

    test('clear drops the path but keeps the found words', () {
      final e = _make();
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      e.submit();
      _path(e, [(0, 1), (1, 1)]);
      e.clear();
      expect(e.path, isEmpty);
      expect(e.foundWords, ['CAT']);
    });

    test('found words list is read-only', () {
      final e = _make();
      expect(() => e.foundWords.add('X'), throwsUnsupportedError);
    });
  });

  group('against a plain model', () {
    test('random play on random boards', () {
      final letters = 'ABCDE'.split('');
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        final w = 2 + random.nextInt(4), h = 2 + random.nextInt(4);
        final cells = [
          for (var i = 0; i < w * h; i++)
            random.nextInt(6) == 0 ? 'QU' : letters[random.nextInt(5)],
        ];
        final dirs = random.nextBool() ? 4 : 8;
        final minLen = 2 + random.nextInt(3);
        final dict = {
          for (var i = 0; i < 40; i++)
            [
              for (var k = 0; k < 2 + random.nextInt(4); k++)
                cells[random.nextInt(cells.length)],
            ].join(),
        };
        final e = _make(
          board: Grid<String>.generate(w, h, (p) => cells[p.y * w + p.x]),
          dictionary: dict,
          minLength: minLen,
          directions: dirs,
        );
        final path = <int>[];
        final found = <String>[];
        bool adjacent(int a, int b) {
          final dx = (a % w - b % w).abs(), dy = (a ~/ w - b ~/ w).abs();
          return dirs == 8 ? dx <= 1 && dy <= 1 : dx + dy == 1;
        }

        for (var step = 0; step < 200; step++) {
          final tag = 'seed $seed step $step';
          final action = random.nextInt(10);
          if (action < 7) {
            final i = random.nextInt(w * h);
            bool changed;
            if (path.isNotEmpty && path.last == i) {
              path.removeLast();
              changed = true;
            } else if (path.contains(i)) {
              changed = false;
            } else if (path.isEmpty || adjacent(path.last, i)) {
              path.add(i);
              changed = true;
            } else {
              changed = false;
            }
            expect(_select(e, i % w, i ~/ w), changed, reason: tag);
          } else if (action < 9) {
            final word = path.map((i) => cells[i]).join();
            final expected = path.length < minLen
                ? WordSubmitResult.tooShort
                : found.contains(word)
                ? WordSubmitResult.alreadyFound
                : !dict.contains(word)
                ? WordSubmitResult.notInDictionary
                : WordSubmitResult.accepted;
            expect(e.submit(), expected, reason: tag);
            if (expected == WordSubmitResult.accepted) {
              found.add(word);
              path.clear();
            }
          } else {
            e.clear();
            path.clear();
          }
          expect([for (final p in e.path) p.y * w + p.x], path, reason: tag);
          expect(e.word, path.map((i) => cells[i]).join(), reason: tag);
          expect(e.foundWords, found, reason: tag);
        }
      }
    });
  });

  group('save and restore', () {
    WordChainEngine played() {
      final e = _make();
      _path(e, [(0, 0), (1, 0), (2, 0)]);
      e.submit();
      _path(e, [(0, 0), (0, 1)]);
      return e;
    }

    test('a round trip through JSON gives the same game', () {
      final e = played();
      final json = jsonDecode(jsonEncode(e.toJson())) as Map<String, Object?>;
      final copy = _make();
      expect(copy.restore(json).isSuccess, isTrue);
      expect(jsonEncode(copy.toJson()), jsonEncode(e.toJson()));
      expect(copy.word, 'CO');
      expect(copy.foundWords, ['CAT']);
      expect(_select(copy, 1, 1), isTrue);
      expect(copy.word, 'COD');
    });

    test('restoring over a game in progress replaces everything', () {
      final saved = played().toJson();
      final e = _make();
      _path(e, [(2, 2)]);
      expect(e.restore(saved).isSuccess, isTrue);
      expect(jsonEncode(e.toJson()), jsonEncode(saved));
    });

    test('bad saves fail with validation and change nothing', () {
      final good = played().toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final bads = <Map<String, Object?>>[
        with_('width', 4), with_('height', 4), with_('width', '3'),
        with_('minLength', 4),
        with_('directions', 4),
        with_('directions', null),
        with_('cells', ['C', 'A', 'T', 'O', 'D', 'E', 'W', 'S', 'X']),
        with_('cells', ['C']), with_('cells', 'x'), with_('cells', null),
        with_('path', [0, 0]), with_('path', [0, 8]), with_('path', [0, 9]),
        with_('path', [-1]),
        with_('path', [9]),
        with_('path', [50]), with_('path', ['0']), with_('path', 'x'),
        with_('path', null),
        // not next to each other: cell 0 then cell 8
        with_('path', [0, 8]),
        with_('found', ['CAT', 'CAT']), with_('found', ['XYZ']),
        with_('found', [3]), with_('found', ['']), with_('found', 'x'),
        with_('found', null),
        {...good}..remove('path'),
        {...good}..remove('found'),
      ];
      for (final bad in bads) {
        final e = _make();
        _path(e, [(2, 2)]);
        final before = jsonEncode(e.toJson());
        _invalid(e.restore(bad));
        expect(jsonEncode(e.toJson()), before, reason: '$bad');
      }
      final e = _make();
      expect(e.restore(good).isSuccess, isTrue);
    });

    test('a save of the four-direction game does not fit the eight one', () {
      final four = _make(directions: 4);
      _path(four, [(0, 0), (1, 0)]);
      _invalid(_make().restore(four.toJson()));
    });

    test('a diagonal step saved from an 8-direction game is refused in 4', () {
      final eight = _make();
      _path(eight, [(0, 0), (1, 1)]);
      final json = eight.toJson()..['directions'] = 4;
      _invalid(_make(directions: 4).restore(json));
    });
  });
}
