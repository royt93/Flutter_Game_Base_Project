import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/card_deck.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

CardDeck<String> _deck({int seed = 1, List<String>? cards}) => CardDeck<String>(
  cards ?? ['a', 'b', 'c', 'd', 'e', 'f'],
  random: Random(seed),
);

int _sum(CardDeck<Object?> d) =>
    d.drawCount + d.discardCount + d.handCount + d.exiledCount;

Map<T, int> _count<T>(Iterable<T> xs) {
  final m = <T, int>{};
  for (final x in xs) {
    m[x] = (m[x] ?? 0) + 1;
  }
  return m;
}

List<String> _all(CardDeck<String> d) => [
  ...d.drawPile,
  ...d.discardPile,
  ...d.hand,
  ...d.exiled,
];

void main() {
  group('construction', () {
    test('an empty list is an ArgumentError', () {
      expect(() => CardDeck<int>([], random: Random(1)), throwsArgumentError);
    });

    test('starts shuffled with every card in the draw pile', () {
      final d = _deck();
      expect(
        [d.total, d.drawCount, d.discardCount, d.handCount, d.exiledCount],
        [6, 6, 0, 0, 0],
      );
      expect(_count(d.drawPile), _count(['a', 'b', 'c', 'd', 'e', 'f']));
    });

    test(
      'the starting order depends on the seed and is not the input order',
      () {
        final orders = {
          for (var s = 0; s < 20; s++) _deck(seed: s).drawPile.join(),
        };
        expect(orders.length, greaterThan(10));
        expect(_deck(seed: 4).drawPile, _deck(seed: 4).drawPile);
      },
    );

    test('the list is copied', () {
      final src = ['a', 'b', 'c'];
      final d = _deck(cards: src);
      src[0] = 'z';
      src.add('y');
      expect(d.total, 3);
      expect(_count(d.drawPile), {'a': 1, 'b': 1, 'c': 1});
    });

    test('the pile getters are unmodifiable copies', () {
      final d = _deck();
      expect(() => d.drawPile.add('x'), throwsUnsupportedError);
      expect(() => d.discardPile.add('x'), throwsUnsupportedError);
      expect(() => d.hand.add('x'), throwsUnsupportedError);
      expect(() => d.exiled.add('x'), throwsUnsupportedError);
    });
  });

  group('draw', () {
    test('draws from the top, in order, into the hand', () {
      final d = _deck();
      final top = d.drawPile.take(3).toList();
      expect(d.draw(3), top);
      expect(d.hand, top);
      expect([d.drawCount, d.handCount], [3, 3]);
    });

    test('draws one card by default, zero gives an empty list', () {
      final d = _deck();
      expect(d.draw(), hasLength(1));
      expect(d.draw(0), isEmpty);
      expect(d.handCount, 1);
    });

    test('a negative count is an ArgumentError and changes nothing', () {
      final d = _deck();
      expect(() => d.draw(-1), throwsArgumentError);
      expect(() => d.peek(-1), throwsArgumentError);
      expect(d.drawCount, 6);
    });

    test('drawing more than exist returns what is there', () {
      final d = _deck();
      expect(d.draw(100), hasLength(6));
      expect([d.drawCount, d.handCount], [0, 6]);
      expect(d.draw(), isEmpty);
    });

    test('an empty draw pile is refilled by shuffling the discard pile', () {
      final d = _deck();
      final first = d.draw(6);
      d.discard(first);
      expect([d.drawCount, d.discardCount], [0, 6]);
      final again = d.draw(2);
      expect(again, hasLength(2));
      expect([d.drawCount, d.discardCount, d.handCount], [4, 0, 2]);
      expect(_sum(d), 6);
    });

    test('a draw that spans the empty point reshuffles once and continues', () {
      final d = _deck();
      d.discard(d.draw(4));
      // 2 in the draw pile, 4 in the discard pile, ask for 5.
      final got = d.draw(5);
      expect(got, hasLength(5));
      expect([d.drawCount, d.discardCount, d.handCount], [1, 0, 5]);
    });

    test('nothing in the draw or discard piles gives an empty draw', () {
      final d = _deck();
      d.draw(6);
      expect(d.draw(3), isEmpty);
      expect(d.handCount, 6);
    });
  });

  group('peek', () {
    test('shows the next cards without drawing them', () {
      final d = _deck();
      final peeked = d.peek(3);
      expect(d.drawCount, 6);
      expect(d.draw(3), peeked);
    });

    test('peek of more than the pile returns the whole pile', () {
      final d = _deck();
      expect(d.peek(99), d.drawPile);
    });

    test('peek never reshuffles the discard pile in', () {
      final d = _deck();
      d.discard(d.draw(6));
      expect(d.peek(3), isEmpty);
      expect(d.discardCount, 6);
    });

    test('peek defaults to one card and peek(0) is empty', () {
      final d = _deck();
      expect(d.peek(), [d.drawPile.first]);
      expect(d.peek(0), isEmpty);
    });
  });

  group('discard and exile', () {
    test(
      'discard moves cards from the hand to the top of the discard pile',
      () {
        final d = _deck();
        final hand = d.draw(3);
        d.discard([hand[0], hand[2]]);
        expect(d.hand, [hand[1]]);
        expect(d.discardPile, [hand[2], hand[0]], reason: 'latest first');
      },
    );

    test(
      'discarding a card that is not in the hand throws and changes nothing',
      () {
        final d = _deck();
        final hand = d.draw(2);
        final notDrawn = d.drawPile.first;
        expect(() => d.discard([hand[0], notDrawn]), throwsArgumentError);
        expect(d.hand, hand, reason: 'atomic: the valid card was not moved');
        expect(d.discardCount, 0);
        expect(() => d.discard(['nope']), throwsArgumentError);
      },
    );

    test('discarding the same card twice needs two copies', () {
      final d = _deck();
      final hand = d.draw(2);
      expect(() => d.discard([hand[0], hand[0]]), throwsArgumentError);
      d.discard([hand[0]]);
      expect(() => d.discard([hand[0]]), throwsArgumentError);
    });

    test('an empty discard does nothing', () {
      final d = _deck();
      d.draw(2);
      d.discard(const []);
      expect([d.handCount, d.discardCount], [2, 0]);
    });

    test('exile removes the cards from the game for good', () {
      final d = _deck();
      final hand = d.draw(2);
      d.exile([hand[0]]);
      expect(d.exiled, [hand[0]]);
      expect(d.handCount, 1);
      d.discard(d.hand);
      d.reshuffle();
      d.draw(99);
      expect(d.exiled, [hand[0]]);
      expect(d.handCount, 5);
      expect(_sum(d), 6);
    });

    test('exile of a card not in the hand throws', () {
      final d = _deck();
      expect(() => d.exile([d.drawPile.first]), throwsArgumentError);
      expect(d.exiledCount, 0);
    });

    test('discarding the whole hand works', () {
      final d = _deck();
      d.draw(4);
      d.discard(d.hand);
      expect([d.handCount, d.discardCount], [0, 4]);
    });
  });

  group('putOnTop and putOnBottom', () {
    test('putOnTop is drawn next', () {
      final d = _deck();
      final card = d.draw(3)[1];
      d.putOnTop(card);
      expect(d.hand, hasLength(2));
      expect(d.peek(), [card]);
      expect(d.draw(), [card]);
    });

    test('putOnBottom is drawn last', () {
      final d = _deck();
      final card = d.draw(3)[0];
      d.putOnBottom(card);
      expect(d.drawPile.last, card);
      expect(d.draw(d.drawCount).last, card);
    });

    test('a card not in the hand cannot be put back', () {
      final d = _deck();
      expect(() => d.putOnTop(d.drawPile.first), throwsArgumentError);
      expect(() => d.putOnBottom('nope'), throwsArgumentError);
      expect(d.drawCount, 6);
    });
  });

  group('reshuffle', () {
    test('moves the discard pile into the draw pile and leaves the hand', () {
      final d = _deck();
      final hand = d.draw(4);
      d.discard(hand.take(3));
      expect([d.drawCount, d.discardCount, d.handCount], [2, 3, 1]);
      d.reshuffle();
      expect([d.drawCount, d.discardCount, d.handCount], [5, 0, 1]);
      expect(d.hand, [hand[3]]);
    });

    test('is random but reproducible with the same seed', () {
      List<String> run(int seed) {
        final d = _deck(seed: seed);
        d.discard(d.draw(6));
        d.reshuffle();
        return d.drawPile;
      }

      expect(run(3), run(3));
      expect(
        {for (var s = 0; s < 20; s++) run(s).join()}.length,
        greaterThan(8),
      );
    });
  });

  group('the refills are really shuffled', () {
    // Discard in a FIXED order so only the shuffle can make orders differ.
    List<String> afterRefill(int seed, {required bool viaReshuffle}) {
      final d = _deck(seed: seed);
      d.draw(6);
      d.discard(['a', 'b', 'c', 'd', 'e', 'f']);
      if (viaReshuffle) {
        d.reshuffle();
        return d.drawPile;
      }
      return d.draw(6);
    }

    for (final viaReshuffle in [false, true]) {
      test(
        '${viaReshuffle ? 'reshuffle()' : 'the automatic refill'} is random',
        () {
          final orders = {
            for (var s = 0; s < 30; s++)
              afterRefill(s, viaReshuffle: viaReshuffle).join(),
          };
          expect(orders.length, greaterThan(15));
          // Unshuffled, the pile would come out as the discard pile reversed.
          final plain = ['f', 'e', 'd', 'c', 'b', 'a'].join();
          expect(orders.where((o) => o == plain).length, lessThanOrEqualTo(1));
          expect(
            afterRefill(7, viaReshuffle: viaReshuffle),
            afterRefill(7, viaReshuffle: viaReshuffle),
          );
        },
      );
    }
  });

  group('duplicate cards', () {
    test('copies are tracked separately and never lost or duplicated', () {
      final d = _deck(cards: ['x', 'x', 'x', 'y']);
      final hand = d.draw(4);
      expect(_count(hand), {'x': 3, 'y': 1});
      d.discard(['x', 'x']);
      expect(_count(d.hand), {'x': 1, 'y': 1});
      expect(() => d.discard(['x', 'x']), throwsArgumentError);
      d.discard(['x']);
      expect(_count(d.discardPile), {'x': 3});
    });

    test('exiling one copy leaves the others in play', () {
      final d = _deck(cards: ['x', 'x', 'y']);
      d.draw(3);
      d.exile(['x']);
      d.discard(d.hand);
      d.reshuffle();
      expect(_count(d.draw(99)), {'x': 1, 'y': 1});
    });
  });

  group('property: conservation under random play', () {
    test('every card is always in exactly one place', () {
      final rnd = Random(9);
      final cards = ['a', 'b', 'c', 'c', 'd', 'e', 'e', 'e', 'f', 'g'];
      for (var round = 0; round < 60; round++) {
        final d = _deck(seed: round, cards: cards);
        var exiled = 0;
        for (var step = 0; step < 120; step++) {
          switch (rnd.nextInt(7)) {
            case 0:
              d.draw(rnd.nextInt(5));
            case 1:
              if (d.hand.isNotEmpty) {
                d.discard([d.hand[rnd.nextInt(d.hand.length)]]);
              }
            case 2:
              if (d.hand.isNotEmpty) {
                d.exile([d.hand.first]);
                exiled++;
              }
            case 3:
              if (d.hand.isNotEmpty) d.putOnTop(d.hand.last);
            case 4:
              if (d.hand.isNotEmpty) d.putOnBottom(d.hand.first);
            case 5:
              d.reshuffle();
            case 6:
              d.peek(rnd.nextInt(6));
          }
          expect(_sum(d), cards.length, reason: 'round $round step $step');
          expect(d.exiledCount, exiled);
          expect(
            _count(_all(d)),
            _count(cards),
            reason: 'multiset changed: round $round step $step',
          );
        }
      }
    });
  });

  group('save and restore', () {
    CardDeck<String> make(int seed) =>
        _deck(seed: seed, cards: ['a', 'b', 'b', 'c', 'd', 'e', 'f']);

    test('a round trip puts every card back where it was', () {
      final a = make(1);
      final drawn = a.draw(4);
      a.discard([drawn[0], drawn[1]]);
      a.exile([drawn[2]]);
      final saved = jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
      final b = make(99);
      expect(b.restore(saved).isSuccess, isTrue);
      expect(b.drawPile, a.drawPile);
      expect(b.discardPile, a.discardPile);
      expect(b.hand, a.hand);
      expect(b.exiled, a.exiled);
    });

    test('the restored deck draws the same cards as the original', () {
      final a = make(2);
      a.discard(a.draw(2));
      final b = make(50);
      b.restore(a.toJson());
      expect(b.draw(3), a.draw(3));
      expect(b.peek(5), a.peek(5));
    });

    test('a restored deck can keep playing and stays consistent', () {
      final a = make(3);
      a.draw(3);
      final b = make(77);
      b.restore(a.toJson());
      b.discard(b.hand);
      b.draw(99);
      expect(_sum(b), 7);
    });

    test('a fresh deck round trips', () {
      final a = make(5);
      final b = make(6);
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(b.drawPile, a.drawPile);
    });

    test('bad saves fail with validation and change nothing', () {
      final deck = make(1)..draw(2);
      final before = jsonEncode(deck.toJson());
      final good = deck.toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final drawIdx = (good['draw'] as List).cast<int>();
      for (final bad in <Map<String, Object?>>[
        {},
        with_('draw', 'x'),
        with_('discard', null),
        with_('hand', 5),
        with_('exiled', {'a': 1}),
        with_('draw', ['a']),
        with_('draw', [drawIdx.first, 99]),
        with_('draw', [-1, ...drawIdx.skip(1)]),
        with_('draw', [...drawIdx, drawIdx.first]),
        with_('draw', drawIdx.skip(1).toList()),
        with_('draw', []),
        with_('discard', [0]),
        // Same count as the deck, but one card twice and another missing.
        with_('draw', [drawIdx.first, drawIdx.first, ...drawIdx.skip(2)]),
      ]) {
        final r = deck.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(deck.toJson()), before, reason: '$bad');
      }
    });

    test('a save from a larger deck is rejected', () {
      final big = _deck(cards: ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h']);
      final small = make(1);
      expect(small.restore(big.toJson()), isA<SdkFailure<void>>());
    });
  });
}
