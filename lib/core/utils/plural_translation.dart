import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'format.dart';

/// Translates [key], selecting `key_one` only for exactly 1 in en/es/pt when
/// that key exists in the active locale or its language map. All other counts
/// and languages use [key], with GetX's normal translation fallback.
/// This is a two-form kit convention, not full CLDR plural selection.
///
/// Replaces ASCII word placeholders such as `@name` from [params] in one pass,
/// without recursively expanding values. `@count` is reserved and formatted
/// for `Get.locale` (integer formatting uses [fmtNum]; fractions use intl's
/// default decimal precision). Missing placeholders remain unchanged.
/// Throws [ArgumentError] for NaN, infinity and doubles of magnitude 2^63 or
/// greater, which intl cannot reliably format. Does not mutate [params].
String trPlural(
  String key,
  num count, {
  Map<String, String> params = const {},
}) {
  if (!count.isFinite ||
      (count is double && count.abs() >= 9223372036854775808.0)) {
    throw ArgumentError.value(
      count,
      'count',
      'must be finite and below 2^63 in magnitude',
    );
  }
  final locale = Get.locale;
  final language = locale?.languageCode;
  final one = '${key}_one';
  final hasOne =
      Get.translations[locale?.toString()]?.containsKey(one) == true ||
      Get.translations[language]?.containsKey(one) == true;
  final selected =
      count == 1 && const {'en', 'es', 'pt'}.contains(language) && hasOne
      ? one
      : key;
  final resolved = Intl.verifiedLocale(
    language ?? 'en',
    NumberFormat.localeExists,
    onFailure: (_) => 'en',
  );
  final values = {
    ...params,
    'count': count is int
        ? fmtNum(count)
        : NumberFormat.decimalPattern(resolved).format(count),
  };
  return selected.tr.replaceAllMapped(
    RegExp(r'@(\w+)'),
    (match) => values[match[1]] ?? match[0]!,
  );
}
