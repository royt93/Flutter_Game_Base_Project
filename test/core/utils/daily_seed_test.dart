import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/daily_seed.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';

void main() {
  group('dailySeed: frozen values (computed independently with FNV-1a 32)', () {
    // If any of these change, "today's puzzle" changes for every player.
    const expected = <(String, int, int, int)>[
      ('puzzle', 20800, 0, 1519261199),
      ('puzzle', 20801, 0, 1676474528),
      ('puzzle', 20800, 1, 1502483580),
      ('crossword', 20800, 0, 3345138933),
      ('puzzle', -1, 0, 4092565049),
      ('puzzle', 1099511627776, 0, 2419197374),
      ('ngày-đố', 20800, 0, 1216806657),
      ('a:1', 2, 0, 3961349379),
      ('a', 1, 2, 284690433),
    ];
    for (final (key, day, salt, seed) in expected) {
      test('$key / $day / $salt -> $seed', () {
        expect(dailySeed(gameKey: key, epochDay: day, salt: salt), seed);
      });
    }

    test('salt defaults to 0', () {
      expect(dailySeed(gameKey: 'puzzle', epochDay: 20800), 1519261199);
    });
  });

  group('dailySeed: behaviour', () {
    test('the seed is a non-negative 32-bit number', () {
      for (var d = -400; d < 400; d++) {
        final s = dailySeed(gameKey: 'k', epochDay: d);
        expect(s, inInclusiveRange(0, 0xFFFFFFFF));
      }
    });

    test('same inputs always give the same seed', () {
      expect(
        dailySeed(gameKey: 'p', epochDay: 5, salt: 3),
        dailySeed(gameKey: 'p', epochDay: 5, salt: 3),
      );
    });

    test('different key, day or salt give different seeds', () {
      final base = dailySeed(gameKey: 'puzzle', epochDay: 20800);
      expect(dailySeed(gameKey: 'puzzlf', epochDay: 20800), isNot(base));
      expect(dailySeed(gameKey: 'puzzle', epochDay: 20801), isNot(base));
      expect(
        dailySeed(gameKey: 'puzzle', epochDay: 20800, salt: 1),
        isNot(base),
      );
    });

    test('a colon in the key cannot collide with another day or salt', () {
      // 'a:1' + day 2 and 'a' + day 1 + salt 2 differ even though the text
      // pieces overlap; the last two fields are always numbers.
      expect(
        dailySeed(gameKey: 'a:1', epochDay: 2),
        isNot(dailySeed(gameKey: 'a', epochDay: 1, salt: 2)),
      );
    });

    test('ten years of days give ten years of different seeds', () {
      for (final key in ['puzzle', 'crossword']) {
        final seen = <int>{};
        for (var d = 20000; d < 20000 + 3650; d++) {
          seen.add(dailySeed(gameKey: key, epochDay: d));
        }
        expect(seen.length, 3650, reason: key);
      }
    });

    test('blank keys and negative salts are ArgumentErrors', () {
      for (final k in ['', ' ', '\t\n']) {
        expect(() => dailySeed(gameKey: k, epochDay: 1), throwsArgumentError);
      }
      expect(
        () => dailySeed(gameKey: 'k', epochDay: 1, salt: -1),
        throwsArgumentError,
      );
      expect(
        () => dailySeed(gameKey: 'k', epochDay: 1, salt: 0),
        returnsNormally,
      );
    });
  });

  group('dailyRandom', () {
    test('is a SeededRandom started from dailySeed', () {
      final a = dailyRandom(gameKey: 'puzzle', epochDay: 20800);
      final b = SeededRandom(1519261199);
      expect(
        [for (var i = 0; i < 8; i++) a.nextInt(1000)],
        [for (var i = 0; i < 8; i++) b.nextInt(1000)],
      );
    });

    test('two players on the same day get the same sequence', () {
      List<int> run() {
        final r = dailyRandom(gameKey: 'g', epochDay: 7, salt: 2);
        return [for (var i = 0; i < 20; i++) r.nextInt(100)];
      }

      expect(run(), run());
    });

    test('another day gives another sequence', () {
      List<int> run(int day) {
        final r = dailyRandom(gameKey: 'g', epochDay: day);
        return [for (var i = 0; i < 20; i++) r.nextInt(100)];
      }

      expect(run(7), isNot(run(8)));
    });

    test('blank key and negative salt are ArgumentErrors', () {
      expect(() => dailyRandom(gameKey: '', epochDay: 1), throwsArgumentError);
      expect(
        () => dailyRandom(gameKey: 'k', epochDay: 1, salt: -2),
        throwsArgumentError,
      );
    });
  });

  group('epochDayUtc', () {
    test('known dates (independent Python values)', () {
      expect(epochDayUtc(DateTime.utc(1970)), 0);
      expect(epochDayUtc(DateTime.utc(2026, 12, 14, 23, 59, 59)), 20801);
      expect(epochDayUtc(DateTime.utc(2026, 12, 15)), 20802);
      expect(epochDayUtc(DateTime.utc(2024, 2, 29, 12)), 19782);
      expect(epochDayUtc(DateTime.utc(2024, 3, 1)), 19783);
    });

    test('rounds down around midnight UTC', () {
      final midnight = DateTime.utc(2026, 12, 15);
      expect(
        epochDayUtc(midnight.subtract(const Duration(milliseconds: 1))),
        20801,
      );
      expect(epochDayUtc(midnight), 20802);
      expect(epochDayUtc(midnight.add(const Duration(milliseconds: 1))), 20802);
    });

    test('before 1970 it is negative and still rounds down', () {
      expect(epochDayUtc(DateTime.utc(1969, 12, 31, 23, 59, 59)), -1);
      expect(epochDayUtc(DateTime.utc(1969, 12, 31)), -1);
      expect(epochDayUtc(DateTime.utc(1900)), -25567);
    });

    test('a local DateTime is converted to UTC first', () {
      final instant = DateTime.utc(2026, 12, 14, 20, 30);
      expect(epochDayUtc(instant.toLocal()), epochDayUtc(instant));
    });

    test('consecutive days are consecutive numbers', () {
      var prev = epochDayUtc(DateTime.utc(2020));
      for (var i = 1; i < 2000; i++) {
        final d = epochDayUtc(DateTime.utc(2020).add(Duration(days: i)));
        expect(d, prev + 1);
        prev = d;
      }
    });

    test('feeds dailySeed end to end', () {
      final day = epochDayUtc(DateTime.utc(2026, 12, 14, 12));
      expect(day, 20801);
      expect(dailySeed(gameKey: 'puzzle', epochDay: day), 1676474528);
    });
  });
}
