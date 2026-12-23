import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/block_puzzle_engine.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

List<GridPoint> _cells(List<(int, int)> xy) => [
  for (final (x, y) in xy) GridPoint(x, y),
];

// 0 single, 1 horizontal I3, 2 vertical I3, 3 square, 4 small L.
final _pieces = <List<GridPoint>>[
  _cells([(0, 0)]),
  _cells([(0, 0), (1, 0), (2, 0)]),
  _cells([(0, 0), (0, 1), (0, 2)]),
  _cells([(0, 0), (1, 0), (0, 1), (1, 1)]),
  _cells([(0, 0), (0, 1), (1, 1)]),
];

SdkResult<BlockPuzzleEngine> _raw({
  int width = 8,
  int height = 8,
  List<List<GridPoint>>? pieces,
  int seed = 1,
}) => BlockPuzzleEngine.create(
  width: width,
  height: height,
  pieces: pieces ?? _pieces,
  seed: seed,
);

BlockPuzzleEngine _make({
  int width = 8,
  int height = 8,
  List<List<GridPoint>>? pieces,
  int seed = 1,
}) =>
    (_raw(width: width, height: height, pieces: pieces, seed: seed)
            as SdkSuccess<BlockPuzzleEngine>)
        .value;

BlockPlacement _place(BlockPuzzleEngine e, int slot, int x, int y) =>
    (e.place(slot, GridPoint(x, y)) as SdkSuccess<BlockPlacement>).value;

void _invalid(
  SdkResult<Object?> r, [
  SdkErrorKind kind = SdkErrorKind.validation,
]) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, kind);
}

// An exact state on a board of the given size, through restore.
BlockPuzzleEngine _crafted({
  int width = 4,
  int height = 4,
  List<int> cells = const [],
  List<int?> hand = const [0, 0, 0],
  int streak = 0,
  int? placements,
  int rngState = 0,
}) {
  // A real game has placed exactly as many pieces of the hand as are missing
  // from it, plus whole hands of three.
  final taken = hand.where((p) => p == null).length;
  final e = _make(width: width, height: height);
  final r = e.restore({
    'width': width,
    'height': height,
    'seed': 1,
    'pieceCount': _pieces.length,
    'cells': cells,
    'hand': hand,
    'rngState': rngState,
    'streak': streak,
    'placements': placements ?? taken,
  });
  expect(r.isSuccess, isTrue, reason: 'crafted state must be valid: $r');
  return e;
}

List<int> _hand(BlockPuzzleEngine e) => [
  for (var s = 0; s < 3; s++) e.handPiece(s) ?? -1,
];

Set<int> _filled(BlockPuzzleEngine e) => {
  for (var y = 0; y < e.height; y++)
    for (var x = 0; x < e.width; x++)
      if (e.isFilled(GridPoint(x, y))) y * e.width + x,
};

void main() {
  group('settings', () {
    test('board sides 4..16 and bad pieces are validation failures', () {
      for (final bad in [3, 17, 0, -1]) {
        _invalid(_raw(width: bad));
        _invalid(_raw(height: bad));
      }
      expect(_raw(width: 4, height: 4).isSuccess, isTrue);
      expect(_raw(width: 16, height: 16).isSuccess, isTrue);
      _invalid(_raw(pieces: const []));
      _invalid(_raw(pieces: [for (var i = 0; i < 33; i++) _pieces[0]]));
      expect(
        _raw(pieces: [for (var i = 0; i < 32; i++) _pieces[0]]).isSuccess,
        isTrue,
      );
      _invalid(_raw(pieces: [const []]));
      _invalid(
        _raw(
          pieces: [
            _cells([(0, 0), (0, 0)]),
          ],
        ),
      ); // repeated cell
      _invalid(
        _raw(
          pieces: [
            _cells([(1, 0), (2, 0)]),
          ],
        ),
      ); // not at column 0
      _invalid(
        _raw(
          pieces: [
            _cells([(0, 1), (1, 1)]),
          ],
        ),
      ); // not at row 0
      _invalid(
        _raw(
          pieces: [
            _cells([(-1, 0), (0, 0)]),
          ],
        ),
      );
      _invalid(
        _raw(
          pieces: [
            _cells([(0, -1), (0, 0)]),
          ],
        ),
      );
      _invalid(
        _raw(
          pieces: [
            _cells([(0, 0), (5, 0)]),
          ],
        ),
      ); // wider than 5
      _invalid(
        _raw(
          pieces: [
            _cells([(0, 0), (0, 5)]),
          ],
        ),
      ); // taller than 5
      final five = _cells([(0, 0), (1, 0), (2, 0), (3, 0), (4, 0)]);
      expect(_raw(pieces: [five]).isSuccess, isTrue);
      _invalid(_raw(width: 4, height: 8, pieces: [five])); // wider than board
      _invalid(
        _raw(
          width: 8,
          height: 4,
          pieces: [
            _cells([(0, 0), (0, 4)]),
          ],
        ),
      );
      final full = [
        for (var y = 0; y < 5; y++)
          for (var x = 0; x < 5; x++) GridPoint(x, y),
      ];
      expect(_raw(pieces: [full]).isSuccess, isTrue);
    });

    test('any seed is accepted and a new game is empty and playing', () {
      for (final s in [0, -1, 1 << 40, -9999999999]) {
        final e = _make(seed: s);
        expect(_filled(e), isEmpty);
        expect(e.status, BlockPuzzleStatus.playing);
        expect(e.streak, 0);
        expect(e.placements, 0);
        expect(_hand(e).every((p) => p >= 0 && p < 5), isTrue);
      }
    });

    test('the piece list is copied and read-only', () {
      final source = [
        _cells([(0, 0), (1, 0)]),
      ];
      final e = _make(pieces: source);
      source[0].add(const GridPoint(2, 0));
      expect(e.piece(0).length, 2);
      expect(
        () => e.piece(0).add(const GridPoint(0, 1)),
        throwsUnsupportedError,
      );
      expect(() => e.piece(1), throwsRangeError);
      expect(() => e.piece(-1), throwsRangeError);
      expect(e.pieceCount, 1);
    });
  });

  group('dealing', () {
    test('hands match an independent computation of the generator', () {
      // Worked out in Python from the SeededRandom recipe: three nextInt(count)
      // draws per hand.
      final cases = [
        (
          1,
          5,
          [
            [1, 2, 0],
            [3, 0, 0],
            [2, 4, 3],
          ],
        ),
        (
          -7,
          5,
          [
            [1, 4, 3],
            [0, 3, 0],
            [3, 3, 4],
          ],
        ),
      ];
      for (final (seed, count, hands) in cases) {
        final e = _make(seed: seed);
        expect(count, e.pieceCount);
        for (var round = 0; round < hands.length; round++) {
          expect(_hand(e), hands[round], reason: 'seed $seed round $round');
          // Place each piece on the first spot where it fits; the hands do not
          // depend on the board.
          for (var slot = 0; slot < 3; slot++) {
            var placed = false;
            for (var y = 0; y < 8 && !placed; y++) {
              for (var x = 0; x < 8 && !placed; x++) {
                if (e.canPlace(slot, GridPoint(x, y))) {
                  _place(e, slot, x, y);
                  placed = true;
                }
              }
            }
            expect(placed, isTrue);
          }
        }
      }
    });

    test('a new hand comes only after the third piece is placed', () {
      final e = _make();
      final first = _hand(e);
      _place(e, 0, 0, 0);
      expect(e.handPiece(0), isNull);
      expect([e.handPiece(1), e.handPiece(2)], [first[1], first[2]]);
      final r1 = _place(e, 2, 4, 0);
      expect(r1.dealtNewHand, isFalse);
      expect(e.handPiece(2), isNull);
      final r2 = _place(e, 1, 0, 4);
      expect(r2.dealtNewHand, isTrue);
      expect(_hand(e).every((p) => p >= 0), isTrue);
      expect(e.placements, 3);
    });

    test('the same settings give the same game; other seeds differ', () {
      String run(int seed) {
        final e = _make(seed: seed);
        final out = <int>[];
        for (var i = 0; i < 30 && e.status == BlockPuzzleStatus.playing; i++) {
          out.addAll(_hand(e));
          for (var s = 0; s < 3; s++) {
            if (e.handPiece(s) == null) continue;
            outer:
            for (var y = 0; y < 8; y++) {
              for (var x = 0; x < 8; x++) {
                if (e.canPlace(s, GridPoint(x, y))) {
                  _place(e, s, x, y);
                  break outer;
                }
              }
            }
          }
        }
        return out.join(',');
      }

      expect(run(11), run(11));
      expect({for (var s = 0; s < 8; s++) run(s)}.length, greaterThan(4));
    });
  });

  group('placing', () {
    test('placed cells are reported and filled; the piece leaves the hand', () {
      final e = _crafted(hand: [4, 0, 0]);
      final r = _place(e, 0, 1, 1);
      expect(r.placedCells, _cells([(1, 1), (1, 2), (2, 2)]));
      expect(_filled(e), {5, 9, 10});
      expect(r.clearedRows, isEmpty);
      expect(r.clearedColumns, isEmpty);
      expect(r.clearedCells, isEmpty);
      expect(r.streak, 0);
      expect(e.handPiece(0), isNull);
      expect(e.placements, 1);
    });

    test('a full row clears and reports the cells', () {
      final e = _crafted(cells: [0, 1, 2], hand: [0, 0, 0]);
      final r = _place(e, 0, 3, 0);
      expect(r.clearedRows, [0]);
      expect(r.clearedColumns, isEmpty);
      expect(r.clearedCells, _cells([(0, 0), (1, 0), (2, 0), (3, 0)]));
      expect(_filled(e), isEmpty);
      expect(r.streak, 1);
      expect(e.streak, 1);
    });

    test('a full column clears', () {
      final e = _crafted(cells: [3, 7, 11], hand: [0, 0, 0]);
      final r = _place(e, 0, 3, 3);
      expect(r.clearedRows, isEmpty);
      expect(r.clearedColumns, [3]);
      expect(r.clearedCells.length, 4);
      expect(_filled(e), isEmpty);
    });

    test('a row and a column clear together, the shared cell counted once', () {
      // Row 0 and column 0 full except the corner.
      final e = _crafted(cells: [1, 2, 3, 4, 8, 12], hand: [0, 0, 0]);
      final r = _place(e, 0, 0, 0);
      expect(r.clearedRows, [0]);
      expect(r.clearedColumns, [0]);
      expect(r.clearedCells.length, 7);
      expect(_filled(e), isEmpty);
    });

    test('two rows clear at once, in ascending order', () {
      // A square fills the last two cells of rows 1 and 2 when rows are
      // otherwise full.
      final e = _crafted(cells: [4, 5, 8, 9, 0], hand: [3, 0, 0]);
      final r = _place(e, 0, 2, 1);
      expect(r.clearedRows, [1, 2]);
      expect(_filled(e), {0});
    });

    test('cells that are not on a full line stay', () {
      final e = _crafted(cells: [0, 1, 2, 5], hand: [0, 0, 0]);
      _place(e, 0, 3, 0);
      expect(_filled(e), {5});
    });

    test('the streak counts consecutive clearing placements', () {
      final e = _crafted(cells: [0, 1, 2, 4, 5, 6], hand: [0, 0, 0]);
      expect(_place(e, 0, 3, 0).streak, 1);
      expect(_place(e, 1, 3, 1).streak, 2);
      expect(e.streak, 2);
      final miss = _place(e, 2, 0, 3);
      expect(miss.streak, 0);
      expect(e.streak, 0);
      expect(e.placements, 3);
    });

    test('illegal placements are validation failures and change nothing', () {
      final e = _crafted(cells: [5], hand: [4, null, 0]);
      final before = jsonEncode(e.toJson());
      for (final (slot, x, y) in [
        (0, -1, 0), (0, 0, -1), (0, 3, 0), (0, 0, 3), (0, 4, 4), // off board
        (0, 0, 0), // overlaps cell 5 through the L's (1,1)
        (1, 0, 0), // empty slot
        (3, 0, 0), (-1, 0, 0), // bad slot
      ]) {
        _invalid(e.place(slot, GridPoint(x, y)));
        expect(jsonEncode(e.toJson()), before, reason: '$slot $x $y');
      }
      expect(e.canPlace(0, const GridPoint(2, 2)), isTrue);
      expect(e.canPlace(0, const GridPoint(0, 0)), isFalse);
      expect(e.canPlace(1, const GridPoint(0, 0)), isFalse);
      expect(e.canPlace(7, const GridPoint(0, 0)), isFalse);
    });

    test('the last legal origin on every edge is accepted', () {
      final e = _crafted(hand: [3, 4, 1]);
      expect(
        e.canPlace(0, const GridPoint(2, 2)),
        isTrue,
      ); // 2x2 touches corner
      expect(e.canPlace(0, const GridPoint(3, 2)), isFalse);
      expect(e.canPlace(0, const GridPoint(2, 3)), isFalse);
      expect(e.canPlace(2, const GridPoint(1, 3)), isTrue); // I3 flat
      expect(e.canPlace(2, const GridPoint(2, 3)), isFalse);
    });
  });

  group('losing', () {
    test('a board with no room for any piece in hand is lost', () {
      // 4x4 filled except the diagonal 0, 5, 10, 15: every row and column keeps a
      // hole (so nothing is full), and no hole touches another, so only a single
      // fits. Hand: square, L, I3.
      final cells = [
        for (var i = 0; i < 16; i++)
          if (i % 5 != 0) i,
      ];
      final e = _crafted(cells: cells, hand: [3, 4, 1]);
      expect(e.status, BlockPuzzleStatus.lost);
      _invalid(e.place(0, const GridPoint(0, 0)), SdkErrorKind.conflict);
    });

    test(
      'one piece that still fits keeps the game going, at the last spot',
      () {
        final cells = [
          for (var i = 0; i < 16; i++)
            if (i % 5 != 0) i,
        ];
        // Only the single fits (in any of the four diagonal holes), including
        // the very last cell of the board.
        final e = _crafted(cells: cells, hand: [0, 1, 3]);
        expect(e.status, BlockPuzzleStatus.playing);
        expect(e.canPlace(0, const GridPoint(3, 3)), isTrue);
        expect(e.canPlace(1, const GridPoint(0, 0)), isFalse);
        final lost = _crafted(cells: cells, hand: [null, 1, 3]);
        expect(lost.status, BlockPuzzleStatus.lost);
      },
    );

    test('a piece that fits only in the last column keeps the game going', () {
      // Holes (0,0) (1,1) (2,2) and the column (3,1) (3,2) (3,3): every row and
      // column keeps a hole, and the vertical I3 fits only at (3,1).
      const holes = {0, 5, 10, 7, 11, 15};
      final cells = [
        for (var i = 0; i < 16; i++)
          if (!holes.contains(i)) i,
      ];
      final e = _crafted(cells: cells, hand: [2, null, null]);
      expect(e.status, BlockPuzzleStatus.playing);
      expect(e.canPlace(0, const GridPoint(3, 1)), isTrue);
      expect(e.canPlace(0, const GridPoint(3, 0)), isFalse);
      final r = _place(e, 0, 3, 1);
      expect(r.placedCells, _cells([(3, 1), (3, 2), (3, 3)]));
    });

    test('placing the last piece can leave the game lost', () {
      // Fill so that after placing the single, the fresh hand cannot fit: the
      // board ends with exactly one hole shape the next hand cannot use.
      for (var seed = 0; seed < 40; seed++) {
        final e = _make(width: 4, height: 4, seed: seed);
        var guard = 0;
        while (e.status == BlockPuzzleStatus.playing && guard++ < 200) {
          var done = false;
          for (var s = 0; s < 3 && !done; s++) {
            if (e.handPiece(s) == null) continue;
            for (var y = 0; y < 4 && !done; y++) {
              for (var x = 0; x < 4 && !done; x++) {
                if (e.canPlace(s, GridPoint(x, y))) {
                  _place(e, s, x, y);
                  done = true;
                }
              }
            }
          }
        }
        expect(e.status, BlockPuzzleStatus.lost, reason: 'seed $seed');
        _invalid(e.place(0, const GridPoint(0, 0)), SdkErrorKind.conflict);
      }
    });
  });

  group('random play agrees with a separate model', () {
    test('board, cleared lines and status, over many seeded games', () {
      for (var seed = 0; seed < 40; seed++) {
        final w = 4 + seed % 6, h = 4 + (seed * 3) % 5;
        final e = _make(width: w, height: h, seed: seed);
        final model = List.generate(h, (_) => List.filled(w, false));
        final random = Random(seed);

        bool fits(int piece, int ox, int oy) {
          for (final c in _pieces[piece]) {
            final x = ox + c.x, y = oy + c.y;
            if (x < 0 || y < 0 || x >= w || y >= h || model[y][x]) return false;
          }
          return true;
        }

        bool anyFits() {
          for (var s = 0; s < 3; s++) {
            final p = e.handPiece(s);
            if (p == null) continue;
            for (var y = 0; y < h; y++) {
              for (var x = 0; x < w; x++) {
                if (fits(p, x, y)) return true;
              }
            }
          }
          return false;
        }

        for (var step = 0; step < 300; step++) {
          expect(
            e.status,
            anyFits() ? BlockPuzzleStatus.playing : BlockPuzzleStatus.lost,
            reason: 'seed $seed step $step',
          );
          final slot = random.nextInt(3);
          final ox = random.nextInt(w + 2) - 1, oy = random.nextInt(h + 2) - 1;
          final piece = e.handPiece(slot);
          final legal = piece != null && anyFits() && fits(piece, ox, oy);
          final r = e.place(slot, GridPoint(ox, oy));
          expect(r.isSuccess, legal, reason: 'seed $seed step $step');
          if (!legal) {
            if (!anyFits()) break;
            continue;
          }
          for (final c in _pieces[piece]) {
            model[oy + c.y][ox + c.x] = true;
          }
          final rows = [
            for (var y = 0; y < h; y++)
              if (model[y].every((v) => v)) y,
          ];
          final cols = [
            for (var x = 0; x < w; x++)
              if (List.generate(h, (y) => model[y][x]).every((v) => v)) x,
          ];
          for (final y in rows) {
            for (var x = 0; x < w; x++) {
              model[y][x] = false;
            }
          }
          for (final x in cols) {
            for (var y = 0; y < h; y++) {
              model[y][x] = false;
            }
          }
          final result = (r as SdkSuccess<BlockPlacement>).value;
          expect(result.clearedRows, rows, reason: 'seed $seed step $step');
          expect(result.clearedColumns, cols, reason: 'seed $seed step $step');
          expect(_filled(e), {
            for (var y = 0; y < h; y++)
              for (var x = 0; x < w; x++)
                if (model[y][x]) y * w + x,
          }, reason: 'seed $seed step $step');
        }
      }
    });
  });

  group('cells and slots off range', () {
    test('readers throw RangeError', () {
      final e = _make();
      expect(() => e.isFilled(const GridPoint(-1, 0)), throwsRangeError);
      expect(() => e.isFilled(const GridPoint(0, 8)), throwsRangeError);
      expect(() => e.isFilled(const GridPoint(8, 0)), throwsRangeError);
      expect(() => e.handPiece(3), throwsRangeError);
      expect(() => e.handPiece(-1), throwsRangeError);
      expect(e.isFilled(const GridPoint(7, 7)), isFalse);
    });
  });

  group('save and restore', () {
    BlockPuzzleEngine played() {
      final e = _make(seed: 5);
      for (var i = 0; i < 7; i++) {
        for (var s = 0; s < 3; s++) {
          if (e.handPiece(s) == null || e.status != BlockPuzzleStatus.playing) {
            continue;
          }
          var done = false;
          for (var y = 0; y < 8 && !done; y++) {
            for (var x = 0; x < 8 && !done; x++) {
              if (e.canPlace(s, GridPoint(x, y))) {
                _place(e, s, x, y);
                done = true;
              }
            }
          }
        }
      }
      return e;
    }

    test('a round trip through JSON gives the same game', () {
      final e = played();
      final json = jsonDecode(jsonEncode(e.toJson())) as Map<String, Object?>;
      final copy = _make(seed: 5);
      expect(copy.restore(json).isSuccess, isTrue);
      expect(jsonEncode(copy.toJson()), jsonEncode(e.toJson()));
      expect(_hand(copy), _hand(e));
      expect(_filled(copy), _filled(e));
      expect(copy.streak, e.streak);
      expect(copy.placements, e.placements);
      expect(copy.status, e.status);
    });

    test('a restored game plays on exactly like the original', () {
      final e = played();
      final copy = _make(seed: 5);
      copy.restore(e.toJson());
      for (var step = 0; step < 60; step++) {
        if (e.status != BlockPuzzleStatus.playing) break;
        var done = false;
        for (var s = 0; s < 3 && !done; s++) {
          if (e.handPiece(s) == null) continue;
          for (var y = 0; y < 8 && !done; y++) {
            for (var x = 0; x < 8 && !done; x++) {
              if (e.canPlace(s, GridPoint(x, y))) {
                final a = _place(e, s, x, y);
                final b = _place(copy, s, x, y);
                expect(b.clearedCells, a.clearedCells);
                expect(_hand(copy), _hand(e));
                done = true;
              }
            }
          }
        }
      }
      expect(jsonEncode(copy.toJson()), jsonEncode(e.toJson()));
    });

    test('restoring over a game in progress replaces everything', () {
      final saved = played().toJson();
      final e = _make(seed: 5);
      _place(e, 0, 0, 0);
      expect(e.restore(saved).isSuccess, isTrue);
      expect(jsonEncode(e.toJson()), jsonEncode(saved));
    });

    test('bad saves fail with validation and change nothing', () {
      final good = _crafted(cells: [0, 5], hand: [3, null, 0]).toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final bads = <Map<String, Object?>>[
        with_('width', 5), with_('width', '4'), with_('height', 5),
        with_('seed', 2), with_('seed', null), with_('pieceCount', 4),
        with_('pieceCount', null),
        {...good}..remove('width'),
        with_('cells', [0, 0]), with_('cells', [16]), with_('cells', [-1]),
        with_('cells', ['0']), with_('cells', 'x'), with_('cells', null),
        // a full row can never be left standing
        with_('cells', [0, 1, 2, 3]),
        // a full column too
        with_('cells', [0, 4, 8, 12]),
        with_('hand', [3, null]), with_('hand', [3, null, 0, 0]),
        with_('hand', [3, 5, 0]), with_('hand', [3, -1, 0]),
        with_('hand', [3, '1', 0]), with_('hand', 'x'), with_('hand', null),
        // an all-empty hand is never saved (a new one is dealt at once)
        with_('hand', [null, null, null]),
        with_('rngState', -1), with_('rngState', 4294967296),
        with_('rngState', '1'), with_('rngState', 1.5), with_('rngState', null),
        with_('streak', -1), with_('streak', '1'), with_('streak', null),
        with_('placements', -1), with_('placements', null),
        // the empty slots must match the placements (a new hand is dealt after
        // every third piece)
        {...good, 'placements': 0},
        {...good, 'placements': 2},
        {
          ...good,
          'hand': [null, null, 0],
          'placements': 1,
        },
        {
          ...good,
          'hand': [3, 0, 0],
          'placements': 1,
        },
        // the streak can never exceed the placements
        {...good, 'streak': 3, 'placements': 2},
        // a board with more filled cells than ten times the placements allows
        // is not checked: only structural rules are.
      ];
      for (final bad in bads) {
        final e = _make(width: 4, height: 4);
        final before = jsonEncode(e.toJson());
        _invalid(e.restore(bad));
        expect(jsonEncode(e.toJson()), before, reason: '$bad');
      }
      final e = _make(width: 4, height: 4);
      expect(e.restore(good).isSuccess, isTrue);
    });

    test('a hand-edited save cannot make the status lie', () {
      // The status is never read from the save.
      final cells = [
        for (var i = 0; i < 16; i++)
          if (i % 5 != 0) i,
      ];
      final e = _make(width: 4, height: 4);
      final json = _crafted(cells: cells, hand: [3, 4, 1]).toJson()
        ..['status'] = 'playing';
      expect(e.restore(json).isSuccess, isTrue);
      expect(e.status, BlockPuzzleStatus.lost);
    });
  });
}
