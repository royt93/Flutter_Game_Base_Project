import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';
import 'package:roy_casual_kit/core/utils/shuffle_bag.dart';

List<T> _deal<T>(ShuffleBag<T> bag, int n) => [
  for (var i = 0; i < n; i++) bag.next(),
];

Map<T, int> _count<T>(Iterable<T> xs) {
  final m = <T, int>{};
  for (final x in xs) {
    m[x] = (m[x] ?? 0) + 1;
  }
  return m;
}

void main() {
  group('construction', () {
    test('an empty list is an ArgumentError', () {
      expect(() => ShuffleBag<int>([], random: Random(1)), throwsArgumentError);
    });

    test('the list is copied', () {
      final src = [1, 2, 3];
      final bag = ShuffleBag(src, random: Random(1));
      src.add(4);
      src[0] = 99;
      expect(bag.length, 3);
      expect(_count(_deal(bag, 3)), {1: 1, 2: 1, 3: 1});
    });

    test('a fresh bag has a full round remaining', () {
      final bag = ShuffleBag([1, 2, 3, 4], random: Random(1));
      expect([bag.remaining, bag.length], [4, 4]);
      expect(bag.peekRemaining().toSet(), {1, 2, 3, 4});
    });
  });

  group('rounds', () {
    test('every round deals each item exactly once', () {
      final bag = ShuffleBag(['a', 'b', 'c', 'd', 'e'], random: Random(3));
      for (var round = 0; round < 50; round++) {
        expect(_count(_deal(bag, 5)), {'a': 1, 'b': 1, 'c': 1, 'd': 1, 'e': 1});
      }
    });

    test('copies of a value are all dealt each round', () {
      final bag = ShuffleBag(['x', 'x', 'x', 'y'], random: Random(5));
      for (var round = 0; round < 30; round++) {
        expect(_count(_deal(bag, 4)), {'x': 3, 'y': 1});
      }
    });

    test('remaining counts down and wraps', () {
      final bag = ShuffleBag([1, 2, 3], random: Random(1));
      expect(
        [for (var i = 0; i < 4; i++) (bag..next()).remaining],
        [2, 1, 0, 2],
      );
    });

    test('peekRemaining shows what comes next and cannot change the bag', () {
      final bag = ShuffleBag([1, 2, 3, 4], random: Random(9));
      final peek = bag.peekRemaining();
      expect(() => peek.add(5), throwsUnsupportedError);
      expect(_deal(bag, 4), peek);
    });

    test('a single item is always dealt', () {
      final bag = ShuffleBag(['only'], random: Random(1));
      expect(_deal(bag, 10), List.filled(10, 'only'));
    });

    test('the order differs between rounds and between seeds', () {
      final bag = ShuffleBag(List.generate(8, (i) => i), random: Random(2));
      final rounds = {for (var i = 0; i < 20; i++) _deal(bag, 8).join()};
      expect(rounds.length, greaterThan(5));
      final a = _deal(
        ShuffleBag(List.generate(8, (i) => i), random: Random(1)),
        8,
      );
      final b = _deal(
        ShuffleBag(List.generate(8, (i) => i), random: Random(2)),
        8,
      );
      expect(a, isNot(b));
    });
  });

  group('no repeat across a round boundary', () {
    test('two values never repeat across rounds (strictly alternates)', () {
      for (var seed = 0; seed < 100; seed++) {
        final bag = ShuffleBag(['a', 'b'], random: Random(seed));
        final seq = _deal(bag, 40);
        for (var i = 1; i < seq.length; i++) {
          expect(seq[i], isNot(seq[i - 1]), reason: 'seed $seed pos $i');
        }
      }
    });

    test('a new round never starts with the value that ended the last', () {
      for (var seed = 0; seed < 200; seed++) {
        final bag = ShuffleBag([1, 1, 2, 3], random: Random(seed));
        var prevLast = _deal(bag, 4).last;
        for (var r = 0; r < 20; r++) {
          final round = _deal(bag, 4);
          expect(round.first, isNot(prevLast), reason: 'seed $seed round $r');
          prevLast = round.last;
        }
      }
    });

    test('the swap keeps the round a valid permutation', () {
      for (var seed = 0; seed < 100; seed++) {
        final bag = ShuffleBag([1, 1, 1, 2], random: Random(seed));
        for (var r = 0; r < 20; r++) {
          expect(_count(_deal(bag, 4)), {1: 3, 2: 1}, reason: 'seed $seed');
        }
      }
    });

    test('when every item is equal the rule is skipped, not an error', () {
      final bag = ShuffleBag([7, 7, 7], random: Random(1));
      expect(_deal(bag, 9), List.filled(9, 7));
    });
  });

  group('null items', () {
    test('a nullable bag can start a round with null', () {
      final starts = <int?>{};
      for (var seed = 0; seed < 60; seed++) {
        starts.add(ShuffleBag<int?>([null, 1, 2], random: Random(seed)).next());
      }
      expect(starts, containsAll(<int?>[null, 1, 2]));
    });

    test(
      'null is dealt once per round and the boundary rule treats it as a value',
      () {
        for (var seed = 0; seed < 100; seed++) {
          final bag = ShuffleBag<int?>([null, 1], random: Random(seed));
          final seq = _deal(bag, 30);
          for (var i = 1; i < seq.length; i++) {
            expect(seq[i], isNot(seq[i - 1]), reason: 'seed $seed pos $i');
          }
        }
      },
    );
  });

  group('seeding', () {
    test('the same seed gives the same sequence', () {
      List<int> run(int seed) => _deal(
        ShuffleBag(List.generate(6, (i) => i), random: SeededRandom(seed)),
        30,
      );
      expect(run(11), run(11));
      expect(run(11), isNot(run(12)));
    });
  });

  group('save and restore', () {
    ShuffleBag<String> make(int seed) =>
        ShuffleBag(['a', 'b', 'b', 'c', 'd'], random: Random(seed));

    test('a restored bag deals the rest of the saved round identically', () {
      for (var cut = 0; cut <= 5; cut++) {
        final a = make(4);
        _deal(a, cut);
        final saved =
            jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
        final expected = _deal(a, a.remaining);
        final b = make(99);
        expect(b.restore(saved).isSuccess, isTrue, reason: 'cut $cut');
        expect(_deal(b, b.remaining), expected, reason: 'cut $cut');
      }
    });

    test('the boundary rule still holds after restore', () {
      for (var seed = 0; seed < 100; seed++) {
        final a = ShuffleBag(['a', 'b', 'c'], random: Random(seed));
        _deal(a, 3);
        final last = a.toJson()['last'];
        final b = ShuffleBag(['a', 'b', 'c'], random: Random(seed + 1000));
        expect(b.restore(a.toJson()).isSuccess, isTrue);
        final lastItem = ['a', 'b', 'c'][last as int];
        expect(b.next(), isNot(lastItem), reason: 'seed $seed');
      }
    });

    test('repeated values restore as the right multiset', () {
      final a = make(1);
      _deal(a, 2);
      final b = make(2);
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(_count(b.peekRemaining()), _count(a.peekRemaining()));
    });

    test('a save from a full bag with no deals restores', () {
      final a = make(1);
      final b = make(2);
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(b.peekRemaining(), a.peekRemaining());
    });

    test('restoring an empty remaining list deals a fresh round next', () {
      final b = make(1);
      expect(b.restore({'remaining': <int>[], 'last': 0}).isSuccess, isTrue);
      expect(b.remaining, 0);
      expect(_count(_deal(b, 5)), {'a': 1, 'b': 2, 'c': 1, 'd': 1});
    });

    test('bad saves fail with validation and change nothing', () {
      final bag = make(1)..next();
      final before = jsonEncode(bag.toJson());
      final beforeQueue = bag.peekRemaining();
      for (final bad in <Map<String, Object?>>[
        {},
        {'remaining': 'x'},
        {
          'remaining': [0],
          'last': 'x',
        },
        {
          'remaining': [0],
          'last': 9,
        },
        {
          'remaining': [0],
          'last': -1,
        },
        {
          'remaining': [9],
        },
        {
          'remaining': [-1],
        },
        {
          'remaining': ['a'],
        },
        {
          'remaining': [0, 1, 2, 3, 4, 0],
        },
        {
          'remaining': [0, 0],
        },
        {
          'remaining': [1, 2, 2],
        },
      ]) {
        final r = bag.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(bag.toJson()), before, reason: '$bad');
        expect(bag.peekRemaining(), beforeQueue, reason: '$bad');
      }
    });
  });
}
