import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/dice_roller.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';

DiceExpression _p(String s) {
  final r = DiceExpression.parse(s);
  expect(r, isA<SdkSuccess<DiceExpression>>(), reason: '"$s" -> $r');
  return (r as SdkSuccess<DiceExpression>).value;
}

void _bad(String s, {String? part}) {
  final r = DiceExpression.parse(s);
  expect(r, isA<SdkFailure<DiceExpression>>(), reason: '"$s" -> $r');
  final f = r as SdkFailure<DiceExpression>;
  expect(f.kind, SdkErrorKind.validation);
  if (part != null) expect(f.message, contains(part), reason: '"$s"');
}

void main() {
  group('parse: valid text', () {
    test('the common shapes', () {
      expect(_p('2d6+3'), DiceExpression(count: 2, sides: 6, modifier: 3));
      expect(_p('d20'), DiceExpression(count: 1, sides: 20));
      expect(_p('1d8-1'), DiceExpression(count: 1, sides: 8, modifier: -1));
      expect(_p('10d10'), DiceExpression(count: 10, sides: 10));
      expect(_p('3d4+0'), DiceExpression(count: 3, sides: 4));
      expect(_p('3d4-0'), DiceExpression(count: 3, sides: 4));
    });

    test('spaces anywhere and either letter case', () {
      for (final s in [
        ' 2 d 6 + 3 ',
        '2D6+3',
        '2d6 +3',
        ' 2d6+ 3',
        '\t2d6\n+3',
      ]) {
        expect(
          _p(s),
          DiceExpression(count: 2, sides: 6, modifier: 3),
          reason: s,
        );
      }
    });

    test('leading zeros are fine', () {
      expect(_p('02d006+003'), DiceExpression(count: 2, sides: 6, modifier: 3));
    });

    test('the limits are inclusive', () {
      expect(_p('100d2'), DiceExpression(count: 100, sides: 2));
      expect(_p('1d1000'), DiceExpression(count: 1, sides: 1000));
      expect(_p('1d6+10000').modifier, 10000);
      expect(_p('1d6-10000').modifier, -10000);
    });
  });

  group('parse: bad text never throws', () {
    test('empty, blank and wrong shapes', () {
      for (final s in [
        '',
        '   ',
        'd',
        '2d',
        '2',
        '2d6+',
        '2d6-',
        '2d6+x',
        'd+3',
        '2d6++3',
        '2d6+-3',
        '+2d6',
        '-2d6',
        '2d6d6',
        '2x6',
        '2d6 3',
        '2d6+3+4',
        '2d6+1d4',
        '2d6k1',
        '2.5d6',
        '2d6.5',
        '2d6+1.5',
        'abc',
        '٢d٦',
        '2d6​+3',
        '(2d6)',
        '2d6;DROP',
      ]) {
        _bad(s);
      }
    });

    test('zero and one-sided dice', () {
      _bad('0d6', part: 'dice must be');
      _bad('1d0', part: 'sides');
      _bad('1d1', part: 'sides');
      _bad('d1', part: 'sides');
    });

    test('over the limits', () {
      _bad('101d6', part: 'dice');
      _bad('1d1001', part: 'sides');
      _bad('1d6+10001', part: 'modifier');
      _bad('1d6-10001', part: 'modifier');
    });

    test('numbers too big for an int are rejected, not thrown', () {
      _bad('99999999999999999999d6', part: 'too large');
      _bad('1d99999999999999999999', part: 'too large');
      _bad('1d6+99999999999999999999', part: 'too large');
    });

    test('a space may not split a number', () {
      _bad('2d6 3', part: 'space');
      _bad('2 3d6', part: 'space');
      _bad('2d6+ 1 0', part: 'space');
      _bad('1 0d6', part: 'space');
    });

    test('very long text is rejected quickly, spaces included', () {
      final sw = Stopwatch()..start();
      _bad('${'1' * 100000}d6', part: 'too long');
      _bad('${' ' * 100000}2d6', part: 'too long');
      _bad('2d6${' ' * 100000}', part: 'too long');
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('the length cap is 64 characters, counted before spaces go', () {
      expect(
        _p('${' ' * 29}2d6+3${' ' * 29}'),
        DiceExpression(count: 2, sides: 6, modifier: 3),
      );
      final edge = '2d6+3'.padRight(64);
      expect(edge.length, 64);
      expect(_p(edge), DiceExpression(count: 2, sides: 6, modifier: 3));
      _bad('2d6+3'.padRight(65), part: 'too long');
    });
  });

  group('constructor', () {
    test('out-of-range values are ArgumentErrors', () {
      expect(() => DiceExpression(count: 0, sides: 6), throwsArgumentError);
      expect(() => DiceExpression(count: 101, sides: 6), throwsArgumentError);
      expect(() => DiceExpression(count: 1, sides: 1), throwsArgumentError);
      expect(() => DiceExpression(count: 1, sides: 1001), throwsArgumentError);
      expect(
        () => DiceExpression(count: 1, sides: 6, modifier: 10001),
        throwsArgumentError,
      );
      expect(
        () => DiceExpression(count: 1, sides: 6, modifier: -10001),
        throwsArgumentError,
      );
    });

    test('the limits themselves are accepted', () {
      expect(
        () => DiceExpression(count: 100, sides: 1000, modifier: 10000),
        returnsNormally,
      );
      expect(
        () => DiceExpression(count: 1, sides: 2, modifier: -10000),
        returnsNormally,
      );
    });
  });

  group('min, max, toString and equality', () {
    test('min and max include the modifier', () {
      final e = _p('2d6+3');
      expect([e.min, e.max], [5, 15]);
      final f = _p('3d4-2');
      expect([f.min, f.max], [1, 10]);
      expect([_p('1d20').min, _p('1d20').max], [1, 20]);
    });

    test('toString is the standard form', () {
      expect(_p('d20').toString(), '1d20');
      expect(_p(' 2D6 + 3 ').toString(), '2d6+3');
      expect(_p('3d4-1').toString(), '3d4-1');
      expect(_p('2d6+0').toString(), '2d6');
    });

    test('toString parses back to an equal expression (all shapes)', () {
      final rnd = Random(2);
      for (var i = 0; i < 500; i++) {
        final e = DiceExpression(
          count: 1 + rnd.nextInt(100),
          sides: 2 + rnd.nextInt(999),
          modifier: rnd.nextInt(20001) - 10000,
        );
        expect(_p(e.toString()), e, reason: '$e');
        expect(_p(e.toString()).hashCode, e.hashCode);
      }
    });

    test('equal and different expressions', () {
      expect(_p('2d6+3') == _p('2D6 + 3'), isTrue);
      expect(_p('2d6+3') == _p('2d6+4'), isFalse);
      expect(_p('2d6+3') == _p('3d6+3'), isFalse);
      expect(_p('2d6+3') == _p('2d8+3'), isFalse);
    });
  });

  group('roll', () {
    test('every die is 1..sides and the total adds up', () {
      final e = _p('5d8+7');
      final r = Random(1);
      for (var i = 0; i < 2000; i++) {
        final roll = e.roll(r);
        expect(roll.rolls, hasLength(5));
        expect(roll.rolls.every((d) => d >= 1 && d <= 8), isTrue);
        expect(roll.modifier, 7);
        expect(roll.total, roll.rolls.reduce((a, b) => a + b) + 7);
        expect(roll.total, inInclusiveRange(e.min, e.max));
      }
    });

    test('the extremes really occur (min and max are reachable)', () {
      final e = _p('2d2');
      final totals = {for (var i = 0; i < 400; i++) e.roll(Random(i)).total};
      expect(totals, {2, 3, 4});
    });

    test('a negative modifier can make the total negative', () {
      final e = _p('1d2-10');
      expect(e.roll(Random(1)).total, lessThan(0));
    });

    test('the same seed gives the same rolls', () {
      List<int> run(int seed) {
        final r = SeededRandom(seed);
        return [for (var i = 0; i < 20; i++) _p('3d6+1').roll(r).total];
      }

      expect(run(5), run(5));
      expect(run(5), isNot(run(6)));
    });

    test('rolling advances the generator (a second roll differs)', () {
      final r = Random(3);
      final e = _p('10d1000');
      expect(e.roll(r).rolls, isNot(e.roll(r).rolls));
    });

    test('faces are about equally likely (6000 rolls of 1d6)', () {
      final e = _p('1d6');
      final r = Random(42);
      final counts = List.filled(7, 0);
      for (var i = 0; i < 6000; i++) {
        counts[e.roll(r).rolls.single]++;
      }
      for (var face = 1; face <= 6; face++) {
        expect(
          counts[face],
          inInclusiveRange(850, 1150),
          reason: 'face $face: $counts',
        );
      }
      expect(counts[0], 0);
    });

    test('the sum of 2d6 peaks at 7, as it should', () {
      final e = _p('2d6');
      final r = Random(5);
      final counts = <int, int>{};
      for (var i = 0; i < 9000; i++) {
        final t = e.roll(r).total;
        counts[t] = (counts[t] ?? 0) + 1;
      }
      expect(counts[7]!, greaterThan(counts[2]! * 3));
      expect(counts[7]!, greaterThan(counts[12]! * 3));
      expect(counts[7]!, greaterThan(counts[4]!));
    });

    test('DiceRoll has a readable toString', () {
      expect(
        const DiceRoll(rolls: [2, 3], modifier: 1).toString(),
        'DiceRoll([2, 3], 1 = 6)',
      );
    });
  });
}
