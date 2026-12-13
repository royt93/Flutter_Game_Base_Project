import 'dart:math';

import 'sdk_result.dart';

/// A bag of items dealt out in a random order, one full round at a time: every
/// item (including each copy of a repeated value) comes out once before any
/// comes out again. Good for dealing cards or dropping rewards fairly, where
/// plain random picking can give the same result many times in a row.
///
/// When a round ends the bag is shuffled again. If that is possible (the bag
/// holds at least two different values), the new round never starts with the
/// value that ended the previous one, so a value is not dealt twice in a row
/// across the round boundary. Inside a round, equal values may of course
/// follow each other when the bag holds copies.
///
/// Which tool to use: `ShuffleBag` makes every item appear evenly over a
/// round; `PityTable` keeps independent weighted odds but forces a rare item
/// after a streak of misses; `SfxVariantPicker` only avoids repeating the last
/// pick and has no notion of a round.
///
/// Pass a [Random]; a `SeededRandom` reproduces a run. [toJson] saves the
/// order still to be dealt, so a restored bag deals exactly the same items
/// next (the following shuffles use whatever [Random] you give the new bag).
///
/// The constructor throws [ArgumentError] for an empty list. Items are not
/// copied deeply, and the list you pass is copied so later edits to it do not
/// affect the bag.
class ShuffleBag<T> {
  ShuffleBag(List<T> items, {required Random random})
    : _items = List<T>.unmodifiable(items),
      _random = random {
    if (items.isEmpty) {
      throw ArgumentError.value(items, 'items', 'must not be empty');
    }
    _refill();
  }

  final List<T> _items;
  final Random _random;
  late List<T> _queue;
  bool _hasLast = false;
  T? _last;

  /// Items still to be dealt in the current round.
  int get remaining => _queue.length;

  /// Size of a full round.
  int get length => _items.length;

  /// The rest of the current round in the order it will be dealt. Changing
  /// the returned list does nothing.
  List<T> peekRemaining() => List<T>.unmodifiable(_queue.reversed);

  bool get _canAvoidRepeat {
    final first = _items.first;
    return _items.any((e) => e != first);
  }

  void _refill() {
    final bag = List<T>.of(_items)..shuffle(_random);
    if (_hasLast && _canAvoidRepeat && bag.first == _last) {
      final i = bag.indexWhere((e) => e != _last);
      final t = bag[0];
      bag[0] = bag[i];
      bag[i] = t;
    }
    _queue = bag.reversed.toList();
  }

  /// Deals the next item, starting a new shuffled round when the last one is
  /// used up.
  T next() {
    if (_queue.isEmpty) _refill();
    final item = _queue.removeLast();
    _last = item;
    _hasLast = true;
    return item;
  }

  /// The items still to be dealt, as indexes into the list given to the
  /// constructor, plus the last item dealt. Items themselves are not saved,
  /// so the list must be the same when restoring.
  Map<String, Object?> toJson() => {
    'remaining': [for (final item in _queue.reversed) _indexFor(item)],
    'last': _hasLast ? _indexFor(_last as T) : null,
  };

  // Equal values are interchangeable, so the first matching index is enough.
  int _indexFor(T item) => _items.indexOf(item);

  /// Loads a saved position. Returns a failure (and changes nothing) for
  /// anything missing, mistyped, out of range, or not a valid part of one
  /// round of this bag; never throws.
  SdkResult<void> restore(Map<String, Object?> json) {
    SdkResult<void> bad(String why) =>
        SdkFailure<void>(kind: SdkErrorKind.validation, message: why);
    final raw = json['remaining'];
    final last = json['last'];
    if (raw is! List) return bad('saved remaining must be a list');
    if (last != null && last is! int) return bad('saved last must be an index');
    if (last is int && (last < 0 || last >= _items.length)) {
      return bad('saved last is out of range');
    }
    final indexes = <int>[];
    for (final v in raw) {
      if (v is! int || v < 0 || v >= _items.length) {
        return bad('a saved index is invalid');
      }
      indexes.add(v);
    }
    // The saved items must be a sub-multiset of one full round.
    final budget = <T, int>{};
    for (final item in _items) {
      budget[item] = (budget[item] ?? 0) + 1;
    }
    for (final i in indexes) {
      final item = _items[i];
      final left = budget[item]! - 1;
      if (left < 0) return bad('saved items are not part of one round');
      budget[item] = left;
    }
    _queue = [for (final i in indexes.reversed) _items[i]];
    _hasLast = last is int;
    _last = last is int ? _items[last] : null;
    return const SdkSuccess<void>(null);
  }
}
