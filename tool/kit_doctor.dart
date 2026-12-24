// One command for "is the project healthy right now": analyze, the public-API
// gate, the quality gates, the git tree, how soon a device measurement expires
// and (with --ci) the latest CI run. Read-only: never commits, tags or pushes.
//
// Usage: dart run tool/kit_doctor.dart [--ci] [--only=git,analyze]
// Exit code: 1 when any check FAILs (WARN does not fail), 64 for bad usage.
import 'dart:io';

enum DoctorStatus { pass, warn, fail }

class DoctorResult {
  const DoctorResult(this.name, this.status, this.detail, {this.hint = ''});
  final String name;
  final DoctorStatus status;
  final String detail;

  /// What to run or do about it; empty when there is nothing to fix.
  final String hint;
}

typedef Runner = Future<ProcessResult> Function(String exe, List<String> args);

DoctorStatus worst(List<DoctorStatus> all) =>
    all.fold(DoctorStatus.pass, (a, b) => b.index > a.index ? b : a);

int exitCodeFor(List<DoctorResult> results) =>
    worst([for (final r in results) r.status]) == DoctorStatus.fail ? 1 : 0;

String _tail(String text, int lines) {
  final all = text.trim().split('\n');
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}

/// Runs one command; non-zero exit is FAIL. With [warnOnOutput], a green run
/// whose output has a line containing it is WARN (the line becomes the detail).
Future<DoctorResult> commandCheck(
  String name,
  String exe,
  List<String> args,
  Runner run, {
  String? warnOnOutput,
}) async {
  final line = '$exe ${args.join(' ')}';
  final ProcessResult r;
  try {
    r = await run(exe, args);
  } on ProcessException catch (e) {
    return DoctorResult(
      name,
      DoctorStatus.fail,
      'could not run $exe: ${e.message}',
      hint: 'install $exe and put it on PATH',
    );
  }
  final out = '${r.stdout}';
  if (r.exitCode != 0) {
    return DoctorResult(
      name,
      DoctorStatus.fail,
      'exit ${r.exitCode}',
      hint: '$line\n${_tail('$out\n${r.stderr}', 8)}',
    );
  }
  if (warnOnOutput != null) {
    for (final l in out.split('\n')) {
      if (l.contains(warnOnOutput)) {
        return DoctorResult(name, DoctorStatus.warn, l.trim(), hint: line);
      }
    }
  }
  return DoctorResult(name, DoctorStatus.pass, '');
}

/// Branch, uncommitted files and unpushed commits. All WARN: a dirty tree is
/// normal mid-work, and a missing git is not a fault of the project.
Future<DoctorResult> gitCheck(Runner run) async {
  try {
    final status = await run('git', ['status', '--porcelain']);
    if (status.exitCode != 0) {
      return const DoctorResult(
        'git',
        DoctorStatus.warn,
        'git status failed (not a repository?)',
      );
    }
    final branch =
        '${(await run('git', ['rev-parse', '--abbrev-ref', 'HEAD'])).stdout}'
            .trim();
    final ahead = await run('git', ['rev-list', '--count', '@{u}..HEAD']);
    final problems = <String>[];
    final dirty = '${status.stdout}'
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .length;
    if (dirty > 0) {
      problems.add('$dirty uncommitted file(s)');
    }
    if (branch != 'main') {
      problems.add('on branch "$branch", not main');
    }
    final n = ahead.exitCode == 0 ? int.tryParse('${ahead.stdout}'.trim()) : 0;
    if (n != null && n > 0) {
      problems.add('$n commit(s) not pushed');
    }
    if (problems.isEmpty) {
      return const DoctorResult('git', DoctorStatus.pass, '');
    }
    return DoctorResult(
      'git',
      DoctorStatus.warn,
      problems.join('; '),
      hint: 'commit or stash, switch to main, push when CI is idle',
    );
  } on ProcessException {
    return const DoctorResult('git', DoctorStatus.warn, 'git is not installed');
  }
}

/// Latest `ci.yml` run via `gh`. FAIL only when it finished red; everything
/// else that stops us knowing (no gh, logged out, still running) is WARN.
Future<DoctorResult> ciCheck(Runner run) async {
  const unknown = DoctorResult(
    'ci',
    DoctorStatus.warn,
    'could not read CI (gh missing or not logged in)',
    hint: 'gh auth login',
  );
  try {
    final r = await run('gh', [
      'run',
      'list',
      '--workflow=ci.yml',
      '--limit',
      '1',
      '--json',
      'status,conclusion,headSha',
      '--jq',
      '.[0] | "\\(.status) \\(.conclusion) \\(.headSha)"',
    ]);
    if (r.exitCode != 0) return unknown;
    final parts = '${r.stdout}'.trim().split(' ');
    if (parts.length != 3 || parts[0] == 'null') {
      return const DoctorResult('ci', DoctorStatus.warn, 'no CI run found');
    }
    final [status, conclusion, sha] = parts;
    if (status != 'completed') {
      return DoctorResult(
        'ci',
        DoctorStatus.warn,
        'latest run is $status'.replaceAll('_', ' '),
      );
    }
    if (conclusion != 'success') {
      return DoctorResult(
        'ci',
        DoctorStatus.fail,
        'latest run $conclusion',
        hint: 'gh run view --log-failed',
      );
    }
    final head = '${(await run('git', ['rev-parse', 'HEAD'])).stdout}'.trim();
    if (head != sha) {
      return const DoctorResult(
        'ci',
        DoctorStatus.warn,
        'latest green run is not HEAD',
        hint: 'wait for the run on HEAD',
      );
    }
    return const DoctorResult('ci', DoctorStatus.pass, '');
  } on ProcessException {
    return unknown;
  }
}

String formatReport(List<DoctorResult> results) {
  final b = StringBuffer();
  final width = results.fold<int>(
    0,
    (w, r) => r.name.length > w ? r.name.length : w,
  );
  for (final r in results) {
    final tag = r.status.name.toUpperCase().padRight(4);
    final detail = r.detail.isEmpty ? '' : '  ${r.detail}';
    b.writeln('$tag  ${r.name.padRight(width)}$detail');
    if (r.hint.isNotEmpty) {
      for (final (i, l) in r.hint.split('\n').indexed) {
        b.writeln('${' ' * (6 + width)}${i == 0 ? 'fix: ' : '     '}$l');
      }
    }
  }
  int count(DoctorStatus s) => results.where((r) => r.status == s).length;
  b.writeln();
  b.writeln(
    'Summary: ${count(DoctorStatus.pass)} pass, ${count(DoctorStatus.warn)} warn, ${count(DoctorStatus.fail)} fail',
  );
  b.writeln(
    'Verdict: ${worst([for (final r in results) r.status]).name.toUpperCase()}',
  );
  return b.toString();
}

class DoctorCheck {
  const DoctorCheck(this.name, this.run);
  final String name;
  final Future<DoctorResult> Function(Runner) run;
}

DoctorCheck _cmd(
  String name,
  String exe,
  List<String> args, {
  String? warnOnOutput,
}) => DoctorCheck(
  name,
  (run) => commandCheck(name, exe, args, run, warnOnOutput: warnOnOutput),
);

List<DoctorCheck> selectChecks({required bool ci, Set<String>? only}) {
  final all = [
    _cmd('analyze', 'flutter', ['analyze']),
    _cmd('api', 'dart', ['run', 'tool/api_compatibility.dart', 'check']),
    _cmd('accessibility', 'dart', [
      'run',
      'tool/accessibility_audit_check.dart',
      '--minSeverity=info',
    ]),
    _cmd('sbom', 'dart', [
      'run',
      'tool/dependency_sbom_check.dart',
      '--suppressions=tool/dependency_sbom_suppressions.json',
    ]),
    _cmd('assets', 'dart', ['run', 'tool/asset_license_check.dart']),
    _cmd('perf', 'dart', [
      'run',
      'tool/performance_budget_check.dart',
      'check',
    ], warnOnOutput: 'warning:'),
    _cmd('deprecation', 'dart', ['run', 'tool/deprecation_check.dart']),
    _cmd('dartdoc', 'dart', ['run', 'tool/dartdoc_coverage_check.dart']),
    const DoctorCheck('git', gitCheck),
    if (ci) const DoctorCheck('ci', ciCheck),
  ];
  if (only == null) return all;
  final known = {for (final c in all) c.name};
  final unknown = only.difference(known);
  if (unknown.isNotEmpty) {
    throw ArgumentError.value(
      unknown.join(','),
      'only',
      'unknown check; known: ${known.join(', ')}',
    );
  }
  return [
    for (final c in all)
      if (only.contains(c.name)) c,
  ];
}

Future<ProcessResult> _systemRunner(String exe, List<String> args) =>
    Process.run(exe, args);

Future<void> main(List<String> args) async {
  var ci = false;
  Set<String>? only;
  for (final a in args) {
    if (a == '--ci') {
      ci = true;
    } else if (a.startsWith('--only=')) {
      only = a.substring(7).split(',').where((s) => s.isNotEmpty).toSet();
    } else {
      stderr.writeln(
        'Usage: dart run tool/kit_doctor.dart [--ci] [--only=a,b]',
      );
      exitCode = 64;
      return;
    }
  }
  final List<DoctorCheck> checks;
  try {
    checks = selectChecks(ci: ci, only: only);
  } on ArgumentError catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
    return;
  }
  final results = <DoctorResult>[];
  for (final c in checks) {
    stderr.writeln('running ${c.name} ...');
    results.add(await c.run(_systemRunner));
  }
  stdout.write(formatReport(results));
  exitCode = exitCodeFor(results);
}
