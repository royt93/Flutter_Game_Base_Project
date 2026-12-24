import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/performance_budget.dart';

import '../../tool/performance_budget_check.dart'
    show deviceChangeWarnings, expiryWarnings;

Future<ProcessResult> _run(List<String> args) =>
    Process.run('dart', ['run', 'tool/performance_budget_check.dart', ...args]);

const _day = 24 * 60 * 60 * 1000;

/// A clock one day after the committed device measurement, so tests on the
/// real policy/baseline never depend on today's date (the 30-day `maxAgeMs`
/// gate would otherwise turn them red without any code change).
int _fixedNowMs() {
  final raw =
      jsonDecode(
            File('tool/performance_budget_baseline.json').readAsStringSync(),
          )
          as List<Object?>;
  final device = raw.whereType<Map>().firstWhere(
    (m) => m['name'] == 'example_app_boot_wall_ms',
  );
  return (device['recordedAtMs'] as int) + _day;
}

void main() {
  group('CLI: --deviceSource', () {
    test(
      'invalid or non-device source is rejected with usage exit code',
      () async {
        for (final source in ['hostHeadless', 'unknown']) {
          final result = await _run(['check', '--deviceSource=$source']);
          expect(result.exitCode, 64, reason: '$source: ${result.stderr}');
          expect(
            result.stderr as String,
            contains('--deviceSource must be realDevice or emulator'),
          );
        }
      },
    );

    test(
      'valid sources without a device keep check behaviour unchanged',
      () async {
        for (final source in ['realDevice', 'emulator']) {
          final result = await _run([
            'check',
            '--deviceSource=$source',
            '--nowMs=${_fixedNowMs()}',
          ]);
          expect(
            result.exitCode,
            0,
            reason: '$source: ${result.stdout}\n${result.stderr}',
          );
        }
      },
    );
  });

  group('CLI: check trên chính policy/baseline thật của repo', () {
    test(
      'check (không --device) pass nhờ baseline realDevice đã commit sẵn',
      () async {
        final result = await _run(['check', '--nowMs=${_fixedNowMs()}']);

        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        final output = result.stdout as String;
        expect(output, contains('object_pool_allocation_reduction_percent'));
        expect(output, contains('example_app_boot_wall_ms'));
        expect(output, contains('Performance budget: PASS'));
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });

  group('CLI: hạn tuổi của số đo máy thật (đồng hồ giả)', () {
    test('quá 30 ngày -> staleMeasurement, exit 1', () async {
      final result = await _run([
        'check',
        '--nowMs=${_fixedNowMs() + 60 * _day}',
      ]);
      expect(result.exitCode, 1);
      expect(result.stderr, contains('staleMeasurement'));
    });

    test('còn dưới 7 ngày -> vẫn pass nhưng in cảnh báo sớm', () async {
      final result = await _run([
        'check',
        '--nowMs=${_fixedNowMs() + 25 * _day}',
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, contains('warning: example_app_boot_wall_ms'));
      expect(result.stdout, contains('expires in'));
    });

    test('còn nhiều hơn 7 ngày -> không cảnh báo', () async {
      final result = await _run(['check', '--nowMs=${_fixedNowMs()}']);
      expect(result.stdout, isNot(contains('warning:')));
    });

    test('--nowMs không phải số -> exit 64', () async {
      final result = await _run(['check', '--nowMs=abc']);
      expect(result.exitCode, 64);
    });
  });

  group('expiryWarnings / deviceChangeWarnings', () {
    const policy = BudgetPolicy(
      metricName: 'm',
      requiredSource: MeasurementSource.realDevice,
      direction: BudgetDirection.atMost,
      limit: 10,
      maxAgeMs: 30 * _day,
    );
    PerformanceBudgetMetric metric({int? at, String? device}) =>
        PerformanceBudgetMetric(
          name: 'm',
          source: MeasurementSource.realDevice,
          value: 1,
          unit: 'ms',
          recordedAtMs: at,
          deviceLabel: device,
        );

    test('cảnh báo đúng ranh giới 7 ngày, không cảnh báo khi đã quá hạn', () {
      expect(
        expiryWarnings([metric(at: 0)], [policy], nowMs: 23 * _day),
        isEmpty,
      );
      expect(
        expiryWarnings([metric(at: 0)], [policy], nowMs: 23 * _day + 1),
        hasLength(1),
      );
      expect(
        expiryWarnings([metric(at: 0)], [policy], nowMs: 30 * _day),
        hasLength(1),
      );
      expect(
        expiryWarnings([metric(at: 0)], [policy], nowMs: 30 * _day + 1),
        isEmpty,
        reason: 'already stale: the gate fails, no extra warning',
      );
    });

    test('chỉ cảnh báo metric trùng tên với policy', () {
      const other = PerformanceBudgetMetric(
        name: 'other',
        source: MeasurementSource.realDevice,
        value: 1,
        unit: 'ms',
        recordedAtMs: 0,
      );
      expect(expiryWarnings([other], [policy], nowMs: 29 * _day), isEmpty);
      expect(
        deviceChangeWarnings(
          baseline: [metric(device: 'A')],
          fresh: [
            const PerformanceBudgetMetric(
              name: 'other',
              source: MeasurementSource.realDevice,
              value: 1,
              unit: 'ms',
              deviceLabel: 'B',
            ),
          ],
        ),
        isEmpty,
      );
    });

    test('bỏ qua metric thiếu recordedAtMs hoặc policy thiếu maxAgeMs', () {
      expect(expiryWarnings([metric()], [policy], nowMs: 29 * _day), isEmpty);
      final noAge = BudgetPolicy(
        metricName: 'm',
        requiredSource: MeasurementSource.realDevice,
        direction: BudgetDirection.atMost,
        limit: 10,
      );
      expect(
        expiryWarnings([metric(at: 0)], [noAge], nowMs: 29 * _day),
        isEmpty,
      );
    });

    test('cảnh báo khi máy đo mới khác máy trong baseline', () {
      expect(
        deviceChangeWarnings(
          baseline: [metric(device: 'TECNO KJ7')],
          fresh: [metric(device: 'SM-S928B')],
        ),
        hasLength(1),
      );
      expect(
        deviceChangeWarnings(
          baseline: [metric(device: 'TECNO KJ7')],
          fresh: [metric(device: 'TECNO KJ7')],
        ),
        isEmpty,
      );
      expect(
        deviceChangeWarnings(
          baseline: [metric()],
          fresh: [metric(device: 'SM-S928B')],
        ),
        isEmpty,
        reason: 'old baseline without a label: nothing to compare',
      );
    });

    test('deviceLabel đi qua toJson/fromJson, vắng thì là null', () {
      final round = PerformanceBudgetMetric.fromJson(
        metric(at: 5, device: 'TECNO KJ7').toJson(),
      );
      expect(round.deviceLabel, 'TECNO KJ7');
      expect(metric(at: 5).toJson().containsKey('deviceLabel'), isFalse);
      expect(
        PerformanceBudgetMetric.fromJson(metric().toJson()).deviceLabel,
        isNull,
      );
    });
  });

  group('CLI: policy/baseline tuỳ chỉnh qua temp file', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('perf_budget_test_');
    });

    tearDown(() {
      tempDir.deleteSync(recursive: true);
    });

    test(
      'thiếu baseline realDevice -> missingMeasurement, exit 1',
      () async {
        final policyPath = '${tempDir.path}/policy.json';
        File(policyPath).writeAsStringSync(
          jsonEncode([
            {
              'metricName': 'example_app_boot_wall_ms',
              'requiredSource': 'realDevice',
              'direction': 'atMost',
              'limit': 60000.0,
            },
          ]),
        );

        final result = await _run([
          'check',
          '--policies=$policyPath',
          '--baseline=${tempDir.path}/no_such_baseline.json',
        ]);

        expect(result.exitCode, 1);
        expect(result.stderr, contains('missingMeasurement'));
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test(
      'budget host quá chặt so với thực đo -> budgetExceeded, exit 1',
      () async {
        final policyPath = '${tempDir.path}/policy.json';
        File(policyPath).writeAsStringSync(
          jsonEncode([
            {
              'metricName': 'object_pool_allocation_reduction_percent',
              'requiredSource': 'hostHeadless',
              'direction': 'atLeast',
              'limit': 99.99,
            },
          ]),
        );

        final result = await _run([
          'check',
          '--policies=$policyPath',
          '--baseline=${tempDir.path}/no_such_baseline.json',
        ]);

        expect(result.exitCode, 1);
        expect(result.stderr, contains('budgetExceeded'));
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test(
      'policy JSON có entry hỏng -> bỏ qua entry đó, không crash',
      () async {
        final policyPath = '${tempDir.path}/policy.json';
        File(policyPath).writeAsStringSync(
          jsonEncode([
            'not a map',
            {
              'metricName': 'object_pool_allocation_reduction_percent',
              'requiredSource': 'hostHeadless',
              'direction': 'atLeast',
              'limit': 0.0,
            },
          ]),
        );

        final result = await _run([
          'check',
          '--policies=$policyPath',
          '--baseline=${tempDir.path}/no_such_baseline.json',
        ]);

        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test('snapshot (không --device) ghi đúng 2 metric hostHeadless, giữ '
        'nguyên metric realDevice cũ đã có trong baseline', () async {
      final baselinePath = '${tempDir.path}/baseline.json';
      File(baselinePath).writeAsStringSync(
        jsonEncode([
          {
            'name': 'example_app_boot_wall_ms',
            'source': 'realDevice',
            'value': 12345.0,
            'unit': 'ms',
            'recordedAtMs': 1000,
          },
        ]),
      );

      final result = await _run(['snapshot', '--baseline=$baselinePath']);

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final written =
          jsonDecode(File(baselinePath).readAsStringSync()) as List<Object?>;
      expect(written, hasLength(3));
      final byName = {
        for (final entry in written.cast<Map<String, Object?>>())
          entry['name'] as String: entry,
      };
      expect(
        byName['object_pool_allocation_reduction_percent']!['value'],
        97.5,
      );
      expect(byName['object_pool_pooled_elapsed_us'], isNotNull);
      // realDevice metric không được đo lại (không --device) -> giữ nguyên
      // giá trị cũ, không bị ghi đè thành 0/null.
      expect(byName['example_app_boot_wall_ms']!['value'], 12345.0);
      expect(byName['example_app_boot_wall_ms']!['recordedAtMs'], 1000);
    }, timeout: const Timeout(Duration(seconds: 30)));

    test(
      'snapshot không đo lại thì giữ nguyên source emulator đã ghi',
      () async {
        final baselinePath = '${tempDir.path}/baseline.json';
        File(baselinePath).writeAsStringSync(
          jsonEncode([
            {
              'name': 'example_app_boot_wall_ms_emulator',
              'source': 'emulator',
              'value': 406428.0,
              'unit': 'ms',
              'recordedAtMs': 2000,
            },
          ]),
        );

        final result = await _run([
          'snapshot',
          '--baseline=$baselinePath',
          '--deviceSource=emulator',
        ]);

        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        final written =
            jsonDecode(File(baselinePath).readAsStringSync()) as List<Object?>;
        final emulator = written.cast<Map<String, Object?>>().singleWhere(
          (entry) => entry['name'] == 'example_app_boot_wall_ms_emulator',
        );
        expect(emulator['source'], 'emulator');
        expect(emulator['value'], 406428.0);
        expect(emulator['recordedAtMs'], 2000);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test('--deviceMetricName chỉ đổi tên khi --device được đo — không '
        '--device thì baseline không đổi tên/giá trị gì cả', () async {
      final baselinePath = '${tempDir.path}/baseline.json';
      File(baselinePath).writeAsStringSync(
        jsonEncode([
          {
            'name': 'example_app_boot_wall_ms',
            'source': 'realDevice',
            'value': 12345.0,
            'unit': 'ms',
            'recordedAtMs': 1000,
          },
        ]),
      );

      final result = await _run([
        'snapshot',
        '--baseline=$baselinePath',
        '--deviceMetricName=example_app_boot_wall_ms_emulator',
      ]);

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final written =
          jsonDecode(File(baselinePath).readAsStringSync()) as List<Object?>;
      final names = written
          .cast<Map<String, Object?>>()
          .map((e) => e['name'])
          .toSet();
      // No --device given -> _measureRealDevice never runs -> the
      // renamed metric is never written, the original name's old value
      // survives untouched.
      expect(names, isNot(contains('example_app_boot_wall_ms_emulator')));
      expect(names, contains('example_app_boot_wall_ms'));
    }, timeout: const Timeout(Duration(seconds: 30)));
  });
}
