import 'fnv1a.dart';
import 'seeded_random.dart';

/// A seed for "today's puzzle" that is the same on every device, every
/// platform and every app version: it depends only on [gameKey], the
/// [epochDay] and an optional [salt].
///
/// [epochDay] is the number of whole days since 1970-01-01 UTC. Use
/// [epochDayUtc] to get it from a `DateTime`, or `todayEpochDayClamped()` (the
/// day counter the daily-login and daily-quest systems use, which also ignores
/// a rewound device clock). It is a UTC day on purpose: everyone gets the same
/// puzzle at the same moment, and the puzzle changes at 07:00 in Vietnam and
/// at 16:00 on the US West Coast. To follow the player's local midnight
/// instead, pass the local calendar day number yourself, knowing that two
/// players in different time zones then see different puzzles.
///
/// Changing [salt] gives a different, equally reproducible seed for the same
/// day (for example one per difficulty). Two different days can in theory give
/// the same 32-bit seed; with 10 years of days that has not happened for the
/// keys checked in this package's tests.
///
/// The value is part of your game's behaviour: players compare scores on
/// "today's puzzle". The algorithm (FNV-1a over `'$gameKey:$epochDay:$salt'`)
/// is therefore frozen and tested against fixed values; do not change it.
///
/// Related: `SeededChallengeService` derives a seed from the clock and also
/// wires a scoreboard and replays. This is only the pure function.
///
/// Throws [ArgumentError] for a blank [gameKey] or a negative [salt].
int dailySeed({required String gameKey, required int epochDay, int salt = 0}) {
  if (gameKey.trim().isEmpty) {
    throw ArgumentError.value(gameKey, 'gameKey', 'must not be blank');
  }
  if (salt < 0) {
    throw ArgumentError.value(salt, 'salt', 'must not be negative');
  }
  return fnv1aHash('$gameKey:$epochDay:$salt');
}

/// A [SeededRandom] started from [dailySeed]: everyone who asks for the same
/// [gameKey], [epochDay] and [salt] gets the same sequence of numbers.
SeededRandom dailyRandom({
  required String gameKey,
  required int epochDay,
  int salt = 0,
}) => SeededRandom(dailySeed(gameKey: gameKey, epochDay: epochDay, salt: salt));

/// Whole days since 1970-01-01 UTC for [moment], rounding down: the last
/// second of a UTC day is still that day, and instants before 1970 give
/// negative numbers. A local and a UTC `DateTime` for the same instant give
/// the same day.
int epochDayUtc(DateTime moment) {
  const msPerDay = Duration.millisecondsPerDay;
  final ms = moment.millisecondsSinceEpoch;
  // Dart's % is never negative, so this is an exact floor division.
  return (ms - ms % msPerDay) ~/ msPerDay;
}
