import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/utils/plural_translation.dart';

void main() {
  setUp(() {
    Get.clearTranslations();
    Get.fallbackLocale = const Locale('en');
    Get.addTranslations({
      for (final code in ['en', 'es', 'pt', 'vi', 'ja', 'th', 'id'])
        code: {
          'items': '$code other @count',
          'items_one': '$code one @count',
          'plain': '$code @count',
          'message': '@count / @countMax / @name / @missing',
        },
    });
  });

  tearDown(() {
    Get.clearTranslations();
    Get.locale = null;
    Get.fallbackLocale = null;
  });

  test('only exactly one selects the singular in en, es and pt', () {
    for (final code in ['en', 'es', 'pt']) {
      Get.locale = Locale(code);
      expect(trPlural('items', 1), '$code one 1');
      expect(trPlural('items', 1.0), '$code one 1');
      for (final n in [0, 2, -1, 1.5, 1.0001]) {
        expect(trPlural('items', n), startsWith('$code other '));
      }
    }
  });

  test('vi, ja, th and id always select the base key', () {
    for (final code in ['vi', 'ja', 'th', 'id']) {
      Get.locale = Locale(code);
      for (final n in [0, 1, 1.0, 2, -1, 1.5]) {
        expect(trPlural('items', n), startsWith('$code other '));
      }
    }
  });

  test(
    'regional locales resolve exact translations before the language map',
    () {
      Get.locale = const Locale('en', 'GB');
      expect(trPlural('items', 1), 'en one 1');
      Get.appendTranslations({
        'en_GB': {'items_one': 'GB one @count', 'items': 'GB other @count'},
      });
      expect(trPlural('items', 1), 'GB one 1');
      expect(trPlural('items', 2), 'GB other 2');
      Get.translations['en']!.remove('items_one');
      expect(trPlural('items', 1), 'GB one 1');
    },
  );

  test('missing singular falls back to the base, not an English singular', () {
    Get.locale = const Locale('es');
    Get.translations['es']!.remove('items_one');
    expect(trPlural('items', 1), 'es other 1');
    expect(trPlural('plain', 1), 'es 1');
    expect(trPlural('missing', 1), 'missing');
  });

  test('unsupported locale uses base key and GetX fallback', () {
    Get.locale = const Locale('ru');
    expect(trPlural('items', 1), 'en other 1');
    Get.locale = null;
    expect(trPlural('items', 1), 'items');
  });

  test('count is localized and extra params neither overlap nor recurse', () {
    Get.locale = const Locale('vi');
    expect(trPlural('items', 12345), 'vi other 12.345');
    expect(trPlural('items', 1.5), 'vi other 1,5');
    Get.locale = const Locale('en');
    final params = {'count': 'wrong', 'countMax': '20', 'name': '@count'};
    expect(
      trPlural('message', 12345, params: params),
      '12,345 / 20 / @count / @missing',
    );
    expect(params['count'], 'wrong');
    expect(trPlural('items', -2), 'en other -2');
    // An unknown locale falls back to the English text and formats integers and
    // fractions the same, English, way.
    Get.locale = const Locale('xx');
    expect(trPlural('items', 1234), 'en other 1,234');
    expect(trPlural('items', 1234.5), 'en other 1,234.5');
  });

  test('nonfinite and unsupported large doubles throw', () {
    Get.locale = const Locale('en');
    for (final bad in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
      1e100,
      9223372036854775808.0,
      -9223372036854775808.0,
    ]) {
      expect(() => trPlural('items', bad), throwsArgumentError);
    }
    expect(trPlural('items', 9223372036854775807), startsWith('en other '));
  });
}
