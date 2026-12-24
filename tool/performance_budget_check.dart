// Performance Budget CI gate (FEAT-80).
//
// Checks frame-time/allocation/asset-load metrics against a committed
// budget policy (tool/performance_budget_policy.json), with regression
// detection against a committed baseline (tool/performance_budget_baseline.json).
//
// Two measurement sources, both real, never fabricated:
// - `hostHeadless`: re-measured fresh every run by calling this repo's own
//   `runPooled`/`runUnpooled` (tool/object_pool_benchmark.dart, FEAT-48) —
//   the allocation-reduction percentage this benchmark reports is
//   deterministic and reproducible on any host/CI runner.
// - `realDevice`: NOT reproducible headless. Only measured when `--device=`
//   names a real, currently-connected device — this runs
//   `example/integration_test/app_boot_test.dart` on it and times real
//   wall-clock boot time. Without `--device=`, `check` falls back to
//   whatever `realDevice` value is already committed in the baseline
//   (from the last real smoke-test run) rather than pretending a fresh
//   number exists — this is why every metric records its own
//   `recordedAtMs`, and why a policy can set `maxAgeMs` to force a
//   periodic re-run (a stale device number is a `staleMeasurement`
//   violation, not a silent pass).
//
// `--deviceMetricName=` (default `example_app_boot_wall_ms`) is the metric
// name the device measurement is recorded under. A CI-emulator run is NOT
// the same population as a real physical device — an emulator's cold-boot
// wall time is routinely 5-10x a real device's, so `.github/workflows/
// benchmark.yml` passes a distinct `example_app_boot_wall_ms_emulator`
// here rather than writing into the physical-device metric name
// `tool/performance_budget_policy.json` actually gates on. Only a name
// with a matching policy entry is ever checked — an emulator name with no
// policy entry is recorded in the baseline (for visibility) but never
// gates anything.
//
// `--deviceSource=realDevice|emulator` (default `realDevice`) records the
// measurement's provenance; the CI emulator run passes `emulator` so it can
// never be mistaken for the physical-device evidence a policy requires.
//
// Usage:
//   dart run tool/performance_budget_check.dart check [--device=<id>]
//     [--deviceMetricName=example_app_boot_wall_ms]
//     [--deviceSource=realDevice]
//     [--policies=tool/performance_budget_policy.json]
//     [--baseline=tool/performance_budget_baseline.json]
//   dart run tool/performance_budget_check.dart snapshot [--device=<id>]
//     [--deviceMetricName=example_app_boot_wall_ms]
//     [--deviceSource=realDevice]
//     [--baseline=tool/performance_budget_baseline.json]
//
// `check` never writes the baseline file — only `snapshot` does, mirroring
// tool/api_compatibility.dart's check/snapshot split.

import 'dart:convert';
import 'dart:io';

import 'package:roy_casual_kit/core/utils/performance_budget.dart';

import 'object_pool_benchmark.dart' show runPooled, runUnpooled;

const _defaultPolicyPath = 'tool/performance_budget_policy.json';
const _defaultBaselinePath = 'tool/performance_budget_baseline.json';
const _defaultDeviceMetricName = 'example_app_boot_wall_ms';
const _defaultDeviceSource = MeasurementSource.realDevice;

/// Device measurements are either physical or emulated; `hostHeadless` is
/// measured in-process and never selectable here. Null means invalid input.
MeasurementSource? parseDeviceSource(String? value) => switch (value) {
  null => _defaultDeviceSource,
  'realDevice' => MeasurementSource.realDevice,
  'emulator' => MeasurementSource.emulator,
  _ => null,
};

Future<void> main(List<String> args) async {
  String? command;
  final options = <String, String>{};
  for (final arg in args) {
    if (!arg.startsWith('--')) {
      command ??= arg;
      continue;
    }
    final eq = arg.indexOf('=');
    if (eq == -1) {
      options[arg.substring(2)] = 'true';
    } else {
      options[arg.substring(2, eq)] = arg.substring(eq + 1);
    }
  }
  command ??= 'check';
  final policyPath = options['policies'] ?? _defaultPolicyPath;
  final baselinePath = options['baseline'] ?? _defaultBaselinePath;
  final deviceId = options['device'];
  final deviceMetricName =
      options['deviceMetricName'] ?? _defaultDeviceMetricName;
  final deviceSource = parseDeviceSource(options['deviceSource']);
  final nowMsOption = options['nowMs'];
  final nowMs = nowMsOption == null
      ? DateTime.now().millisecondsSinceEpoch
      : int.tryParse(nowMsOption);
  if (nowMs == null) {
    stderr.writeln('--nowMs must be an integer (epoch milliseconds)');
    exitCode = 64;
    return;
  }
  if (deviceSource == null) {
    stderr.writeln('--deviceSource must be realDevice or emulator');
    exitCode = 64;
    return;
  }

  switch (command) {
    case 'check':
      await _check(
        policyPath: policyPath,
        baselinePath: baselinePath,
        deviceId: deviceId,
        deviceMetricName: deviceMetricName,
        deviceSource: deviceSource,
        nowMs: nowMs,
      );
    case 'snapshot':
      await _snapshot(
        baselinePath: baselinePath,
        deviceId: deviceId,
        deviceMetricName: deviceMetricName,
        deviceSource: deviceSource,
      );
    default:
      stderr.writeln(
        'Usage: dart run tool/performance_budget_check.dart '
        '[check|snapshot] [--device=<id>] [--deviceMetricName=<name>] '
        '[--deviceSource=realDevice|emulator] '
        '[--policies=<path>] [--baseline=<path>] [--nowMs=<epoch ms>]',
      );
      exitCode = 64;
  }
}

List<PerformanceBudgetMetric> _measureHostHeadless() {
  const frames = 600;
  const spawnPerFrame = 10;
  const lifetimeFrames = 15;
  const capacity = 200;
  final pooled = runPooled(
    frames: frames,
    spawnPerFrame: spawnPerFrame,
    lifetimeFrames: lifetimeFrames,
    capacity: capacity,
  );
  final unpooled = runUnpooled(
    frames: frames,
    spawnPerFrame: spawnPerFrame,
    lifetimeFrames: lifetimeFrames,
  );
  final reductionPercent = unpooled.totalAllocations == 0
      ? 0.0
      : (1 - pooled.totalAllocations / unpooled.totalAllocations) * 100;
  return [
    PerformanceBudgetMetric(
      name: 'object_pool_allocation_reduction_percent',
      source: MeasurementSource.hostHeadless,
      value: reductionPercent,
      unit: '%',
    ),
    PerformanceBudgetMetric(
      name: 'object_pool_pooled_elapsed_us',
      source: MeasurementSource.hostHeadless,
      value: pooled.elapsed.inMicroseconds.toDouble(),
      unit: 'us',
    ),
  ];
}

/// Runs the real device-boot integration test on [deviceId] and returns its
/// real wall-clock duration as a [MeasurementSource.realDevice] metric, or
/// `null` if the run itself failed (never fabricates a number on failure).
Future<PerformanceBudgetMetric?> _measureRealDevice(
  String deviceId,
  String metricName,
  MeasurementSource source,
) async {
  final stopwatch = Stopwatch()..start();
  final result = await Process.run('flutter', [
    'test',
    'integration_test/app_boot_test.dart',
    '-d',
    deviceId,
    '--dart-define=E2E_TEST=true',
    '--plain-name=app boots to HomeScreen',
  ], workingDirectory: 'example');
  stopwatch.stop();
  if (result.exitCode != 0) {
    stderr.writeln('Device measurement on $deviceId failed:');
    stderr.writeln(result.stdout);
    stderr.writeln(result.stderr);
    return null;
  }
  return PerformanceBudgetMetric(
    name: metricName,
    source: source,
    value: stopwatch.elapsedMilliseconds.toDouble(),
    unit: 'ms',
    recordedAtMs: DateTime.now().millisecondsSinceEpoch,
    deviceLabel: await _deviceLabel(deviceId),
  );
}

/// `ro.product.model` of the adb device, or `null` if adb cannot tell.
Future<String?> _deviceLabel(String deviceId) async {
  try {
    final r = await Process.run('adb', [
      '-s',
      deviceId,
      'shell',
      'getprop',
      'ro.product.model',
    ]);
    final label = (r.stdout as String).trim();
    return r.exitCode == 0 && label.isNotEmpty ? label : null;
  } on Object {
    return null;
  }
}

/// Warn this long before a measurement passes its policy's `maxAgeMs`.
const _expiryWarningWindowMs = 7 * 24 * 60 * 60 * 1000;

/// One line per measurement that is still valid but expires within seven
/// days (strictly). An already-stale one gets none: the gate itself fails for it.
List<String> expiryWarnings(
  List<PerformanceBudgetMetric> measurements,
  List<BudgetPolicy> policies, {
  required int nowMs,
}) {
  final out = <String>[];
  for (final policy in policies) {
    final maxAge = policy.maxAgeMs;
    if (maxAge == null) continue;
    for (final m in measurements) {
      final at = m.recordedAtMs;
      if (m.name != policy.metricName || at == null) continue;
      final left = maxAge - (nowMs - at);
      if (left < 0 || left >= _expiryWarningWindowMs) continue;
      final days = (left / Duration.millisecondsPerDay).ceil();
      out.add(
        '${m.name} measurement expires in $days day(s); re-measure with '
        '`dart run tool/performance_budget_check.dart snapshot --device=<id>`',
      );
    }
  }
  return out;
}

/// One line per metric re-measured on a different device model than the
/// baseline's. Skipped when either side has no label (old baseline).
List<String> deviceChangeWarnings({
  required List<PerformanceBudgetMetric> baseline,
  required List<PerformanceBudgetMetric> fresh,
}) {
  final out = <String>[];
  for (final f in fresh) {
    final label = f.deviceLabel;
    if (label == null) continue;
    for (final b in baseline) {
      final old = b.deviceLabel;
      if (b.name == f.name && old != null && old != label) {
        out.add(
          '${f.name} was measured on "$label" but the baseline is from '
          '"$old"; the numbers are not comparable',
        );
      }
    }
  }
  return out;
}

List<BudgetPolicy> _loadPolicies(String path) {
  final file = File(path);
  if (!file.existsSync()) return const [];
  final raw = jsonDecode(file.readAsStringSync()) as List<Object?>;
  return raw
      .whereType<Map>()
      .map((e) => BudgetPolicy.fromJson(Map<String, Object?>.from(e)))
      .toList();
}

List<PerformanceBudgetMetric> _loadMetrics(String path) {
  final file = File(path);
  if (!file.existsSync()) return const [];
  final raw = jsonDecode(file.readAsStringSync()) as List<Object?>;
  return raw
      .whereType<Map>()
      .map(
        (e) => PerformanceBudgetMetric.fromJson(Map<String, Object?>.from(e)),
      )
      .toList();
}

Future<void> _check({
  required String policyPath,
  required String baselinePath,
  String? deviceId,
  String deviceMetricName = _defaultDeviceMetricName,
  MeasurementSource deviceSource = _defaultDeviceSource,
  required int nowMs,
}) async {
  final policies = _loadPolicies(policyPath);
  final baseline = _loadMetrics(baselinePath);
  final fresh = _measureHostHeadless();
  if (deviceId != null) {
    final measured = await _measureRealDevice(
      deviceId,
      deviceMetricName,
      deviceSource,
    );
    if (measured != null) fresh.add(measured);
  }
  for (final w in deviceChangeWarnings(baseline: baseline, fresh: fresh)) {
    stdout.writeln('warning: $w');
  }
  // realDevice metrics not freshly re-measured this run fall back to the
  // committed baseline's last real recording (age-gated by maxAgeMs below).
  final measurements = <String, PerformanceBudgetMetric>{
    for (final m in baseline) m.name: m,
    for (final m in fresh) m.name: m,
  }.values.toList();

  final result = checkPerformanceBudgets(
    measurements: measurements,
    policies: policies,
    baseline: baseline,
    nowMs: nowMs,
  );

  for (final w in expiryWarnings(measurements, policies, nowMs: nowMs)) {
    stdout.writeln('warning: $w');
  }
  for (final metric in measurements) {
    stdout.writeln(
      'measured: ${metric.name}=${metric.value}${metric.unit} (${metric.source.name})',
    );
  }
  if (result.passed) {
    stdout.writeln('Performance budget: PASS (${policies.length} policies)');
  } else {
    stderr.writeln('Performance budget: FAIL');
    for (final violation in result.violations) {
      stderr.writeln(' - $violation');
    }
  }
  exitCode = result.passed ? 0 : 1;
}

Future<void> _snapshot({
  required String baselinePath,
  String? deviceId,
  String deviceMetricName = _defaultDeviceMetricName,
  MeasurementSource deviceSource = _defaultDeviceSource,
}) async {
  final existing = _loadMetrics(baselinePath);
  final now = DateTime.now().millisecondsSinceEpoch;
  final fresh = _measureHostHeadless()
      .map(
        (m) => PerformanceBudgetMetric(
          name: m.name,
          source: m.source,
          value: m.value,
          unit: m.unit,
          recordedAtMs: now,
        ),
      )
      .toList();
  if (deviceId != null) {
    final measured = await _measureRealDevice(
      deviceId,
      deviceMetricName,
      deviceSource,
    );
    if (measured == null) {
      stderr.writeln(
        'Device measurement failed; keeping previous realDevice metrics in baseline.',
      );
    } else {
      fresh.add(measured);
    }
  }
  final merged = <String, PerformanceBudgetMetric>{
    for (final m in existing) m.name: m,
    for (final m in fresh) m.name: m,
  }.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  await File(baselinePath).writeAsString(
    const JsonEncoder.withIndent(
      '  ',
    ).convert(merged.map((m) => m.toJson()).toList()),
  );
  stdout.writeln('Wrote $baselinePath (${merged.length} metrics)');
}
