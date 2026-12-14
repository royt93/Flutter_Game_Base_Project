import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/player_progression_service.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/xp_curve.dart';

List<LevelDefinition> _ok(SdkResult<List<LevelDefinition>> r) {
  expect(r, isA<SdkSuccess<List<LevelDefinition>>>(), reason: '$r');
  return (r as SdkSuccess<List<LevelDefinition>>).value;
}

List<int> _costs(List<LevelDefinition> t) => [for (final d in t) d.xpToNext];

void _fails(SdkResult<List<LevelDefinition>> r, {String? part}) {
  expect(r, isA<SdkFailure<List<LevelDefinition>>>(), reason: '$r');
  final f = r as SdkFailure<List<LevelDefinition>>;
  expect(f.kind, SdkErrorKind.validation);
  if (part != null) expect(f.message, contains(part));
}

void main() {
  group('shape of every table', () {
    test('levels are 1..n, the last one is the maximum (xpToNext 0)', () {
      final t = _ok(XpCurve.linear(levels: 5, baseXp: 10, increment: 5));
      expect([for (final d in t) d.level], [1, 2, 3, 4, 5]);
      expect(t.last.xpToNext, 0);
      expect(t.take(4).every((d) => d.xpToNext > 0), isTrue);
    });

    test('a single level is just a maximum level', () {
      for (final r in [
        XpCurve.linear(levels: 1, baseXp: 5),
        XpCurve.exponential(levels: 1, baseXp: 5, growth: 2),
        XpCurve.fromSteps(const []),
      ]) {
        final t = _ok(r);
        expect(t, hasLength(1));
        expect([t.single.level, t.single.xpToNext], [1, 0]);
      }
    });

    test('tables are accepted by PlayerProgressionService math', () {
      final t = _ok(XpCurve.exponential(levels: 5, baseXp: 100, growth: 1.5));
      expect(levelForTotalXp(t, 0), 1);
      expect(levelForTotalXp(t, 99), 1);
      expect(levelForTotalXp(t, 100), 2);
      expect(levelForTotalXp(t, 100 + 150 + 225 + 338), 5);
      expect(levelForTotalXp(t, 1 << 30), 5);
    });
  });

  group('linear', () {
    test('costs grow by the increment', () {
      expect(
        _costs(_ok(XpCurve.linear(levels: 5, baseXp: 100, increment: 50))),
        [100, 150, 200, 250, 0],
      );
    });

    test('increment 0 (the default) is flat', () {
      expect(_costs(_ok(XpCurve.linear(levels: 4, baseXp: 7))), [7, 7, 7, 0]);
    });

    test('maxXpPerLevel caps the cost', () {
      expect(
        _costs(
          _ok(
            XpCurve.linear(
              levels: 6,
              baseXp: 10,
              increment: 5,
              maxXpPerLevel: 25,
            ),
          ),
        ),
        [10, 15, 20, 25, 25, 0],
      );
    });

    test('a cap equal to baseXp makes it flat', () {
      expect(
        _costs(
          _ok(
            XpCurve.linear(
              levels: 4,
              baseXp: 10,
              increment: 99,
              maxXpPerLevel: 10,
            ),
          ),
        ),
        [10, 10, 10, 0],
      );
    });

    test('bad parameters are validation failures', () {
      _fails(XpCurve.linear(levels: 0, baseXp: 10), part: 'levels');
      _fails(XpCurve.linear(levels: -3, baseXp: 10), part: 'levels');
      _fails(XpCurve.linear(levels: 10001, baseXp: 10), part: 'levels');
      _fails(XpCurve.linear(levels: 5, baseXp: 0), part: 'baseXp');
      _fails(XpCurve.linear(levels: 5, baseXp: -1), part: 'baseXp');
      _fails(XpCurve.linear(levels: 5, baseXp: 0x80000000), part: 'baseXp');
      _fails(
        XpCurve.linear(levels: 5, baseXp: 10, increment: -1),
        part: 'increment',
      );
      _fails(
        XpCurve.linear(levels: 5, baseXp: 10, increment: 0x80000000),
        part: 'increment',
      );
      _fails(
        XpCurve.linear(levels: 5, baseXp: 10, maxXpPerLevel: 9),
        part: 'maxXpPerLevel',
      );
    });

    test('the largest level count is accepted', () {
      final t = _ok(XpCurve.linear(levels: XpCurve.maxLevels, baseXp: 1));
      expect(t, hasLength(XpCurve.maxLevels));
    });

    test('the total must fit: overflow is rejected, never wrapped', () {
      _fails(XpCurve.linear(levels: 3, baseXp: 0x7fffffff), part: 'overflow');
      _ok(XpCurve.linear(levels: 2, baseXp: 0x7fffffff));
      _fails(
        XpCurve.linear(levels: 10000, baseXp: 1, increment: 100000),
        part: 'overflow',
      );
    });
  });

  group('exponential', () {
    test('doubling', () {
      expect(
        _costs(_ok(XpCurve.exponential(levels: 6, baseXp: 10, growth: 2))),
        [10, 20, 40, 80, 160, 0],
      );
    });

    test('halves round up (the documented example)', () {
      expect(
        _costs(_ok(XpCurve.exponential(levels: 5, baseXp: 100, growth: 1.5))),
        [100, 150, 225, 338, 0],
      );
    });

    test('rounds to the nearest whole number', () {
      expect(
        _costs(_ok(XpCurve.exponential(levels: 5, baseXp: 3, growth: 1.1))),
        [3, 3, 4, 4, 0],
      );
    });

    test('growth 1 is flat', () {
      expect(
        _costs(_ok(XpCurve.exponential(levels: 4, baseXp: 7, growth: 1))),
        [7, 7, 7, 0],
      );
    });

    test('a cap stops the growth', () {
      expect(
        _costs(
          _ok(
            XpCurve.exponential(
              levels: 8,
              baseXp: 100,
              growth: 1.25,
              maxXpPerLevel: 200,
            ),
          ),
        ),
        [100, 125, 156, 195, 200, 200, 200, 0],
      );
    });

    test('with a cap, huge growth over many levels is fine (no overflow)', () {
      final t = _ok(
        XpCurve.exponential(
          levels: 200,
          baseXp: 10,
          growth: 1000,
          maxXpPerLevel: 5000,
        ),
      );
      expect(t.take(199).map((d) => d.xpToNext).reduce(max), 5000);
      expect(t.last.xpToNext, 0);
    });

    test('without a cap, an over-large cost is rejected', () {
      _fails(
        XpCurve.exponential(levels: 200, baseXp: 10, growth: 1000),
        part: 'costs too much',
      );
      _fails(
        XpCurve.exponential(levels: 3, baseXp: 0x7fffffff, growth: 2),
        part: 'costs too much',
      );
    });

    test('a cost of exactly the limit is accepted (one level to leave)', () {
      expect(
        _costs(
          _ok(XpCurve.exponential(levels: 2, baseXp: 0x7fffffff, growth: 2)),
        ),
        [0x7fffffff, 0],
      );
    });

    test('a cap above the supported limit is rejected', () {
      _fails(
        XpCurve.exponential(
          levels: 3,
          baseXp: 10,
          growth: 2,
          maxXpPerLevel: 0x80000000,
        ),
        part: 'maxXpPerLevel',
      );
      _fails(
        XpCurve.linear(levels: 3, baseXp: 10, maxXpPerLevel: 0x80000000),
        part: 'maxXpPerLevel',
      );
      _ok(
        XpCurve.exponential(
          levels: 2,
          baseXp: 10,
          growth: 2,
          maxXpPerLevel: 0x7fffffff,
        ),
      );
    });

    test('cumulative overflow is caught at the exact edge', () {
      // 1 + 2 + 4 + ... + 2^30 = 2^31 - 1, exactly the supported total.
      _ok(XpCurve.exponential(levels: 32, baseXp: 1, growth: 2));
      // One level more makes the last cost 2^31, over the per-level limit.
      _fails(
        XpCurve.exponential(levels: 33, baseXp: 1, growth: 2),
        part: 'costs too much',
      );
      // Every level is under the per-level limit, yet the total (2.9e9, reached
      // at level 35) overflows.
      _fails(
        XpCurve.exponential(levels: 36, baseXp: 1000, growth: 1.5),
        part: 'overflow',
      );
    });

    test('bad growth is a validation failure', () {
      for (final g in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
        0.99,
        0.0,
        -2.0,
      ]) {
        _fails(
          XpCurve.exponential(levels: 5, baseXp: 10, growth: g),
          part: 'growth',
        );
      }
    });

    test('the common checks apply too', () {
      _fails(XpCurve.exponential(levels: 0, baseXp: 10, growth: 2));
      _fails(XpCurve.exponential(levels: 5, baseXp: 0, growth: 2));
      _fails(
        XpCurve.exponential(levels: 5, baseXp: 10, growth: 2, maxXpPerLevel: 5),
        part: 'maxXpPerLevel',
      );
    });
  });

  group('fromSteps', () {
    test('adds a maximum level after the given costs', () {
      final t = _ok(XpCurve.fromSteps([100, 100, 250]));
      expect(_costs(t), [100, 100, 250, 0]);
      expect([for (final d in t) d.level], [1, 2, 3, 4]);
    });

    test('a decreasing, zero or negative cost is rejected', () {
      _fails(XpCurve.fromSteps([100, 50]), part: 'non-decreasing');
      _fails(XpCurve.fromSteps([0, 10]), part: 'xpToNext > 0');
      _fails(XpCurve.fromSteps([10, -5]));
    });

    test('too many levels and overflow are rejected', () {
      _fails(
        XpCurve.fromSteps(List.filled(XpCurve.maxLevels, 1)),
        part: 'levels',
      );
      _ok(XpCurve.fromSteps(List.filled(XpCurve.maxLevels - 1, 1)));
      _fails(XpCurve.fromSteps([0x7fffffff, 0x7fffffff]), part: 'overflow');
    });

    test('the list is not kept (changing it later changes nothing)', () {
      final src = [10, 20];
      final t = _ok(XpCurve.fromSteps(src));
      src[0] = 999;
      expect(_costs(t), [10, 20, 0]);
    });
  });

  group('property: every table that comes back is valid', () {
    test('random parameters never yield an invalid table or a throw', () {
      final rnd = Random(21);
      var good = 0, bad = 0;
      for (var i = 0; i < 4000; i++) {
        final levels = rnd.nextInt(60) - 3;
        final base = rnd.nextInt(5000) - 10;
        final inc = rnd.nextInt(2000) - 50;
        final growth = 0.8 + rnd.nextDouble() * 2.2;
        final cap = rnd.nextBool() ? null : rnd.nextInt(6000) - 100;
        for (final r in [
          XpCurve.linear(
            levels: levels,
            baseXp: base,
            increment: inc,
            maxXpPerLevel: cap,
          ),
          XpCurve.exponential(
            levels: levels,
            baseXp: base,
            growth: growth,
            maxXpPerLevel: cap,
          ),
        ]) {
          if (r is SdkSuccess<List<LevelDefinition>>) {
            good++;
            expect(validateLevelCurve(r.value), isNull, reason: '$r');
            expect(r.value, hasLength(levels));
          } else {
            bad++;
          }
        }
      }
      expect(good, greaterThan(500));
      expect(bad, greaterThan(500));
    });
  });
}
