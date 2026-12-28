import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';
import 'package:roy_casual_kit_example/core/exit_info.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/leak_tracking.dart';

const _channel = MethodChannel('roy_casual_kit_example/exit_info');

class _Reporter extends CrashReporter {
  final reports = <String>[];
  @override
  void recordError(Object error, StackTrace stack, {String? reason}) =>
      reports.add(reason ?? '');
}

void _answer(Object? Function(MethodCall) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (c) async => handler(c));
}

Map<String, Object?> _exit(
  int reason,
  int ts, {
  String desc = '',
  int rss = 0,
}) => {
  'reason': reason,
  'description': desc,
  'importance': 400,
  'rssKb': rss,
  'timestamp': ts,
};

void main() {
  enableLeakTracking();
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Get.put(
      StorageService(await SharedPreferences.getInstance()),
      permanent: true,
    );
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
    await resetGet();
  });

  group('ExitRecord', () {
    test('recognises the memory limiter on 37.2+ and on 37.0/37.1', () {
      expect(ExitRecord.fromMap(_exit(17, 1)).isMemoryLimiter, isTrue);
      expect(
        ExitRecord.fromMap(
          _exit(13, 1, desc: 'killed by MemoryLimiter policy'),
        ).isMemoryLimiter,
        isTrue,
      );
    });

    test('does not flag other reasons', () {
      expect(
        ExitRecord.fromMap(_exit(13, 1, desc: 'other')).isMemoryLimiter,
        isFalse,
      );
      expect(
        ExitRecord.fromMap(_exit(10, 1, desc: 'MemoryLimiter')).isMemoryLimiter,
        isFalse,
        reason: 'the text only counts together with REASON_OTHER',
      );
      expect(ExitRecord.fromMap(_exit(3, 1)).isMemoryLimiter, isFalse);
    });

    test('tolerates missing and wrongly typed fields', () {
      final r = ExitRecord.fromMap({'reason': 'x', 'rssKb': null});
      expect((r.reason, r.description, r.rssKb, r.timestamp), (0, '', 0, 0));
    });

    test('converts resident memory to MB', () {
      expect(ExitRecord.fromMap(_exit(17, 1, rss: 2048)).rssMb, 2);
      expect(ExitRecord.fromMap(_exit(17, 1, rss: 1023)).rssMb, 0);
    });
  });

  group('unseenExits', () {
    test('keeps only newer exits, oldest first', () {
      final all = [
        for (final t in [30, 10, 20]) ExitRecord.fromMap(_exit(17, t)),
      ];
      expect(unseenExits(all, 10).map((e) => e.timestamp), [20, 30]);
      expect(unseenExits(all, 30), isEmpty);
      expect(unseenExits(const [], 0), isEmpty);
    });
  });

  group('readRecentExits', () {
    test('reads the native list', () async {
      _answer((_) => [_exit(17, 5, rss: 4096)]);
      final r = await readRecentExits();
      expect(r.single.rssMb, 4);
    });

    test(
      'gives an empty list without a channel or on a platform error',
      () async {
        expect(await readRecentExits(), isEmpty);
        _answer((_) => throw PlatformException(code: 'boom'));
        expect(await readRecentExits(), isEmpty);
        _answer((_) => null);
        expect(await readRecentExits(), isEmpty);
      },
    );
  });

  group('reportRecentExits', () {
    test('reports each exit once and remembers the newest', () async {
      final reporter = _Reporter();
      Get.put<CrashReporter>(reporter);
      _answer((_) => [_exit(17, 100, rss: 3072), _exit(10, 50)]);
      final first = await reportRecentExits();
      expect(first.map((e) => e.timestamp), [50, 100]);
      expect(reporter.reports, ['importance=400 rssMb=3']);
      await Future<void>.delayed(Duration.zero);

      final again = await reportRecentExits();
      expect(again, isEmpty, reason: 'same exits are not counted twice');
      expect(reporter.reports.length, 1);

      _answer((_) => [_exit(17, 200), _exit(17, 100)]);
      final next = await reportRecentExits();
      expect(next.map((e) => e.timestamp), [200]);
      expect(reporter.reports.length, 2);
    });

    test('works without a registered reporter', () async {
      _answer((_) => [_exit(17, 7)]);
      expect((await reportRecentExits()).length, 1);
    });

    test('never throws on a corrupt remembered value', () async {
      await StorageService.to.setString('exit_info_seen_v1', 'not json');
      _answer((_) => [_exit(17, 7)]);
      await expectLater(reportRecentExits(), completes);
    });
  });
}
