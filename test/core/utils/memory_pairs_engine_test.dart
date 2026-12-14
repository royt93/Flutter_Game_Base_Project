import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/memory_pairs_engine.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

MemoryFlipResult _flip(MemoryPairsEngine e, int i) =>
    (e.flip(i) as SdkSuccess<MemoryFlipResult>).value;

// The layout, read through the public API: a fresh game per card, so the one
// flip never meets a second card.
List<int> _layout(int pairs, int seed) => [
  for (var i = 0; i < pairs * 2; i++)
    (() {
      final e = MemoryPairsEngine(pairs: pairs, seed: seed);
      _flip(e, i);
      return e.valueAt(i)!;
    })(),
];

void _invalid(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

void main() {
  group('settings', () {
    test('pairs must be 2..50', () {
      for (final bad in [-1, 0, 1, 51, 100]) {
        expect(
          () => MemoryPairsEngine(pairs: bad, seed: 1),
          throwsArgumentError,
          reason: '$bad',
        );
      }
      expect(MemoryPairsEngine(pairs: 2, seed: 1).cardCount, 4);
      expect(MemoryPairsEngine(pairs: 50, seed: 1).cardCount, 100);
    });

    test('a new game is face down, with no tries and not won', () {
      final e = MemoryPairsEngine(pairs: 5, seed: 9);
      expect(e.attempts, 0);
      expect(e.matchedPairs, 0);
      expect(e.isWon, isFalse);
      expect(e.awaitingResolve, isFalse);
      for (var i = 0; i < 10; i++) {
        expect(e.stateAt(i), MemoryCardState.hidden);
        expect(e.valueAt(i), isNull);
      }
    });

    test('any seed is accepted', () {
      for (final s in [0, -1, -9999999999, 1 << 40, 0x7FFFFFFFFFFFFFFF]) {
        expect(MemoryPairsEngine(pairs: 3, seed: s).cardCount, 6);
      }
    });
  });

  group('layout', () {
    test('matches an independent computation of the shuffle', () {
      // Worked out separately in Python (Fisher-Yates from the end, drawing
      // from the SeededRandom recipe).
      expect(_layout(2, 1), [0, 1, 1, 0]);
      expect(_layout(2, 4), [0, 1, 1, 0]);
      expect(_layout(2, 5), [1, 0, 1, 0]);
      expect(_layout(2, 8), [0, 1, 0, 1]);
      expect(_layout(8, 1), [0, 4, 7, 1, 0, 2, 5, 5, 6, 7, 2, 3, 1, 6, 3, 4]);
      expect(_layout(8, -3), [3, 1, 0, 3, 5, 2, 6, 4, 5, 0, 6, 7, 7, 2, 1, 4]);
      expect(_layout(6, 123456789), [2, 3, 2, 3, 5, 1, 4, 4, 0, 0, 1, 5]);
      expect(_layout(50, 42).sublist(0, 12), [
        33,
        19,
        5,
        33,
        5,
        9,
        15,
        18,
        36,
        21,
        30,
        6,
      ]);
      expect(_layout(50, 42).sublist(88), [
        46,
        11,
        26,
        37,
        30,
        4,
        18,
        48,
        27,
        35,
        1,
        41,
      ]);
    });

    test('every value is on exactly two cards', () {
      final random = Random(5);
      for (var n = 0; n < 40; n++) {
        final pairs = 2 + random.nextInt(49);
        final layout = _layout(pairs, random.nextInt(1 << 30));
        for (var v = 0; v < pairs; v++) {
          expect(layout.where((x) => x == v).length, 2, reason: '$pairs');
        }
      }
    });

    test('same settings give the same board; seeds differ', () {
      expect(_layout(10, 7), _layout(10, 7));
      expect(
        {for (var s = 0; s < 10; s++) _layout(10, s).join(',')}.length,
        greaterThan(5),
      );
    });

    test('values are hidden until a card is face up', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1); // [0, 1, 1, 0]
      _flip(e, 1);
      expect(e.valueAt(1), 1);
      expect(e.valueAt(0), isNull);
      expect(e.stateAt(1), MemoryCardState.open);
    });
  });

  group('playing', () {
    // Layout for pairs 2, seed 1 is [0, 1, 1, 0].
    test('a match keeps both cards, counts one try, and a full board wins', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      expect(_flip(e, 0), MemoryFlipResult.firstOpened);
      expect(e.attempts, 0);
      expect(_flip(e, 3), MemoryFlipResult.matched);
      expect(e.attempts, 1);
      expect(e.matchedPairs, 1);
      expect(e.stateAt(0), MemoryCardState.matched);
      expect(e.stateAt(3), MemoryCardState.matched);
      expect(e.valueAt(0), 0);
      expect(e.isWon, isFalse);
      expect(_flip(e, 1), MemoryFlipResult.firstOpened);
      expect(_flip(e, 2), MemoryFlipResult.matched);
      expect(e.isWon, isTrue);
      expect(e.attempts, 2);
    });

    test('a mismatch blocks flipping until it is resolved', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      _flip(e, 0);
      expect(_flip(e, 1), MemoryFlipResult.mismatch);
      expect(e.attempts, 1);
      expect(e.awaitingResolve, isTrue);
      expect(e.stateAt(0), MemoryCardState.open);
      expect(e.stateAt(1), MemoryCardState.open);
      expect(_flip(e, 2), MemoryFlipResult.ignored);
      expect(_flip(e, 3), MemoryFlipResult.ignored);
      expect(e.attempts, 1);
      expect(e.stateAt(2), MemoryCardState.hidden);
      expect(e.resolveMismatch(), isTrue);
      expect(e.awaitingResolve, isFalse);
      expect(e.stateAt(0), MemoryCardState.hidden);
      expect(e.stateAt(1), MemoryCardState.hidden);
      expect(e.valueAt(0), isNull);
      expect(e.resolveMismatch(), isFalse);
      expect(_flip(e, 2), MemoryFlipResult.firstOpened);
    });

    test('resolveMismatch does nothing with zero or one card open', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      expect(e.resolveMismatch(), isFalse);
      _flip(e, 0);
      expect(e.resolveMismatch(), isFalse);
      expect(e.stateAt(0), MemoryCardState.open);
    });

    test('an open or matched card cannot be flipped again', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      _flip(e, 0);
      expect(_flip(e, 0), MemoryFlipResult.ignored);
      expect(e.attempts, 0);
      expect(_flip(e, 3), MemoryFlipResult.matched);
      expect(_flip(e, 0), MemoryFlipResult.ignored);
      expect(_flip(e, 3), MemoryFlipResult.ignored);
      expect(e.attempts, 1);
    });

    test('nothing can be flipped once the game is won', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      for (final i in [0, 3, 1, 2]) {
        _flip(e, i);
      }
      expect(e.isWon, isTrue);
      for (var i = 0; i < 4; i++) {
        expect(_flip(e, i), MemoryFlipResult.ignored);
      }
      expect(e.attempts, 2);
    });

    test('cards off the board', () {
      final e = MemoryPairsEngine(pairs: 3, seed: 1);
      _invalid(e.flip(-1));
      _invalid(e.flip(6));
      expect(() => e.stateAt(-1), throwsRangeError);
      expect(() => e.stateAt(6), throwsRangeError);
      expect(() => e.valueAt(-1), throwsRangeError);
      expect(() => e.valueAt(6), throwsRangeError);
      expect(e.stateAt(5), MemoryCardState.hidden);
      expect(e.attempts, 0);
    });

    test('random play agrees with a separate model', () {
      for (var seed = 0; seed < 60; seed++) {
        final pairs = 2 + seed % 7;
        final layout = _layout(pairs, seed);
        final e = MemoryPairsEngine(pairs: pairs, seed: seed);
        final random = Random(seed);
        final hidden = {for (var i = 0; i < pairs * 2; i++) i};
        final up = <int>[];
        var tries = 0, found = 0;
        for (var step = 0; step < 400; step++) {
          if (random.nextInt(5) == 0) {
            final had = up.length == 2;
            expect(e.resolveMismatch(), had);
            if (had) {
              hidden.addAll(up);
              up.clear();
            }
            continue;
          }
          final i = random.nextInt(pairs * 2);
          final want = up.length == 2 || !hidden.contains(i)
              ? MemoryFlipResult.ignored
              : up.isEmpty
              ? MemoryFlipResult.firstOpened
              : layout[up.first] == layout[i]
              ? MemoryFlipResult.matched
              : MemoryFlipResult.mismatch;
          expect(_flip(e, i), want, reason: 'seed $seed step $step');
          if (want != MemoryFlipResult.ignored) {
            hidden.remove(i);
            up.add(i);
            if (want != MemoryFlipResult.firstOpened) tries++;
            if (want == MemoryFlipResult.matched) {
              found++;
              up.clear();
            }
          }
          expect(e.attempts, tries);
          expect(e.matchedPairs, found);
          expect(e.isWon, found == pairs);
        }
      }
    });
  });

  group('save and restore', () {
    MemoryPairsEngine playedSome() {
      final e = MemoryPairsEngine(pairs: 4, seed: 3);
      final layout = _layout(4, 3);
      final twin = layout.indexOf(layout[0], 1);
      _flip(e, 0);
      _flip(e, twin); // a match
      final other = [
        for (var i = 0; i < 8; i++) i,
      ].where((i) => layout[i] != layout[0]).toList();
      _flip(e, other[0]);
      final miss = other.firstWhere((i) => layout[i] != layout[other[0]]);
      _flip(e, miss); // a mismatch, left waiting
      return e;
    }

    test('the save holds no layout and round trips through JSON', () {
      final e = playedSome();
      final json = e.toJson();
      expect(json.keys.toSet(), {
        'pairs',
        'seed',
        'attempts',
        'open',
        'matched',
      });
      final copy = MemoryPairsEngine(pairs: 4, seed: 3);
      expect(
        copy
            .restore(jsonDecode(jsonEncode(json)) as Map<String, Object?>)
            .isSuccess,
        isTrue,
      );
      expect(jsonEncode(copy.toJson()), jsonEncode(json));
      expect(copy.attempts, 2);
      expect(copy.matchedPairs, 1);
      expect(copy.awaitingResolve, isTrue);
      for (var i = 0; i < 8; i++) {
        expect(copy.stateAt(i), e.stateAt(i));
        expect(copy.valueAt(i), e.valueAt(i));
      }
    });

    test('a restored game plays on exactly like the original', () {
      final e = playedSome();
      final copy = MemoryPairsEngine(pairs: 4, seed: 3);
      copy.restore(e.toJson());
      final script = [e, copy];
      for (final g in script) {
        g.resolveMismatch();
      }
      final random = Random(1);
      for (var step = 0; step < 200; step++) {
        final i = random.nextInt(8);
        expect(_flip(copy, i), _flip(e, i));
        if (random.nextBool()) {
          expect(copy.resolveMismatch(), e.resolveMismatch());
        }
      }
      expect(jsonEncode(copy.toJson()), jsonEncode(e.toJson()));
    });

    test('restoring over a game in progress replaces everything', () {
      final saved = playedSome().toJson();
      final e = MemoryPairsEngine(pairs: 4, seed: 3);
      for (final i in [5, 6]) {
        _flip(e, i);
      }
      expect(e.restore(saved).isSuccess, isTrue);
      expect(jsonEncode(e.toJson()), jsonEncode(saved));
    });

    test('a finished game restores as won', () {
      final e = MemoryPairsEngine(pairs: 2, seed: 1);
      for (final i in [0, 3, 1, 2]) {
        _flip(e, i);
      }
      final copy = MemoryPairsEngine(pairs: 2, seed: 1);
      expect(copy.restore(e.toJson()).isSuccess, isTrue);
      expect(copy.isWon, isTrue);
    });

    test('bad saves fail with validation and change nothing', () {
      // pairs 4, seed 3: find a matching and a mismatching pair of cards.
      final layout = _layout(4, 3);
      final twin = layout.indexOf(layout[0], 1);
      final differ = layout.indexWhere((v) => v != layout[0]);
      final good = <String, Object?>{
        'pairs': 4,
        'seed': 3,
        'attempts': 1,
        'open': <int>[],
        'matched': [0, twin],
      };
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final bads = <Map<String, Object?>>[
        with_('pairs', 5),
        with_('pairs', '4'),
        with_('seed', 4),
        {...good}..remove('seed'),
        with_('attempts', 0),
        with_('attempts', '1'),
        with_('attempts', 1.5),
        with_('attempts', null),
        {...good}..remove('attempts'),
        with_('matched', [0]),
        with_('matched', [twin]),
        with_('matched', [0, twin, 0]),
        with_('matched', [0, 8]),
        with_('matched', [-1, 0]),
        with_('matched', ['0', twin]),
        with_('matched', 'x'),
        with_('matched', null),
        {...good}..remove('matched'),
        with_('open', [differ, 99]),
        with_('open', [0]),
        with_('open', [differ, differ]),
        with_('open', 'x'),
        with_('open', null),
        {...good}..remove('open'),
        with_(
          'open',
          [
            for (var i = 0; i < 8; i++)
              if (i != 0 && i != twin) i,
          ].take(3).toList(),
        ),
        with_('open', [8]),
        with_('matched', [8, 0]),
        // two open cards of the same value would already be matched
        {
          ...good,
          'matched': <int>[],
          'attempts': 5,
          'open': [0, twin],
        },
        // two open cards that differ need a try on top of the matched ones
        {
          ...good,
          'open': [
            differ,
            layout.indexWhere((v) => v != layout[0] && v != layout[differ]),
          ],
          'attempts': 1,
        },
      ];
      for (final bad in bads) {
        final e = MemoryPairsEngine(pairs: 4, seed: 3);
        _flip(e, 5);
        final before = jsonEncode(e.toJson());
        _invalid(e.restore(bad));
        expect(jsonEncode(e.toJson()), before, reason: '$bad');
      }
      final e = MemoryPairsEngine(pairs: 4, seed: 3);
      expect(e.restore(good).isSuccess, isTrue);
    });

    test('exact bounds of a save: attempts at the minimum is fine', () {
      final layout = _layout(4, 3);
      final differ = layout.indexWhere((v) => v != layout[0]);
      final other = layout.indexWhere(
        (v) => v != layout[0] && v != layout[differ],
      );
      final e = MemoryPairsEngine(pairs: 4, seed: 3);
      expect(
        e.restore({
          'pairs': 4,
          'seed': 3,
          'attempts': 1,
          'open': [differ, other],
          'matched': <int>[],
        }).isSuccess,
        isTrue,
      );
      expect(e.awaitingResolve, isTrue);
      expect(
        e.restore({
          'pairs': 4,
          'seed': 3,
          'attempts': 0,
          'open': [differ],
          'matched': <int>[],
        }).isSuccess,
        isTrue,
      );
      expect(e.awaitingResolve, isFalse);
    });
  });
}
