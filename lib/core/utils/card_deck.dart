import 'dart:math';

import 'sdk_result.dart';

/// A deck of cards that remembers where every card is: the draw pile, the
/// discard pile, your hand, and cards removed from the game.
///
/// [draw] takes cards from the top of the draw pile into the hand; when the
/// draw pile runs out, the discard pile is shuffled into a new draw pile and
/// drawing goes on. [discard], [exile], [putOnTop] and [putOnBottom] move cards
/// out of the hand. Cards that compare equal (`==`) are interchangeable, so a
/// deck may hold several copies of one card.
///
/// Because every card is tracked, none can be lost or duplicated: at all times
/// `drawCount + discardCount + handCount + exiledCount == total`, and a card
/// that is not in the hand cannot be discarded (that is an [ArgumentError], a
/// programming mistake, and nothing changes).
///
/// Only the piles live here. What a card does, hand-size limits and turn rules
/// belong to the game.
///
/// Compared with `ShuffleBag`: a bag deals items once per round and forgets
/// them, and bends the next round to avoid repeating a value. A deck has no
/// such rule (a reshuffle is plain random) but knows its discard pile, can be
/// peeked at, and keeps cards in your hand accounted for. `PityTable` is for
/// weighted odds with a guarantee, a different job.
///
/// Pass a [Random]; a `SeededRandom` reproduces a game. [toJson] saves where
/// each card is, and [restore] puts a deck built from the SAME card list back
/// exactly; the next shuffles use the [Random] of the deck you restore into.
///
/// The constructor throws [ArgumentError] for an empty list.
class CardDeck<T> {
  CardDeck(List<T> cards, {required Random random})
    : _cards = List<T>.unmodifiable(cards),
      _random = random {
    if (cards.isEmpty) {
      throw ArgumentError.value(cards, 'cards', 'must not be empty');
    }
    _draw = [for (var i = 0; i < _cards.length; i++) i]..shuffle(_random);
  }

  final List<T> _cards;
  final Random _random;

  // Piles hold indexes into [_cards]. The END of [_draw] and [_discard] is
  // the top of that pile; [_hand] is in the order the cards were drawn.
  late List<int> _draw;
  final List<int> _discard = [];
  final List<int> _hand = [];
  final List<int> _exiled = [];

  /// How many cards the deck started with. Never changes.
  int get total => _cards.length;

  int get drawCount => _draw.length;
  int get discardCount => _discard.length;
  int get handCount => _hand.length;
  int get exiledCount => _exiled.length;

  /// The draw pile, next card to be drawn first.
  List<T> get drawPile => List<T>.unmodifiable(_draw.reversed.map(_at));

  /// The discard pile, most recently discarded first.
  List<T> get discardPile => List<T>.unmodifiable(_discard.reversed.map(_at));

  /// The cards drawn and not yet discarded, exiled or put back, in the order
  /// they were drawn.
  List<T> get hand => List<T>.unmodifiable(_hand.map(_at));

  /// The cards removed from the game.
  List<T> get exiled => List<T>.unmodifiable(_exiled.map(_at));

  T _at(int index) => _cards[index];

  /// Draws up to [count] cards into the hand and returns them in the order
  /// drawn. If the draw pile runs out, the discard pile is shuffled in and
  /// drawing continues; if there are still not enough cards, fewer are
  /// returned (it never throws for that). Throws [ArgumentError] for a
  /// negative [count].
  List<T> draw([int count = 1]) {
    if (count < 0) {
      throw ArgumentError.value(count, 'count', 'must not be negative');
    }
    final drawn = <T>[];
    for (var i = 0; i < count; i++) {
      if (_draw.isEmpty) {
        if (_discard.isEmpty) break;
        _refillFromDiscard();
      }
      final index = _draw.removeLast();
      _hand.add(index);
      drawn.add(_cards[index]);
    }
    return drawn;
  }

  /// The next [count] cards of the draw pile, next card first, without
  /// drawing them. It never shuffles the discard pile in, so it may return
  /// fewer cards than asked even when the discard pile has more. Throws
  /// [ArgumentError] for a negative [count].
  List<T> peek([int count = 1]) {
    if (count < 0) {
      throw ArgumentError.value(count, 'count', 'must not be negative');
    }
    final n = count < _draw.length ? count : _draw.length;
    return [for (var i = 0; i < n; i++) _cards[_draw[_draw.length - 1 - i]]];
  }

  /// Moves [cards] from the hand to the top of the discard pile, in the order
  /// given. Throws [ArgumentError], changing nothing, if any card is not in
  /// the hand (counting copies: discarding two copies needs two in the hand).
  void discard(Iterable<T> cards) => _moveFromHand(cards, _discard);

  /// Removes [cards] from the game for good. Same rules as [discard].
  void exile(Iterable<T> cards) => _moveFromHand(cards, _exiled);

  /// Puts [card] from the hand on top of the draw pile (drawn next). Throws
  /// [ArgumentError] if it is not in the hand.
  void putOnTop(T card) => _moveFromHand([card], _draw);

  /// Puts [card] from the hand at the bottom of the draw pile (drawn last).
  /// Throws [ArgumentError] if it is not in the hand.
  void putOnBottom(T card) {
    final index = _takeFromHand([card]).single;
    _draw.insert(0, index);
  }

  /// Shuffles the whole discard pile into the draw pile, then shuffles the
  /// draw pile. The hand and the exiled cards are left alone.
  void reshuffle() {
    _draw
      ..addAll(_discard)
      ..shuffle(_random);
    _discard.clear();
  }

  void _refillFromDiscard() {
    _draw = List<int>.of(_discard)..shuffle(_random);
    _discard.clear();
  }

  void _moveFromHand(Iterable<T> cards, List<int> to) {
    to.addAll(_takeFromHand(cards));
  }

  // Finds each card in the hand (first match each time), removing them all or,
  // if any is missing, none.
  List<int> _takeFromHand(Iterable<T> cards) {
    final remaining = List<int>.of(_hand);
    final taken = <int>[];
    for (final card in cards) {
      final at = remaining.indexWhere((i) => _cards[i] == card);
      if (at < 0) {
        throw ArgumentError.value(card, 'card', 'is not in the hand');
      }
      taken.add(remaining.removeAt(at));
    }
    _hand
      ..clear()
      ..addAll(remaining);
    return taken;
  }

  /// Where every card is, as indexes into the list this deck was built from.
  Map<String, Object?> toJson() => {
    'draw': List<int>.of(_draw),
    'discard': List<int>.of(_discard),
    'hand': List<int>.of(_hand),
    'exiled': List<int>.of(_exiled),
  };

  /// Puts the cards where [json] says. The deck must have been built from the
  /// same list of cards, in the same order, as the one that was saved. Returns
  /// a failure, changing nothing, for anything missing, mistyped, out of range,
  /// or that does not place every card exactly once; never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final piles = <String, List<int>>{};
    for (final name in const ['draw', 'discard', 'hand', 'exiled']) {
      final raw = json[name];
      if (raw is! List) return bad('saved "$name" must be a list');
      final indexes = <int>[];
      for (final v in raw) {
        if (v is! int || v < 0 || v >= _cards.length) {
          return bad('saved "$name" holds an invalid card index');
        }
        indexes.add(v);
      }
      piles[name] = indexes;
    }
    final seen = List<bool>.filled(_cards.length, false);
    var count = 0;
    for (final pile in piles.values) {
      for (final i in pile) {
        if (seen[i]) return bad('card $i appears more than once');
        seen[i] = true;
        count++;
      }
    }
    if (count != _cards.length) {
      return bad('saved piles hold $count cards but the deck has $total');
    }
    _draw = piles['draw']!;
    _discard
      ..clear()
      ..addAll(piles['discard']!);
    _hand
      ..clear()
      ..addAll(piles['hand']!);
    _exiled
      ..clear()
      ..addAll(piles['exiled']!);
    return const SdkSuccess<void>(null);
  }
}
