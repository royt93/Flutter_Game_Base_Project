import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/elo_rating.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

EloResult _upd(int a, int b, double s, {int k = 32, int? floor}) =>
    (EloRating.update(ratingA: a, ratingB: b, scoreA: s, k: k, floor: floor)
            as SdkSuccess<EloResult>)
        .value;

void _bad(SdkResult<Object?> r) {
  expect(r, isA<SdkFailure<Object?>>());
  expect((r as SdkFailure<Object?>).kind, SdkErrorKind.validation);
}

// (ratingA, ratingB, scoreA, k, floor, expectedA, expectedB). Worked out by a
// separate Python script with the documented rounding (halves away from zero).
const _updates = <(int, int, double, int, int?, int, int)>[
  (1500, 1500, 1.0, 32, null, 1516, 1484),
  (1700, 1500, 1.0, 32, null, 1708, 1492),
  (1700, 1500, 0.0, 32, null, 1676, 1524),
  (1700, 1500, 0.5, 32, null, 1692, 1508),
  (1500, 1700, 1.0, 32, null, 1524, 1676),
  (1500, 1500, 1.0, 1, null, 1501, 1499),
  (1500, 1500, 0.0, 1, null, 1499, 1501),
  (1500, 1500, 0.5, 1, null, 1500, 1500),
  (100, 100, 0.0, 32, 95, 95, 116),
  (0, 0, 0.0, 32, null, 0, 16),
  (10000, 10000, 1.0, 32, null, 10000, 9984),
  (0, 10000, 1.0, 100, null, 100, 9900),
  (10000, 0, 0.0, 100, null, 9900, 100),
  (2000, 1000, 1.0, 40, null, 2000, 1000),
  (1200, 1300, 0.5, 24, 1200, 1203, 1297),
  (1852, 2292, 0.5, 58, 520, 1877, 2267),
  (777, 756, 1.0, 61, 644, 806, 727),
  (762, 385, 0.5, 39, null, 746, 401),
  (2206, 2840, 1.0, 6, null, 2212, 2834),
  (1855, 2678, 1.0, 79, null, 1933, 2600),
  (2552, 61, 1.0, 9, null, 2552, 61),
  (779, 990, 1.0, 4, null, 782, 987),
  (1336, 1804, 1.0, 26, null, 1360, 1780),
  (2622, 1204, 0.5, 1, null, 2622, 1204),
  (1873, 2682, 0.5, 53, null, 1899, 2656),
  (2899, 1040, 0.5, 98, 235, 2850, 1089),
  (1183, 121, 0.0, 73, null, 1110, 194),
  (1640, 441, 0.5, 50, null, 1615, 466),
  (2805, 2, 0.0, 27, null, 2778, 29),
  (1537, 2903, 0.5, 54, 74, 1564, 2876),
  (2578, 813, 1.0, 35, null, 2578, 813),
  (1274, 1362, 0.0, 53, null, 1254, 1382),
  (551, 1009, 1.0, 13, null, 563, 997),
  (1904, 1994, 0.0, 88, null, 1871, 2027),
  (1832, 2084, 0.0, 94, null, 1814, 2102),
  (1717, 2636, 0.5, 15, null, 1724, 2629),
  (871, 1, 0.5, 76, null, 834, 38),
  (863, 767, 0.5, 78, 657, 852, 778),
  (410, 172, 0.0, 28, null, 388, 194),
  (39, 2499, 0.5, 38, null, 58, 2480),
  (304, 369, 0.0, 75, null, 273, 400),
  (63, 2462, 0.5, 48, null, 87, 2438),
  (521, 2405, 0.5, 74, null, 558, 2368),
  (748, 2569, 0.0, 40, 233, 748, 2569),
  (1021, 2971, 0.0, 21, 757, 1021, 2971),
  (2268, 805, 1.0, 50, 494, 2268, 805),
  (321, 1726, 0.0, 14, null, 321, 1726),
  (2098, 1045, 0.0, 95, null, 2003, 1140),
  (1052, 1723, 1.0, 63, 300, 1114, 1661),
  (718, 2950, 0.0, 17, null, 718, 2950),
  (2291, 2676, 1.0, 79, null, 2362, 2605),
  (869, 835, 1.0, 3, null, 870, 834),
  (1685, 1825, 0.0, 8, null, 1683, 1827),
  (1154, 1510, 1.0, 74, null, 1220, 1444),
  (1483, 566, 0.5, 43, 672, 1462, 672),
];

// (ratingA, ratingB, expected score of A), same source.
const _expected = <(int, int, double)>[
  (1500, 1500, 0.5),
  (1700, 1500, 0.7597469266479578),
  (1500, 1700, 0.2402530733520421),
  (1900, 1500, 0.9090909090909091),
  (1500, 1900, 0.09090909090909091),
  (0, 10000, 9.999999999999999e-26),
  (10000, 0, 1.0),
  (1000, 1001, 0.4985608882908471),
  (2500, 100, 0.9999990000010001),
];

void main() {
  group('expectedScore', () {
    for (final (a, b, want) in _expected) {
      test('$a vs $b', () {
        final r = EloRating.expectedScore(a, b) as SdkSuccess<double>;
        expect(r.value, closeTo(want, 1e-12));
      });
    }

    test(
      'the two sides add up to one; strictly inside (0, 1) for real gaps',
      () {
        final rnd = Random(4);
        for (var i = 0; i < 2000; i++) {
          final a = rnd.nextInt(10001), b = rnd.nextInt(10001);
          final ea =
              (EloRating.expectedScore(a, b) as SdkSuccess<double>).value;
          final eb =
              (EloRating.expectedScore(b, a) as SdkSuccess<double>).value;
          expect(ea + eb, closeTo(1, 1e-12));
          expect(ea >= 0 && ea <= 1, isTrue, reason: '$a vs $b: $ea');
          if ((a - b).abs() <= 3000) {
            expect(ea > 0 && ea < 1, isTrue, reason: '$a vs $b: $ea');
          }
        }
      },
    );

    test('a huge gap rounds to a sure win, which moves no points', () {
      final e = EloRating.expectedScore(10000, 0) as SdkSuccess<double>;
      expect(e.value, 1.0);
      expect(_upd(10000, 0, 1), const EloResult(ratingA: 10000, ratingB: 0));
    });

    test('out-of-range ratings are validation failures', () {
      _bad(EloRating.expectedScore(-1, 1500));
      _bad(EloRating.expectedScore(1500, -1));
      _bad(EloRating.expectedScore(10001, 1500));
      _bad(EloRating.expectedScore(1500, 10001));
      expect(EloRating.expectedScore(0, 10000), isA<SdkSuccess<double>>());
    });
  });

  group('update, worked values', () {
    for (final (a, b, s, k, floor, wantA, wantB) in _updates) {
      test('$a vs $b score $s k $k floor $floor', () {
        final r = _upd(a, b, s, k: k, floor: floor);
        expect([r.ratingA, r.ratingB], [wantA, wantB]);
      });
    }
  });

  group('update, properties', () {
    test('equal players: the winner gains half of k, the loser loses it', () {
      expect(
        _upd(1500, 1500, 1),
        const EloResult(ratingA: 1516, ratingB: 1484),
      );
      expect(
        _upd(1500, 1500, 0),
        const EloResult(ratingA: 1484, ratingB: 1516),
      );
      expect(
        _upd(1500, 1500, 0.5),
        const EloResult(ratingA: 1500, ratingB: 1500),
      );
    });

    test('half points round away from zero, the same for both sides', () {
      // k = 1 and equal ratings: the change is exactly 0.5.
      expect(
        _upd(1500, 1500, 1, k: 1),
        const EloResult(ratingA: 1501, ratingB: 1499),
      );
      expect(
        _upd(1500, 1500, 0, k: 1),
        const EloResult(ratingA: 1499, ratingB: 1501),
      );
    });

    test('swapping the sides gives the mirror result', () {
      final rnd = Random(7);
      for (var i = 0; i < 1000; i++) {
        final a = rnd.nextInt(3000), b = rnd.nextInt(3000);
        final s = [0.0, 0.5, 1.0][rnd.nextInt(3)];
        final k = 1 + rnd.nextInt(100);
        final x = _upd(a, b, s, k: k);
        final y = _upd(b, a, 1 - s, k: k);
        expect(
          [x.ratingA, x.ratingB],
          [y.ratingB, y.ratingA],
          reason: '$a $b $s $k',
        );
      }
    });

    test('the total is kept exactly when no limit is hit', () {
      final rnd = Random(8);
      for (var i = 0; i < 2000; i++) {
        final a = 200 + rnd.nextInt(2600), b = 200 + rnd.nextInt(2600);
        final s = [0.0, 0.5, 1.0][rnd.nextInt(3)];
        final r = _upd(a, b, s, k: 1 + rnd.nextInt(100));
        expect(r.ratingA + r.ratingB, a + b, reason: '$a $b $s');
      }
    });

    test('a win never lowers you and a loss never raises you', () {
      final rnd = Random(9);
      for (var i = 0; i < 2000; i++) {
        final a = rnd.nextInt(3000), b = rnd.nextInt(3000);
        final win = _upd(a, b, 1);
        final loss = _upd(a, b, 0);
        expect(win.ratingA, greaterThanOrEqualTo(a));
        expect(win.ratingB, lessThanOrEqualTo(b));
        expect(loss.ratingA, lessThanOrEqualTo(a));
        expect(loss.ratingB, greaterThanOrEqualTo(b));
      }
    });

    test('an upset moves more points than an expected win', () {
      final upset = _upd(1500, 1900, 1).ratingA - 1500;
      final expected = _upd(1900, 1500, 1).ratingA - 1900;
      expect(upset, greaterThan(expected));
    });

    test('a bigger k moves ratings further', () {
      expect(
        _upd(1500, 1500, 1, k: 64).ratingA,
        greaterThan(_upd(1500, 1500, 1, k: 16).ratingA),
      );
    });
  });

  group('update, limits', () {
    test('ratings stay inside the range', () {
      expect(
        _upd(10000, 10000, 1),
        const EloResult(ratingA: 10000, ratingB: 9984),
      );
      expect(_upd(0, 0, 0), const EloResult(ratingA: 0, ratingB: 16));
      expect(_upd(0, 10000, 1, k: 100).ratingA, lessThanOrEqualTo(10000));
      expect(_upd(10000, 0, 0, k: 100).ratingB, lessThanOrEqualTo(10000));
    });

    test('one point over the top is cut back to the maximum', () {
      // k = 1 at equal ratings is exactly +0.5, rounded to 1: 10000 + 1.
      expect(
        _upd(10000, 10000, 1, k: 1),
        const EloResult(ratingA: 10000, ratingB: 9999),
      );
      expect(
        _upd(10000, 10000, 0, k: 1),
        const EloResult(ratingA: 9999, ratingB: 10000),
      );
    });

    test('a floor holds a rating up, and the points are not taken', () {
      final r = _upd(100, 100, 0, floor: 95);
      expect(r, const EloResult(ratingA: 95, ratingB: 116));
      expect(r.ratingA + r.ratingB, greaterThan(200));
      expect(_upd(100, 100, 0), const EloResult(ratingA: 84, ratingB: 116));
    });

    test('a floor above the other side lifts that side too', () {
      final r = _upd(1200, 1300, 0.5, k: 24, floor: 1250);
      expect(r.ratingA, greaterThanOrEqualTo(1250));
    });

    test('bad numbers are validation failures and nothing is thrown', () {
      EloResult? okValue(SdkResult<EloResult> r) =>
          r is SdkSuccess<EloResult> ? r.value : null;
      _bad(EloRating.update(ratingA: -1, ratingB: 1500, scoreA: 1));
      _bad(EloRating.update(ratingA: 1500, ratingB: -1, scoreA: 1));
      _bad(EloRating.update(ratingA: 10001, ratingB: 1500, scoreA: 1));
      _bad(EloRating.update(ratingA: 1500, ratingB: 10001, scoreA: 1));
      _bad(EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, k: 0));
      _bad(EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, k: 101));
      _bad(EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, k: -5));
      for (final s in [
        0.25,
        0.75,
        -0.0001,
        1.0001,
        double.nan,
        double.infinity,
      ]) {
        _bad(EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: s));
      }
      _bad(
        EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, floor: -1),
      );
      _bad(
        EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, floor: 10001),
      );
      expect(
        okValue(
          EloRating.update(
            ratingA: 1500,
            ratingB: 1500,
            scoreA: 1,
            k: 100,
            floor: 0,
          ),
        ),
        isNotNull,
      );
      expect(
        okValue(
          EloRating.update(ratingA: 1500, ratingB: 1500, scoreA: 1, k: 1),
        ),
        isNotNull,
      );
      expect(
        okValue(
          EloRating.update(
            ratingA: 1500,
            ratingB: 1500,
            scoreA: 1,
            floor: 10000,
          ),
        ),
        isNotNull,
      );
    });
  });

  group('EloResult', () {
    test('equality, hash and text', () {
      const a = EloResult(ratingA: 1, ratingB: 2);
      expect(a, const EloResult(ratingA: 1, ratingB: 2));
      expect(a.hashCode, const EloResult(ratingA: 1, ratingB: 2).hashCode);
      expect(a, isNot(const EloResult(ratingA: 2, ratingB: 1)));
      expect(a, isNot(const EloResult(ratingA: 1, ratingB: 3)));
      expect(a.toString(), 'EloResult(A 1, B 2)');
    });
  });
}
