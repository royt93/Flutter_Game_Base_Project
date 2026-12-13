import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/star_thresholds.dart';

StarThresholds _score() => StarThresholds(thresholds: [100, 250, 500]);
StarThresholds _moves() =>
    StarThresholds(thresholds: [20, 15, 10], lowerIsBetter: true);

void main() {
  group('validation', () {
    test('size must be 1 to 5', () {
      expect(() => StarThresholds(thresholds: []), throwsArgumentError);
      expect(
        () => StarThresholds(thresholds: [1, 2, 3, 4, 5, 6]),
        throwsArgumentError,
      );
      expect(() => StarThresholds(thresholds: [1]), returnsNormally);
      expect(
        () => StarThresholds(thresholds: [1, 2, 3, 4, 5]),
        returnsNormally,
      );
    });

    test('NaN and infinite thresholds are rejected', () {
      expect(
        () => StarThresholds(thresholds: [1, double.nan]),
        throwsArgumentError,
      );
      expect(
        () => StarThresholds(thresholds: [1, double.infinity]),
        throwsArgumentError,
      );
      expect(
        () => StarThresholds(thresholds: [double.negativeInfinity, 5]),
        throwsArgumentError,
      );
    });

    test('a single NaN threshold is rejected too', () {
      expect(
        () => StarThresholds(thresholds: [double.nan]),
        throwsArgumentError,
      );
      expect(
        () => StarThresholds(thresholds: [double.nan], lowerIsBetter: true),
        throwsArgumentError,
      );
    });

    test('order must be strict', () {
      for (final bad in [
        [10, 10, 20],
        [10, 5, 20],
        [30, 20, 25],
      ]) {
        expect(
          () => StarThresholds(thresholds: bad),
          throwsArgumentError,
          reason: '$bad',
        );
      }
      for (final bad in [
        [10, 10, 5],
        [10, 20, 5],
        [1, 2, 3],
      ]) {
        expect(
          () => StarThresholds(thresholds: bad, lowerIsBetter: true),
          throwsArgumentError,
          reason: '$bad',
        );
      }
    });

    test('the table is copied and unmodifiable', () {
      final src = [1, 2, 3];
      final t = StarThresholds(thresholds: src);
      src[0] = 99;
      src.add(4);
      expect(t.thresholds, [1, 2, 3]);
      expect(() => t.thresholds.add(5), throwsUnsupportedError);
      expect(t.maxStars, 3);
    });

    test('ints and doubles mix', () {
      expect(StarThresholds(thresholds: [1, 2.5, 3]).starsFor(2.5), 2);
    });
  });

  group('starsFor (higher is better)', () {
    test('below, on and above each threshold', () {
      final t = _score();
      expect(
        {
          for (final v in [-5, 0, 99, 99.9, 100, 101, 249, 250, 499, 500, 9999])
            v: t.starsFor(v),
        },
        {
          -5: 0,
          0: 0,
          99: 0,
          99.9: 0,
          100: 1,
          101: 1,
          249: 1,
          250: 2,
          499: 2,
          500: 3,
          9999: 3,
        },
      );
    });

    test('one threshold', () {
      final t = StarThresholds(thresholds: [10]);
      expect([t.starsFor(9), t.starsFor(10), t.starsFor(11)], [0, 1, 1]);
    });

    test('negative thresholds work', () {
      final t = StarThresholds(thresholds: [-10, 0, 10]);
      expect(
        [t.starsFor(-11), t.starsFor(-10), t.starsFor(0), t.starsFor(10)],
        [0, 1, 2, 3],
      );
    });

    test('NaN earns nothing and infinity earns everything', () {
      expect(_score().starsFor(double.nan), 0);
      expect(_score().starsFor(double.infinity), 3);
      expect(_score().starsFor(double.negativeInfinity), 0);
    });
  });

  group('starsFor (lower is better)', () {
    test('below, on and above each threshold', () {
      final t = _moves();
      expect(
        {
          for (final v in [0, 9, 10, 11, 15, 16, 20, 21, 100]) v: t.starsFor(v),
        },
        {0: 3, 9: 3, 10: 3, 11: 2, 15: 2, 16: 1, 20: 1, 21: 0, 100: 0},
      );
    });

    test('NaN earns nothing and negative infinity earns everything', () {
      expect(_moves().starsFor(double.nan), 0);
      expect(_moves().starsFor(double.negativeInfinity), 3);
      expect(_moves().starsFor(double.infinity), 0);
    });
  });

  group('nextThreshold', () {
    test('points at the next unreached threshold', () {
      final t = _score();
      expect(
        [t.nextThreshold(0), t.nextThreshold(100), t.nextThreshold(300)],
        [100, 250, 500],
      );
    });

    test('is null at the maximum', () {
      expect(_score().nextThreshold(500), isNull);
      expect(_moves().nextThreshold(10), isNull);
    });

    test('works when lower is better', () {
      expect(
        [_moves().nextThreshold(99), _moves().nextThreshold(18)],
        [20, 15],
      );
    });
  });

  group('JSON', () {
    test('round trip keeps thresholds and direction', () {
      for (final t in [_score(), _moves()]) {
        final back = StarThresholds.fromJson(
          jsonDecode(jsonEncode(t.toJson())),
        );
        final r = (back as SdkSuccess<StarThresholds>).value;
        expect(r.thresholds, t.thresholds);
        expect(r.lowerIsBetter, t.lowerIsBetter);
      }
    });

    test('lowerIsBetter defaults to false', () {
      final r = StarThresholds.fromJson({
        'thresholds': [1, 2],
      });
      expect((r as SdkSuccess<StarThresholds>).value.lowerIsBetter, isFalse);
    });

    test('bad data fails with validation and never throws', () {
      for (final bad in <Object?>[
        null,
        'x',
        5,
        [],
        {},
        {'thresholds': 'x'},
        {
          'thresholds': [1, 'a'],
        },
        {
          'thresholds': [1, null],
        },
        {'thresholds': []},
        {
          'thresholds': [3, 2, 1],
        },
        {
          'thresholds': [1, 2, 3, 4, 5, 6],
        },
        {
          'thresholds': [1, 1],
        },
        {
          'thresholds': [1, 2],
          'lowerIsBetter': 'yes',
        },
        {
          'thresholds': [1, 2],
          'lowerIsBetter': 1,
        },
        {
          'thresholds': [1, 2],
          'lowerIsBetter': true,
        },
      ]) {
        final r = StarThresholds.fromJson(bad);
        expect(r, isA<SdkFailure<StarThresholds>>(), reason: '$bad');
        expect((r as SdkFailure<StarThresholds>).kind, SdkErrorKind.validation);
      }
    });
  });
}
