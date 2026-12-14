import 'package:get/get.dart';

import '../app_translations.dart';
import 'format.dart';

/// A short, relative time for a message, score or friend request:
/// "just now", "5 min ago", "2h ago", "3 days ago". It uses the active
/// GetX locale and the shared [fmtNum] number format. Translation keys for all
/// seven supported locales live in [AppTranslations] (currently machine-written
/// for es/pt/id/th/ja; a native-speaker review is still recommended).
///
/// The exact cutovers are fixed: under 60 seconds, "just now"; then whole
/// minutes under an hour, whole hours under a day, days under a week, weeks
/// under 30 days, 30-day months under a year, then 365-day years. Future dates
/// (clock skew) are treated as "just now". Negative durations are a programming
/// error and throw [ArgumentError]. The threshold comparisons are strictly
/// less-than, so exactly 60 seconds says "1 min ago" and exactly 60 seconds
/// later says "2 min ago".
abstract final class TimeAgo {
  /// Formats [elapsed], the amount of time since the event.
  ///
  /// An elapsed duration below zero throws [ArgumentError]; this includes a
  /// future event and indicates that the caller should clamp clock skew first.
  static String format(Duration elapsed) {
    if (elapsed.isNegative) {
      throw ArgumentError.value(elapsed, 'elapsed', 'must not be negative');
    }
    if (elapsed < const Duration(minutes: 1)) return 'time_ago_now'.tr;
    if (elapsed < const Duration(hours: 1)) {
      return _n('time_ago_minutes', elapsed.inMinutes);
    }
    if (elapsed < const Duration(days: 1)) {
      return _n('time_ago_hours', elapsed.inHours);
    }
    if (elapsed < const Duration(days: 7)) {
      return _n(
        elapsed.inDays == 1 ? 'time_ago_day_one' : 'time_ago_days',
        elapsed.inDays,
      );
    }
    if (elapsed < const Duration(days: 30)) {
      final n = elapsed.inDays ~/ 7;
      return _n(n == 1 ? 'time_ago_week_one' : 'time_ago_weeks', n);
    }
    if (elapsed < const Duration(days: 365)) {
      final n = elapsed.inDays ~/ 30;
      return _n(n == 1 ? 'time_ago_month_one' : 'time_ago_months', n);
    }
    final n = elapsed.inDays ~/ 365;
    return _n(n == 1 ? 'time_ago_year_one' : 'time_ago_years', n);
  }

  /// Formats [then] relative to [now]. If [then] is in the future (the local
  /// clock went backwards, or the event timestamp is from a faster clock), it
  /// says "just now" rather than displaying a negative duration.
  static String fromDateTime(DateTime then, DateTime now) {
    final elapsed = now.difference(then);
    return format(elapsed.isNegative ? Duration.zero : elapsed);
  }

  static String _n(String key, int n) => key.trParams({'n': fmtNum(n)});
}
