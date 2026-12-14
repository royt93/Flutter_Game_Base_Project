// Shared formatting utilities.

import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// Formats a [Duration] as "mm:ss" (minutes:seconds, each part 2 digits).
/// Used for the reconnect countdown on Home / Level Select / World Map.
String fmtDur(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Time remaining until **DEVICE-LOCAL midnight** [daysLeft] days from today.
///
/// Used for the Season / weekly tournament end countdown. The end timestamp
/// is built from LOCAL DATE COMPONENTS (`DateTime(year, month, day +
/// daysLeft)`) — matching how `todayEpochDay` computes it (also by local
/// date). The end timestamp used to be reconstructed with UTC midnight
/// (`endDay * 86400000`) while epoch-day was local → off by exactly the
/// timezone offset (UTC+7 → the countdown jumps to 00:00:00 7 hours early).
/// Dart normalizes an overflowing `day` automatically (e.g. 35 → next month).
Duration durationToLocalMidnight(DateTime now, int daysLeft) {
  final end = DateTime(now.year, now.month, now.day + daysLeft);
  final ms = end.millisecondsSinceEpoch - now.millisecondsSinceEpoch;
  return ms <= 0 ? Duration.zero : Duration(milliseconds: ms);
}

/// Formats a large integer (coins, score, price, boss HP…) with a THOUSANDS
/// SEPARATOR matching the CURRENT LANGUAGE: vi → "10.000", en → "10,000",
/// de → "10.000"… Uses [NumberFormat] (intl) keyed on `Get.locale`; if the
/// locale is unknown/has no data, falls back to manual grouping with '.'
/// (Vietnamese-style) so it NEVER throws.
String fmtNum(int n) {
  try {
    return NumberFormat.decimalPattern(
      Get.locale?.languageCode ?? 'en',
    ).format(n);
  } catch (_) {
    final neg = n < 0;
    final digits = n.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
      buf.write(digits[i]);
    }
    return neg ? '-$buf' : buf.toString();
  }
}

/// Formats [Duration] as "mm:ss" when under an hour (same as [fmtDur]), or
/// "hh:mm:ss" once it reaches an hour — for longer timers (energy/lives
/// refill, boss events) where [fmtDur] would wrap and understate the time
/// left. [fmtDur] itself is untouched (kept for its existing short-timer
/// contract); use this one for anything that can run past 60 minutes.
String fmtDurLong(Duration d) {
  if (d.inHours <= 0) return fmtDur(d);
  final h = d.inHours.toString().padLeft(2, '0');
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Formats [Duration] as "Xd Yh" when 24 hours or longer (e.g. "3d 4h"),
/// or delegates to [fmtDurLong] when under 24 hours (FEAT-130).
String fmtDurDays(Duration d) {
  if (d.inDays > 0) {
    final days = d.inDays;
    final hours = d.inHours.remainder(24);
    return '${days}d ${hours}h';
  }
  return fmtDurLong(d);
}

/// Compact number for HUDs, using `intl`'s locale data: `1.5K` in en, `1,5 N`
/// in vi, `1万` for 10000 in ja. [locale] defaults to `Get.locale`, then `en`;
/// a locale `intl` has no data for falls back to the full en-style number
/// instead of inventing suffixes.
///
/// [precision] is the maximum number of decimals (0..2); no trailing zeros are
/// forced. `intl` picks the suffix and moves up a unit when rounding crosses a
/// threshold (999,950 becomes `1M`). Small numbers keep their decimals
/// (12.56 becomes `12.6`, not `13`).
///
/// Throws [ArgumentError] for NaN, for a double whose magnitude is 2^63 or more
/// (`intl` throws internally for infinity and huge values, and silently
/// returns a wrong number for `1e100`), and for a [precision] outside 0..2.
String fmtNumCompact(num n, {String? locale, int precision = 1}) {
  // An int always fits in 64 bits, so only a double needs the magnitude check
  // (comparing an int with a double would round the largest int up to 2^63).
  // Infinity fails the magnitude comparison too; NaN does not, so it is
  // checked on its own.
  if (n.isNaN || (n is double && n.abs() >= 9223372036854775808.0)) {
    throw ArgumentError.value(
      n,
      'n',
      'must not be NaN and must be below 2^63 in magnitude',
    );
  }
  if (precision < 0 || precision > 2) {
    throw ArgumentError.value(precision, 'precision', 'must be 0..2');
  }
  final resolved = Intl.verifiedLocale(
    locale ?? Get.locale?.toString() ?? 'en',
    NumberFormat.localeExists,
    onFailure: (_) => null,
  );
  final formatter = resolved == null
      ? NumberFormat.decimalPattern('en')
      : NumberFormat.compact(locale: resolved);
  formatter
    ..significantDigits = null
    ..minimumFractionDigits = 0
    ..maximumFractionDigits = precision;
  return formatter.format(n);
}

/// Relative time for inboxes, friend lists and logs: "Just now", "5 minutes
/// ago", "Yesterday", "3 days ago", in the current language (`rel_*` keys in
/// `AppTranslations`, `en`/`vi`).
///
/// Buckets follow ELAPSED time between [then] and [now] (default
/// `DateTime.now()`), never calendar days or the device time zone, so DST and
/// the UTC/local day question (ENH-114) cannot move a boundary: under 1 minute
/// is "just now", under 1 hour counts minutes, under 24 hours counts hours,
/// 24 to under 48 hours is "yesterday", then whole days. A [then] in the
/// FUTURE (clock skew) reads as "just now". Never throws.
String fmtRelative(DateTime then, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(then);
  if (d.inMinutes < 1) return 'rel_just_now'.tr;
  if (d.inHours < 1) {
    final m = d.inMinutes;
    return m == 1 ? 'rel_minute'.tr : 'rel_minutes'.trParams({'n': '$m'});
  }
  if (d.inDays < 1) {
    final h = d.inHours;
    return h == 1 ? 'rel_hour'.tr : 'rel_hours'.trParams({'n': '$h'});
  }
  if (d.inDays < 2) return 'rel_yesterday'.tr;
  return 'rel_days'.trParams({'n': '${d.inDays}'});
}
