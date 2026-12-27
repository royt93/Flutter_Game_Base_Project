import 'dart:async';

import 'package:flutter/services.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _channel = MethodChannel('roy_casual_kit_example/exit_info');
const _seenKey = 'exit_info_seen_v1';

/// Android's `ApplicationExitInfo.REASON_MEMORY_LIMITER` (Android 37.2+).
const int reasonMemoryLimiter = 17;

/// Android's `ApplicationExitInfo.REASON_OTHER`.
const int reasonOther = 13;

/// One entry of Android's process-exit history (`ApplicationExitInfo`).
class ExitRecord {
  const ExitRecord({
    required this.reason,
    required this.description,
    required this.importance,
    required this.rssKb,
    required this.timestamp,
  });

  /// Reads one map sent by the native side; wrong types fall back to `0`/`''`.
  factory ExitRecord.fromMap(Map<Object?, Object?> map) => ExitRecord(
    reason: asIntOr(map['reason'], 0),
    description: asStringOr(map['description'], ''),
    importance: asIntOr(map['importance'], 0),
    rssKb: asIntOr(map['rssKb'], 0),
    timestamp: asIntOr(map['timestamp'], 0),
  );

  final int reason;
  final String description;
  final int importance;
  final int rssKb;
  final int timestamp;

  /// Android 37.0/37.1 report `REASON_OTHER` with `MemoryLimiter` in the
  /// description; 37.2+ report `REASON_MEMORY_LIMITER`.
  bool get isMemoryLimiter =>
      reason == reasonMemoryLimiter ||
      (reason == reasonOther && description.contains('MemoryLimiter'));

  /// Resident memory in MB, as sent to analytics next to [importance].
  int get rssMb => rssKb ~/ 1024;
}

/// Asks the Android side for recent exits. Never throws: no channel (tests,
/// iOS) or a failing platform call gives an empty list.
Future<List<ExitRecord>> readRecentExits() async {
  try {
    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'recent',
    );
    return [
      for (final m in raw ?? const <Map<Object?, Object?>>[])
        ExitRecord.fromMap(m),
    ];
  } on PlatformException {
    return const [];
  } on MissingPluginException {
    return const [];
  }
}

/// Keeps only exits newer than the last one already reported, oldest first.
List<ExitRecord> unseenExits(List<ExitRecord> all, int lastSeenTimestamp) {
  final fresh = all.where((e) => e.timestamp > lastSeenTimestamp).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  return fresh;
}

/// Reports process exits since the last launch once each, remembering the
/// newest timestamp in storage so a restart does not count them again.
///
/// Memory-limiter kills go to [CrashReporter] when one is registered; every
/// exit is also logged with `dlog` (debug only). Never throws.
Future<List<ExitRecord>> reportRecentExits() async {
  try {
    final store = VersionedJsonStore<int>(
      storage: StorageService.to,
      key: _seenKey,
      schemaVersion: 1,
      toJson: (v) => {'t': v},
      fromJson: (json) => asIntOr(json['t'], 0),
      migrate: (_, json) => json,
    );
    final lastSeen = store.load() ?? 0;
    final fresh = unseenExits(await readRecentExits(), lastSeen);
    for (final e in fresh) {
      dlog(
        'exit: reason=${e.reason} importance=${e.importance} '
        'rss=${e.rssMb}MB memoryLimiter=${e.isMemoryLimiter}',
      );
      if (e.isMemoryLimiter) {
        CrashReporter.maybe?.recordError(
          StateError('process ended by the memory limiter'),
          StackTrace.current,
          reason: 'importance=${e.importance} rssMb=${e.rssMb}',
        );
      }
    }
    if (fresh.isNotEmpty) {
      unawaited(store.save(fresh.last.timestamp).catchError((Object _) {}));
    }
    return fresh;
  } catch (e) {
    dlog('exit info report failed: $e');
    return const [];
  }
}
