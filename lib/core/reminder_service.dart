import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'debug_log.dart';
import 'storage_service.dart';

/// One local notification, scheduled a fixed delay out. Games that need
/// several reminder kinds/priorities should extend this, not add branches
/// here — keep the base's default path to exactly one notification.
class ReminderService extends GetxService {
  /// With [askPermissionOnce] true, the Android notification permission is
  /// requested only the first time this service starts (the answer is
  /// remembered in [StorageKeys.notificationPermissionAsked], whatever the
  /// player chose), so a player who said no is not asked again on every
  /// launch. It needs a registered [StorageService]; without one it asks every
  /// time, as when the flag is false (the default).
  ReminderService({this.askPermissionOnce = false});

  /// Whether to ask for the notification permission only once.
  final bool askPermissionOnce;

  static ReminderService? get maybe =>
      Get.isRegistered<ReminderService>() ? Get.find<ReminderService>() : null;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // ENH-36: memoizes the in-flight init Future so 2 concurrent callers (e.g.
  // scheduleNext() and cancel() both racing in before either has finished)
  // await the SAME init instead of each independently re-running
  // FlutterLocalNotificationsPlugin.initialize() — previously nothing
  // guarded against `_initialized` still being false for both callers.
  Future<void>? _initFuture;

  Future<void> _ensureInit() {
    if (_initialized) return Future.value();
    // Forgotten once it settles: a failure is retried by the next call instead
    // of re-awaiting the same error for the rest of the process, and a success
    // is remembered by _initialized.
    return _initFuture ??= _doInit().whenComplete(() => _initFuture = null);
  }

  Future<void> _doInit() async {
    tzdata.initializeTimeZones();
    // ENH-36: without this, `tz.local` (a `late` field the `timezone`
    // package never sets on its own) throws LateInitializationError on
    // every single scheduleNext()/cancel() call — silently swallowed by
    // their try/catch as a "failed" dlog, so reminders never actually
    // fired on a real device despite no test ever catching it. UTC (not
    // the device's real zone) is fine here: this service only ever
    // schedules a relative delay from "now", never an absolute local
    // wall-clock time, so the zone used for that arithmetic doesn't
    // change the resulting absolute moment.
    tz.setLocalLocation(tz.UTC);
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
    );
    // Android 13+ requires this granted at runtime or scheduling silently
    // never fires; iOS handles its own permission prompt via
    // DarwinInitializationSettings defaults.
    final storage = askPermissionOnce ? StorageService.maybe : null;
    if (storage == null ||
        !storage.getBool(StorageKeys.notificationPermissionAsked)) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await storage?.setBool(StorageKeys.notificationPermissionAsked, true);
    }
    _initialized = true;
  }

  /// [id] (IDEA-62) lets a caller manage more than one independent
  /// reminder slot — left at its default (`0`), this is the exact same
  /// single-reminder call every existing call site already makes. A
  /// second call with a DIFFERENT [id] schedules an entirely separate
  /// notification rather than replacing the first (the platform plugin
  /// keys purely on `id`); a second call with the SAME [id] replaces
  /// whatever that slot previously had scheduled, same as before this
  /// param existed. See `utils/smart_reminder_scheduling.dart` for a
  /// worked example (energy-full/streak-expiring reminders, each in
  /// their own slot).
  Future<void> scheduleNext({
    Duration delay = const Duration(hours: 24),
    String title = 'Roy Project Base Game',
    String body = 'Come back and play!',
    int id = 0,
  }) async {
    try {
      await _ensureInit();
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('reminders', 'Reminders'),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      dlog('ReminderService.scheduleNext failed: $e');
    }
  }

  /// [id] — see [scheduleNext]'s own doc for what it lets a caller do.
  Future<void> cancel({int id = 0}) async {
    try {
      await _ensureInit();
      await _plugin.cancel(id: id);
    } catch (e) {
      dlog('ReminderService.cancel failed: $e');
    }
  }
}
