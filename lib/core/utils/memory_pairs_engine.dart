import 'dart:typed_data';

import 'sdk_result.dart';
import 'seeded_random.dart';

/// What [MemoryPairsEngine.flip] did.
enum MemoryFlipResult {
  /// The first card of a try is now face up.
  firstOpened,

  /// The second card matched the first: both stay face up for good.
  matched,

  /// The second card did not match. Both stay face up until the game calls
  /// [MemoryPairsEngine.resolveMismatch].
  mismatch,

  /// Nothing happened: the card is already face up or matched, a mismatch is
  /// waiting to be closed, or the game is won.
  ignored,
}

/// How one card is shown.
enum MemoryCardState {
  /// Face down.
  hidden,

  /// Face up, waiting for the second card of the try or for the mismatch to be
  /// closed.
  open,

  /// Matched with its twin; stays face up.
  matched,
}

/// The rules of the "flip two cards, find the pairs" game, with no UI, no
/// animation and no clock.
///
/// The board has `2 * pairs` cards. Each value `0..pairs-1` is on exactly two
/// cards, laid out by a seeded shuffle (the same `pairs` and `seed` always give
/// the same board). A try is two flips: [flip] a card, then flip another. A
/// match keeps both face up; a mismatch leaves both face up until the game
/// calls [resolveMismatch], so the UI chooses how long the player gets to look.
/// While a mismatch is waiting, [flip] ignores every card.
///
/// Card values are only readable once a card is face up or matched
/// ([valueAt] returns null for a hidden card); [toJson] never writes the
/// layout, because the seed rebuilds it. That is a convenience, not secrecy: a
/// caller can rebuild the same board from the seed.
///
/// No timer, no score and no hint. Off-board indexes are a `validation`
/// failure for [flip] and a `RangeError` for the readers.
class MemoryPairsEngine {
  /// Starts a game with [pairs] pairs (2..50) laid out from [seed].
  ///
  /// Throws [ArgumentError] when [pairs] is out of range.
  MemoryPairsEngine({required this.pairs, required this.seed}) {
    if (pairs < minPairs || pairs > maxPairs) {
      throw ArgumentError.value(pairs, 'pairs', 'must be $minPairs..$maxPairs');
    }
    cardCount = pairs * 2;
    _values = _layout(pairs, seed);
    _twins = Uint8List(cardCount);
    final firstSeen = List<int>.filled(pairs, -1);
    for (var i = 0; i < cardCount; i++) {
      final v = _values[i];
      if (firstSeen[v] < 0) {
        firstSeen[v] = i;
      } else {
        _twins[i] = firstSeen[v];
        _twins[firstSeen[v]] = i;
      }
    }
    _state = Uint8List(cardCount);
  }

  /// Fewest pairs.
  static const int minPairs = 2;

  /// Most pairs.
  static const int maxPairs = 50;

  static const int _hidden = 0;
  static const int _open = 1;
  static const int _matched = 2;

  /// Number of pairs on the board.
  final int pairs;

  /// The seed that fixes the layout.
  final int seed;

  /// Number of cards: `2 * pairs`.
  late final int cardCount;

  late final Uint8List _values;
  late final Uint8List _twins;
  late Uint8List _state;
  final List<int> _faceUp = [];
  int _matchedPairs = 0;
  int _attempts = 0;

  // Fisher-Yates from the end, drawing from SeededRandom.
  static Uint8List _layout(int pairs, int seed) {
    final n = pairs * 2;
    final values = Uint8List(n);
    for (var i = 0; i < n; i++) {
      values[i] = i ~/ 2;
    }
    final random = SeededRandom(seed);
    for (var i = n - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final t = values[i];
      values[i] = values[j];
      values[j] = t;
    }
    return values;
  }

  /// Tries made: every second flip counts, matched or not.
  int get attempts => _attempts;

  /// Pairs found so far.
  int get matchedPairs => _matchedPairs;

  /// Whether every pair has been found.
  bool get isWon => _matchedPairs == pairs;

  /// Whether two cards that do not match are face up, waiting for
  /// [resolveMismatch]. [flip] does nothing until then.
  bool get awaitingResolve => _faceUp.length == 2;

  /// How card [index] is shown. Throws [RangeError] when off the board.
  MemoryCardState stateAt(int index) {
    RangeError.checkValidIndex(index, _state, 'index', cardCount);
    return MemoryCardState.values[_state[index]];
  }

  /// The value on card [index], or null while it is face down. Throws
  /// [RangeError] when off the board.
  int? valueAt(int index) {
    RangeError.checkValidIndex(index, _state, 'index', cardCount);
    return _state[index] == _hidden ? null : _values[index];
  }

  /// Turns card [index] face up. See [MemoryFlipResult]. An index off the
  /// board is a `validation` failure.
  SdkResult<MemoryFlipResult> flip(int index) {
    if (index < 0 || index >= cardCount) {
      return SdkFailure<MemoryFlipResult>(
        kind: SdkErrorKind.validation,
        message: 'card $index is outside 0..${cardCount - 1}',
      );
    }
    if (awaitingResolve || _state[index] != _hidden) {
      return const SdkSuccess(MemoryFlipResult.ignored);
    }
    _state[index] = _open;
    _faceUp.add(index);
    if (_faceUp.length == 1) {
      return const SdkSuccess(MemoryFlipResult.firstOpened);
    }
    _attempts++;
    final first = _faceUp.first;
    if (_values[first] != _values[index]) {
      return const SdkSuccess(MemoryFlipResult.mismatch);
    }
    _state[first] = _matched;
    _state[index] = _matched;
    _faceUp.clear();
    _matchedPairs++;
    return const SdkSuccess(MemoryFlipResult.matched);
  }

  /// Turns the two mismatched cards face down again. Returns whether there was
  /// a mismatch to close.
  bool resolveMismatch() {
    if (!awaitingResolve) return false;
    for (final i in _faceUp) {
      _state[i] = _hidden;
    }
    _faceUp.clear();
    return true;
  }

  /// The state to save: `pairs`, `seed`, `attempts` and the cards that are
  /// face up (`open`) or matched (`matched`). The layout is not saved.
  Map<String, Object?> toJson() => {
    'pairs': pairs,
    'seed': seed,
    'attempts': _attempts,
    'open': List<int>.of(_faceUp),
    'matched': [
      for (var i = 0; i < cardCount; i++)
        if (_state[i] == _matched) i,
    ],
  };

  /// Resumes a saved game. The save must have the same `pairs` and `seed` as
  /// this engine and make sense: matched cards come in full pairs, at most two
  /// cards are face up (two only when they do not match, never a matched one),
  /// and `attempts` is at least the tries the board proves were made. Anything
  /// else is a `validation` failure, changing nothing; this never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    if (json['pairs'] != pairs || json['seed'] != seed) {
      return bad('saved settings do not match this game');
    }
    List<int>? readIndexes(Object? raw) {
      if (raw is! List) return null;
      final seen = <int>{};
      for (final v in raw) {
        if (v is! int || v < 0 || v >= cardCount || !seen.add(v)) return null;
      }
      return raw.cast<int>();
    }

    final matched = readIndexes(json['matched']);
    final open = readIndexes(json['open']);
    if (matched == null || open == null || open.length > 2) {
      return bad(
        'saved matched and open must be lists of distinct cards, '
        'with at most two open',
      );
    }
    final attempts = json['attempts'];
    if (attempts is! int) return bad('saved attempts must be a whole number');
    final matchedSet = matched.toSet();
    for (final i in matched) {
      if (!matchedSet.contains(_twins[i])) {
        return bad('matched cards must come in pairs');
      }
    }
    if (open.any(matchedSet.contains)) {
      return bad('a card cannot be both open and matched');
    }
    if (open.length == 2 && _values[open[0]] == _values[open[1]]) {
      return bad('two open cards that match would already be matched');
    }
    final foundPairs = matched.length ~/ 2;
    final minAttempts = foundPairs + (open.length == 2 ? 1 : 0);
    if (attempts < minAttempts) {
      return bad('saved attempts is lower than the board proves');
    }
    _state = Uint8List(cardCount);
    for (final i in matched) {
      _state[i] = _matched;
    }
    for (final i in open) {
      _state[i] = _open;
    }
    _faceUp
      ..clear()
      ..addAll(open);
    _matchedPairs = foundPairs;
    _attempts = attempts;
    return const SdkSuccess(null);
  }
}
