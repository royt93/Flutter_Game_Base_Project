import 'package:flutter/material.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/app_translations.dart';
import 'package:roy_casual_kit/core/utils/format.dart';
import 'package:roy_casual_kit/core/utils/time_ago.dart';

void _useLocale(String code) {
  Get.clearTranslations();
  Get.addTranslations(AppTranslations().keys);
  final previous = Get.locale;
  Get.updateLocale(Locale(code));
  addTearDown(() => Get.updateLocale(previous ?? const Locale('en')));
}

void main() {
  tearDown(Get.clearTranslations);

  group('English cutovers', () {
    setUp(() => _useLocale('en'));

    test('under a minute', () {
      expect(TimeAgo.format(Duration.zero), 'just now');
      expect(TimeAgo.format(const Duration(seconds: 1)), 'just now');
      expect(TimeAgo.format(const Duration(seconds: 59)), 'just now');
    });

    test('minutes at exact boundaries; fractional remainder is dropped', () {
      expect(TimeAgo.format(const Duration(seconds: 60)), '1 min ago');
      expect(TimeAgo.format(const Duration(seconds: 119)), '1 min ago');
      expect(TimeAgo.format(const Duration(seconds: 120)), '2 min ago');
      expect(
        TimeAgo.format(const Duration(minutes: 59, seconds: 59)),
        '59 min ago',
      );
    });

    test('hours at exact boundaries', () {
      expect(TimeAgo.format(const Duration(minutes: 60)), '1 h ago');
      expect(
        TimeAgo.format(const Duration(hours: 23, minutes: 59)),
        '23 h ago',
      );
    });

    test('days at exact boundaries', () {
      expect(
        TimeAgo.format(
          const Duration(days: 1) - const Duration(milliseconds: 1),
        ),
        '23 h ago',
      );
      expect(TimeAgo.format(const Duration(days: 1)), '1 day ago');
      expect(TimeAgo.format(const Duration(days: 6, hours: 23)), '6 days ago');
    });

    test('weeks at exact boundaries', () {
      expect(TimeAgo.format(const Duration(days: 7)), '1 week ago');
      expect(TimeAgo.format(const Duration(days: 13, hours: 23)), '1 week ago');
      expect(TimeAgo.format(const Duration(days: 14)), '2 weeks ago');
      expect(
        TimeAgo.format(const Duration(days: 29, hours: 23)),
        '4 weeks ago',
      );
    });

    test('30-day months and 365-day years', () {
      expect(TimeAgo.format(const Duration(days: 30)), '1 month ago');
      expect(TimeAgo.format(const Duration(days: 59)), '1 month ago');
      expect(TimeAgo.format(const Duration(days: 60)), '2 months ago');
      expect(TimeAgo.format(const Duration(days: 364)), '12 months ago');
      expect(TimeAgo.format(const Duration(days: 365)), '1 year ago');
      expect(TimeAgo.format(const Duration(days: 730)), '2 years ago');
    });

    test('big numbers use fmtNum', () {
      expect(TimeAgo.format(const Duration(days: 4000)), '10 years ago');
    });

    test('large counts use the current locale number format', () {
      expect(
        TimeAgo.format(const Duration(days: 365000)),
        '${fmtNum(1000)} years ago',
      );
    });

    test('negative duration is an ArgumentError', () {
      expect(
        () => TimeAgo.format(const Duration(microseconds: -1)),
        throwsArgumentError,
      );
    });

    test('fromDateTime formats a past event', () {
      final now = DateTime.utc(2026, 12, 14, 12);
      expect(
        TimeAgo.fromDateTime(now.subtract(const Duration(hours: 2)), now),
        '2 h ago',
      );
    });

    test('a future date caused by clock skew reads just now', () {
      final now = DateTime.utc(2026, 12, 14);
      expect(
        TimeAgo.fromDateTime(now.add(const Duration(days: 10)), now),
        'just now',
      );
    });
  });

  group('all locales', () {
    const keys = AppTranslations.supported;

    test('every locale has all seven keys and substitutes @n', () {
      final translations = AppTranslations().keys;
      for (final locale in keys) {
        final code = AppTranslations.codeOf(locale);
        _useLocale(code);
        final map = translations[code]!;
        for (final key in [
          'time_ago_now',
          'time_ago_minutes',
          'time_ago_hours',
          'time_ago_days',
          'time_ago_weeks',
          'time_ago_months',
          'time_ago_years',
        ]) {
          expect(map[key], isNotNull, reason: '$code / $key');
        }
        expect(TimeAgo.format(Duration.zero), map['time_ago_now']);
        expect(
          TimeAgo.format(const Duration(minutes: 7)),
          isNot(contains('@n')),
          reason: code,
        );
        expect(
          TimeAgo.format(const Duration(days: 10)),
          isNot(contains('@n')),
          reason: code,
        );
      }
    });

    test('today has a translation in all locales', () {
      final translations = AppTranslations().keys;
      for (final locale in keys) {
        final code = AppTranslations.codeOf(locale);
        _useLocale(code);
        expect(
          TimeAgo.fromDateTime(DateTime.utc(2026), DateTime.utc(2026)),
          translations[code]!['time_ago_now'],
          reason: code,
        );
      }
    });
  });
}
