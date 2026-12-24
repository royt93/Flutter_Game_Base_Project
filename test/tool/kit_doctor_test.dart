import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/kit_doctor.dart';

/// A runner that answers from a table keyed by `exe args...`; anything not in
/// the table exits 0 with no output (a green command).
Runner _fake(Map<String, ProcessResult> table) =>
    (exe, args) async =>
        table['$exe ${args.join(' ')}'.trim()] ?? ProcessResult(0, 0, '', '');

ProcessResult _r(int code, [String out = '', String err = '']) =>
    ProcessResult(0, code, out, err);

void main() {
  group('worst / exitCodeFor', () {
    test('FAIL beats WARN beats PASS; empty list is PASS', () {
      expect(worst(const []), DoctorStatus.pass);
      expect(
        worst(const [DoctorStatus.pass, DoctorStatus.warn]),
        DoctorStatus.warn,
      );
      expect(
        worst(const [DoctorStatus.warn, DoctorStatus.fail, DoctorStatus.pass]),
        DoctorStatus.fail,
      );
    });

    test('only FAIL makes a non-zero exit code', () {
      DoctorResult r(DoctorStatus s) => DoctorResult('x', s, '');
      expect(exitCodeFor([r(DoctorStatus.pass), r(DoctorStatus.warn)]), 0);
      expect(exitCodeFor([r(DoctorStatus.pass), r(DoctorStatus.fail)]), 1);
      expect(exitCodeFor(const []), 0);
    });
  });

  group('commandCheck', () {
    test('exit 0 is PASS', () async {
      final r = await commandCheck('analyze', 'flutter', [
        'analyze',
      ], _fake({}));
      expect(r.status, DoctorStatus.pass);
      expect(r.name, 'analyze');
    });

    test(
      'a red gate is FAIL with the command and the last lines as hint',
      () async {
        final out = List.generate(12, (i) => 'line $i').join('\n');
        final r = await commandCheck(
          'dartdoc coverage',
          'dart',
          ['run', 'tool/dartdoc_coverage_check.dart'],
          _fake({
            'dart run tool/dartdoc_coverage_check.dart': _r(1, out, 'boom'),
          }),
        );
        expect(r.status, DoctorStatus.fail);
        expect(r.hint, contains('dart run tool/dartdoc_coverage_check.dart'));
        expect(r.hint, contains('boom'));
        expect(r.hint, contains('line 11'));
        expect(r.hint, isNot(contains('line 0\n')), reason: 'only the tail');
      },
    );

    test('a command that cannot start is FAIL, not a crash', () async {
      final r = await commandCheck('x', 'nope', const [], (e, a) async {
        throw const ProcessException('nope', []);
      });
      expect(r.status, DoctorStatus.fail);
      expect(r.detail, contains('could not run'));
    });

    test(
      'warnOnOutput turns a green run that printed a warning into WARN',
      () async {
        final cmd = {
          'dart run tool/performance_budget_check.dart check': _r(
            0,
            'measured: a=1\nwarning: example_app_boot_wall_ms measurement expires in 3 day(s)\nPASS',
          ),
        };
        final warn = await commandCheck(
          'perf',
          'dart',
          ['run', 'tool/performance_budget_check.dart', 'check'],
          _fake(cmd),
          warnOnOutput: 'warning:',
        );
        expect(warn.status, DoctorStatus.warn);
        expect(warn.detail, contains('expires in 3 day(s)'));
        final clean = await commandCheck(
          'perf',
          'dart',
          ['run', 'tool/performance_budget_check.dart', 'check'],
          _fake({}),
          warnOnOutput: 'warning:',
        );
        expect(clean.status, DoctorStatus.pass);
      },
    );

    test('a red run stays FAIL even with warnOnOutput', () async {
      final r = await commandCheck(
        'perf',
        'dart',
        ['run', 'p'],
        _fake({'dart run p': _r(1, 'warning: x')}),
        warnOnOutput: 'warning:',
      );
      expect(r.status, DoctorStatus.fail);
    });
  });

  group('gitCheck', () {
    Runner git({
      String status = '',
      String branch = 'main',
      String ahead = '0',
    }) => _fake({
      'git status --porcelain': _r(0, status),
      'git rev-parse --abbrev-ref HEAD': _r(0, '$branch\n'),
      'git rev-list --count @{u}..HEAD': _r(0, '$ahead\n'),
    });

    test('clean main in sync is PASS', () async {
      expect((await gitCheck(git())).status, DoctorStatus.pass);
    });

    test('a dirty tree is WARN and says how many files', () async {
      final r = await gitCheck(git(status: ' M a.dart\n?? b.dart\n'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('2 uncommitted'));
    });

    test('one file and one commit are enough to warn', () async {
      expect(
        (await gitCheck(git(status: ' M a.dart\n'))).detail,
        contains('1 uncommitted'),
      );
      expect((await gitCheck(git(ahead: '1'))).detail, contains('1 commit'));
    });

    test('a branch other than main is WARN', () async {
      final r = await gitCheck(git(branch: 'feature'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('feature'));
    });

    test('unpushed commits are WARN', () async {
      final r = await gitCheck(git(ahead: '3'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('3 commit'));
    });

    test('git failing is WARN (not a project fault)', () async {
      final r = await gitCheck((e, a) async => _r(128, '', 'not a repo'));
      expect(r.status, DoctorStatus.warn);
    });

    test('no upstream is not reported as unpushed', () async {
      final r = await gitCheck(
        _fake({
          'git rev-parse --abbrev-ref HEAD': _r(0, 'main\n'),
          'git rev-list --count @{u}..HEAD': _r(128, '5\n', 'no upstream'),
        }),
      );
      expect(r.status, DoctorStatus.pass);
    });
  });

  group('ciCheck', () {
    Runner gh(String out, {int code = 0}) => _fake({
      'gh run list --workflow=ci.yml --limit 1 --json status,conclusion,headSha --jq .[0] | "\\(.status) \\(.conclusion) \\(.headSha)"':
          _r(code, out),
      'git rev-parse HEAD': _r(0, 'abc123\n'),
    });

    test('completed success on HEAD is PASS', () async {
      final r = await ciCheck(gh('completed success abc123'));
      expect(r.status, DoctorStatus.pass);
    });

    test('completed failure is FAIL', () async {
      final r = await ciCheck(gh('completed failure abc123'));
      expect(r.status, DoctorStatus.fail);
    });

    test('still running is WARN', () async {
      final r = await ciCheck(gh('in_progress  abc123'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('in progress'));
    });

    test('green but for an older commit is WARN', () async {
      final r = await ciCheck(gh('completed success old999'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('not HEAD'));
    });

    test('gh missing or logged out is WARN, never FAIL', () async {
      final r = await ciCheck(gh('', code: 1));
      expect(r.status, DoctorStatus.warn);
      final t = await ciCheck((e, a) async {
        throw const ProcessException('gh', []);
      });
      expect(t.status, DoctorStatus.warn);
    });

    test('no runs at all is WARN', () async {
      final r = await ciCheck(gh('null null null'));
      expect(r.status, DoctorStatus.warn);
      expect(r.detail, contains('no CI run'));
    });
  });

  group('formatReport', () {
    test('one line per check with the status, the summary and the hints', () {
      final text = formatReport([
        const DoctorResult('analyze', DoctorStatus.pass, ''),
        const DoctorResult(
          'git',
          DoctorStatus.warn,
          '2 uncommitted files',
          hint: 'commit them',
        ),
        const DoctorResult(
          'gate',
          DoctorStatus.fail,
          'exit 1',
          hint: 'dart run tool/x.dart',
        ),
      ]);
      expect(text, contains('PASS'));
      expect(text, contains('WARN'));
      expect(text, contains('FAIL'));
      expect(text, contains('analyze'));
      expect(text, contains('2 uncommitted files'));
      expect(text, contains('fix: commit them'));
      expect(text, contains('fix: dart run tool/x.dart'));
      expect(text, contains('1 pass, 1 warn, 1 fail'));
      expect(text.trim().split('\n').last, contains('FAIL'));
    });

    test('a multi-line hint is indented under one fix: label', () {
      final lines = formatReport(const [
        DoctorResult(
          'g',
          DoctorStatus.fail,
          'exit 1',
          hint: 'cmd\nout 1\nout 2',
        ),
      ]).split('\n');
      expect(lines.where((l) => l.contains('fix: ')), hasLength(1));
      expect(lines.any((l) => l.trim() == 'out 1'), isTrue);
    });

    test('an all-green report ends with a PASS verdict', () {
      final text = formatReport(const [
        DoctorResult('a', DoctorStatus.pass, ''),
      ]);
      expect(text.trim().split('\n').last, contains('PASS'));
    });
  });

  group('selectChecks', () {
    test('default has no CI check; --ci adds it last', () {
      final names = selectChecks(ci: false).map((c) => c.name).toList();
      expect(names, isNot(contains('ci')));
      expect(selectChecks(ci: true).last.name, 'ci');
    });

    test('--only keeps just the named checks, unknown names are an error', () {
      expect(selectChecks(ci: false, only: {'git'}).map((c) => c.name), [
        'git',
      ]);
      expect(
        () => selectChecks(ci: false, only: {'nope'}),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('every check has a unique name', () {
      final names = selectChecks(ci: true).map((c) => c.name).toList();
      expect(names.toSet().length, names.length);
    });
  });

  group('CLI', () {
    test(
      '--only=git runs without analyze and exits 0 or 1 with a verdict',
      () async {
        final r = await Process.run('dart', [
          'run',
          'tool/kit_doctor.dart',
          '--only=git',
        ]);
        expect(r.exitCode, anyOf(0, 1), reason: '${r.stdout}${r.stderr}');
        expect(r.stdout, contains('git'));
        expect(r.stdout, isNot(contains('analyze')));
      },
    );

    test('an unknown --only is a usage error (64)', () async {
      final r = await Process.run('dart', [
        'run',
        'tool/kit_doctor.dart',
        '--only=nope',
      ]);
      expect(r.exitCode, 64);
    });
  });
}
