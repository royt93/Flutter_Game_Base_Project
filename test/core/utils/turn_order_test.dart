import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/turn_order.dart';

TurnOrder _t([List<TurnEntry>? e]) => TurnOrder(
  e ?? const [TurnEntry('a', 10), TurnEntry('b', 30), TurnEntry('c', 20)],
);

List<String> _take(TurnOrder t, int n) => [
  for (var i = 0; i < n; i++) t.next()!,
];

void main() {
  group('a round', () {
    test('fastest first, current is the fastest', () {
      final t = _t();
      expect(t.current, 'b');
      expect(_take(t, 3), ['c', 'a', 'b']);
    });

    test('equal speeds act in the order they were added', () {
      final t = _t(const [
        TurnEntry('x', 5),
        TurnEntry('y', 5),
        TurnEntry('z', 5),
      ]);
      expect(t.current, 'x');
      expect(_take(t, 5), ['y', 'z', 'x', 'y', 'z']);
    });

    test('a large tie keeps registration order in every round', () {
      final entries = [for (var i = 0; i < 300; i++) TurnEntry('p$i', 5)];
      final t = _t(entries);
      final expected = [for (var i = 0; i < 300; i++) 'p$i'];
      expect([t.current, ..._take(t, 299)], expected);
      expect(_take(t, 300), expected);
    });

    test('a mixed tie is broken by registration, not by id', () {
      final t = _t(const [
        TurnEntry('zeta', 7),
        TurnEntry('alpha', 7),
        TurnEntry('mid', 9),
      ]);
      expect(t.current, 'mid');
      expect(_take(t, 2), ['zeta', 'alpha']);
    });

    test('rounds repeat and the round number counts up', () {
      final t = _t();
      expect(t.round, 1);
      _take(t, 2);
      expect(t.round, 1);
      t.next();
      expect(t.round, 2);
      expect(t.current, 'b');
      _take(t, 3);
      expect(t.round, 3);
    });

    test('negative and zero speeds sort correctly', () {
      final t = _t(const [
        TurnEntry('a', -5),
        TurnEntry('b', 0),
        TurnEntry('c', 5),
      ]);
      expect([t.current, ..._take(t, 2)], ['c', 'b', 'a']);
    });

    test('one participant keeps the turn and the rounds climb', () {
      final t = _t(const [TurnEntry('solo', 1)]);
      expect(t.current, 'solo');
      expect(_take(t, 3), ['solo', 'solo', 'solo']);
      expect(t.round, 4);
    });

    test('nobody: current and next are null, nothing breaks', () {
      final t = _t(const []);
      expect([t.current, t.next(), t.round, t.length], [null, null, 1, 0]);
      expect(t.peek(5), isEmpty);
    });
  });

  group('validation', () {
    test('blank and duplicate ids are ArgumentErrors', () {
      expect(() => _t(const [TurnEntry('', 1)]), throwsArgumentError);
      expect(() => _t(const [TurnEntry('  ', 1)]), throwsArgumentError);
      expect(
        () => _t(const [TurnEntry('a', 1), TurnEntry('a', 2)]),
        throwsArgumentError,
      );
      final t = _t();
      expect(() => t.add(const TurnEntry('a', 1)), throwsArgumentError);
      expect(() => t.add(const TurnEntry(' ', 1)), throwsArgumentError);
      expect(t.length, 3);
    });

    test('ids, contains and length', () {
      final t = _t();
      expect(t.ids, ['a', 'b', 'c']);
      expect([t.contains('b'), t.contains('q'), t.length], [true, false, 3]);
      expect(() => t.ids.add('x'), throwsUnsupportedError);
    });

    test('peek rejects a negative or huge count', () {
      final t = _t();
      expect(() => t.peek(-1), throwsArgumentError);
      expect(() => t.peek(TurnOrder.maxPeek + 1), throwsArgumentError);
      expect(t.peek(0), isEmpty);
      expect(() => t.peek(TurnOrder.maxPeek), returnsNormally);
    });
  });

  group('peek', () {
    test('lists the coming turns, across rounds', () {
      final t = _t();
      expect(t.peek(), ['c']);
      expect(t.peek(5), ['c', 'a', 'b', 'c', 'a']);
      expect(t.current, 'b', reason: 'peek does not move');
    });

    test('peek matches what next delivers, from every position', () {
      for (var i = 0; i < 8; i++) {
        final t = _t();
        _take(t, i);
        final here = t.peek(7);
        expect(t.peek(7), here, reason: 'peek is repeatable');
        expect(_take(t, 7), here, reason: 'step $i');
      }
    });

    test(
      'peek always equals the next n calls (random sequences of changes)',
      () {
        final rnd = Random(4);
        for (var run = 0; run < 150; run++) {
          final t = _t([
            for (var i = 0; i < 1 + rnd.nextInt(5); i++)
              TurnEntry('p$i', rnd.nextInt(6)),
          ]);
          var added = 100;
          for (var step = 0; step < 40; step++) {
            switch (rnd.nextInt(5)) {
              case 0:
                t.next();
              case 1:
                t.add(TurnEntry('n${added++}', rnd.nextInt(6)));
              case 2:
                if (t.ids.isNotEmpty) {
                  t.remove(t.ids[rnd.nextInt(t.ids.length)]);
                }
              case 3:
                if (t.ids.isNotEmpty) t.delay(t.ids[rnd.nextInt(t.ids.length)]);
              case 4:
                final n = rnd.nextInt(9);
                final saved = jsonEncode(t.toJson());
                final ahead = t.peek(n);
                final twin = _t(const [])
                  ..restore(jsonDecode(saved) as Map<String, Object?>);
                expect(
                  [for (var i = 0; i < ahead.length; i++) twin.next()!],
                  ahead,
                  reason: 'run $run step $step',
                );
                expect(
                  ahead.length,
                  t.length == 0 ? 0 : n,
                  reason: 'run $run step $step',
                );
            }
          }
        }
      },
    );
  });

  group('add', () {
    test('a newcomer slots in among those still waiting, by speed', () {
      final t = _t(const [
        TurnEntry('a', 10),
        TurnEntry('b', 30),
        TurnEntry('c', 20),
        TurnEntry('d', 5),
      ]);
      // order b, c, a, d; current b
      t.add(const TurnEntry('n', 15));
      expect(_take(t, 4), ['c', 'n', 'a', 'd']);
    });

    test('faster than everyone waiting goes right after the current one', () {
      final t = _t();
      t.add(const TurnEntry('fast', 999));
      expect(t.current, 'b', reason: 'the current turn is not taken away');
      expect(t.next(), 'fast');
    });

    test('slower than everyone goes last this round', () {
      final t = _t();
      t.add(const TurnEntry('slow', -1));
      expect(_take(t, 3), ['c', 'a', 'slow']);
    });

    test('equal to a waiting one goes after it', () {
      final t = _t(const [
        TurnEntry('a', 30),
        TurnEntry('b', 20),
        TurnEntry('c', 10),
      ]);
      t.add(const TurnEntry('n', 20));
      expect(_take(t, 3), ['b', 'n', 'c']);
    });

    test('adding to an empty order makes the newcomer current', () {
      final t = _t(const []);
      t.add(const TurnEntry('only', 3));
      expect(t.current, 'only');
      expect(t.round, 1);
    });

    test('a newcomer takes part in the following rounds by its speed', () {
      final t = _t();
      t.add(const TurnEntry('n', 25));
      _take(t, 4); // finish round 1
      expect(t.round, 2);
      expect(t.current, 'b');
      expect(_take(t, 2), ['n', 'c']);
    });

    test('added while the current one is last in the round', () {
      final t = _t();
      _take(t, 2); // current: a (last)
      t.add(const TurnEntry('n', 50));
      expect(t.current, 'a');
      expect(t.next(), 'n');
    });
  });

  group('remove', () {
    test('unknown id returns false and changes nothing', () {
      final t = _t();
      expect(t.remove('zzz'), isFalse);
      expect([t.length, t.current], [3, 'b']);
    });

    test('removing someone waiting takes their turn away', () {
      final t = _t();
      expect(t.remove('c'), isTrue);
      expect(_take(t, 2), ['a', 'b']);
      expect(t.contains('c'), isFalse);
    });

    test('removing someone who already acted keeps the current turn', () {
      final t = _t();
      _take(t, 2); // order b c a; acted b, c; current a
      expect(t.remove('b'), isTrue);
      expect(t.current, 'a');
      expect(t.next(), 'c', reason: 'a new round: c then a');
    });

    test('removing the current one passes the turn on, skipping nobody', () {
      final t = _t();
      expect(t.remove('b'), isTrue);
      expect(t.current, 'c');
      expect(t.next(), 'a');
    });

    test('removing the last one of the round starts the next round', () {
      final t = _t();
      _take(t, 2); // current a, the last
      expect(t.round, 1);
      t.remove('a');
      expect(t.round, 2);
      expect(t.current, 'b');
    });

    test('removing everyone leaves nobody and keeps the round number', () {
      final t = _t();
      for (final id in ['a', 'b', 'c']) {
        t.remove(id);
      }
      expect([t.current, t.length, t.round], [null, 0, 1]);
      t.add(const TurnEntry('new', 1));
      expect(t.current, 'new');
    });

    test('removing then re-adding the same id works', () {
      final t = _t();
      t.remove('c');
      t.add(const TurnEntry('c', 20));
      expect(t.contains('c'), isTrue);
      expect(t.length, 3);
    });
  });

  group('delay', () {
    test('sends a waiting participant to the end of the round', () {
      final t = _t(const [
        TurnEntry('a', 40),
        TurnEntry('b', 30),
        TurnEntry('c', 20),
        TurnEntry('d', 10),
      ]);
      expect(t.delay('b'), isTrue);
      expect(_take(t, 3), ['c', 'd', 'b']);
    });

    test('delaying the current one hands the turn on', () {
      final t = _t();
      expect(t.delay('b'), isTrue);
      expect(t.current, 'c');
      expect(_take(t, 2), ['a', 'b']);
    });

    test('the delay lasts one round; the next round is by speed again', () {
      final t = _t();
      t.delay('b');
      _take(t, 3);
      expect(t.round, 2);
      expect(t.current, 'b');
    });

    test('false for unknown, already acted, or already last', () {
      final t = _t();
      expect(t.delay('nobody'), isFalse);
      expect(t.delay('a'), isFalse, reason: 'a is last this round');
      t.next(); // c current; b already acted
      expect(t.delay('b'), isFalse);
      final before = t.toJson();
      expect(t.delay('b'), isFalse);
      expect(t.toJson(), before);
    });

    test('a lone participant cannot be delayed', () {
      final t = _t(const [TurnEntry('solo', 1)]);
      expect(t.delay('solo'), isFalse);
    });
  });

  group('invariants under random play', () {
    test('everyone who is there all round acts exactly once per round', () {
      final rnd = Random(12);
      for (var run = 0; run < 120; run++) {
        final t = _t([
          for (var i = 0; i < 1 + rnd.nextInt(5); i++)
            TurnEntry('p$i', rnd.nextInt(5)),
        ]);
        var added = 0;
        // For the round in progress: who acted, and who was present all along.
        var round = t.round;
        final acted = <String>[if (t.current != null) t.current!];
        var steady = {...t.ids};
        void closeRound() {
          for (final id in steady) {
            expect(
              acted.where((a) => a == id).length,
              1,
              reason:
                  'run $run round $round: $id acted ${acted.where((a) => a == id).length}x ($acted)',
            );
          }
          expect(
            acted.toSet().length,
            acted.length,
            reason: 'someone acted twice: $acted',
          );
        }

        for (var step = 0; step < 60; step++) {
          switch (rnd.nextInt(6)) {
            case 0 || 1 || 2:
              final before = t.round;
              final who = t.next();
              if (who == null) break;
              if (t.round != before) {
                closeRound();
                round = t.round;
                acted
                  ..clear()
                  ..add(who);
                steady = {...t.ids};
              } else {
                acted.add(who);
              }
            case 3:
              t.add(TurnEntry('n${added++}', rnd.nextInt(5)));
            // A newcomer is not "steady": it may join mid-round.
            case 4:
              if (t.ids.isEmpty) break;
              final id = t.ids[rnd.nextInt(t.ids.length)];
              final cur = t.current;
              final roundBefore = t.round;
              t.remove(id);
              steady.remove(id);
              if (t.round != roundBefore) {
                // Removing the last of the round started a new one.
                closeRound();
                round = t.round;
                acted.clear();
                if (t.current != null) acted.add(t.current!);
                steady = {...t.ids};
              } else if (id == cur && t.current != null) {
                acted.add(t.current!);
              }
              acted.remove(id);
            case 5:
              if (t.ids.isEmpty) break;
              final cur = t.current;
              final id = t.ids[rnd.nextInt(t.ids.length)];
              final moved = t.delay(id);
              if (moved && id == cur) {
                // The delayed one has not really acted yet; the turn moved on.
                acted.remove(id);
                acted.add(t.current!);
              }
          }
          expect(t.ids.toSet().length, t.ids.length);
          expect(t.length, t.ids.length);
          if (t.length > 0) {
            expect(t.ids, contains(t.current));
          } else {
            expect(t.current, isNull);
          }
        }
      }
    });
  });

  group('save and restore', () {
    TurnOrder midBattle() {
      final t = _t(const [
        TurnEntry('a', 40),
        TurnEntry('b', 30),
        TurnEntry('c', 20),
        TurnEntry('d', 10),
      ]);
      t.next();
      t.add(const TurnEntry('n', 25));
      t.delay('c');
      return t;
    }

    test('a round trip resumes with identical turns', () {
      final a = midBattle();
      final saved = jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
      final b = _t(const [TurnEntry('zzz', 1)]);
      expect(b.restore(saved).isSuccess, isTrue);
      expect(
        [b.current, b.round, b.ids, b.length],
        [a.current, a.round, a.ids, a.length],
      );
      expect(b.peek(20), a.peek(20));
      expect(_take(b, 12), _take(a, 12));
    });

    test('the round number is saved', () {
      final a = _t();
      _take(a, 7); // two full rounds and one turn
      expect(a.round, 3);
      final b = _t();
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect(b.round, 3);
      expect(b.current, a.current);
    });

    test('an empty battle round trips', () {
      final a = _t(const []);
      final b = _t();
      expect(b.restore(a.toJson()).isSuccess, isTrue);
      expect([b.current, b.length], [null, 0]);
    });

    test('registration order survives, so ties still break the same way', () {
      final a = _t(const [TurnEntry('z', 5), TurnEntry('a', 5)]);
      final b = _t();
      b.restore(a.toJson());
      expect(_take(b, 4), _take(a, 4));
      expect(b.ids, ['z', 'a']);
    });

    test('bad saves fail with validation and change nothing', () {
      final t = midBattle();
      final before = jsonEncode(t.toJson());
      final good = t.toJson();
      Map<String, Object?> with_(String k, Object? v) => {...good, k: v};
      final entries = (good['entries'] as List).cast<Map<String, Object?>>();
      final order = (good['order'] as List).cast<String>();
      for (final bad in <Map<String, Object?>>[
        {},
        with_('round', 0),
        with_('round', 'x'),
        with_('index', -1),
        with_('index', order.length),
        with_('index', 'x'),
        with_('order', 'x'),
        with_('order', [...order.skip(1)]),
        with_('order', [...order, 'extra']),
        with_('order', [order.first, order.first, ...order.skip(2)]),
        with_('order', [1, 2, 3, 4, 5]),
        with_('entries', 'x'),
        with_('entries', [...entries, entries.first]),
        with_('entries', [
          {'id': '', 'speed': 1},
          ...entries.skip(1),
        ]),
        with_('entries', [
          {'id': 'a', 'speed': 'fast'},
          ...entries.skip(1),
        ]),
        with_('entries', [5, ...entries.skip(1)]),
        {...good, 'order': <String>[], 'index': 0},
        with_('entries', [
          {'id': ' ', 'speed': 1},
          ...entries.skip(1),
        ]),
        with_('order', [...order.skip(1), 'stranger']),
        {
          'round': 1,
          'index': 0,
          'order': [' '],
          'entries': [
            {'id': ' ', 'speed': 1},
          ],
        },
        with_('order', [...order, 5]),
        {'round': 1, 'index': 1, 'order': <String>[], 'entries': <Object>[]},
      ]) {
        final r = t.restore(bad);
        expect(r, isA<SdkFailure<void>>(), reason: '$bad');
        expect((r as SdkFailure<void>).kind, SdkErrorKind.validation);
        expect(jsonEncode(t.toJson()), before, reason: '$bad');
      }
    });
  });
}
