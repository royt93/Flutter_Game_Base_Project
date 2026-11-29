import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Future<ProcessResult> _run(List<String> args) =>
    Process.run('dart', ['run', 'tool/dartdoc_coverage_check.dart', ...args]);

void main() {
  test(
    'real package: every exported type has a doc',
    () async {
      final r = await _run([]);
      expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
      expect(r.stdout as String, contains('every exported type is documented'));
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  group('fixture package', () {
    late Directory root;
    setUp(() {
      root = Directory.systemTemp.createTempSync('dartdoc_cov_');
      Directory('${root.path}/lib').createSync();
    });
    tearDown(() => root.deleteSync(recursive: true));

    void write(String name, String body) =>
        File('${root.path}/lib/$name').writeAsStringSync(body);

    test(
      'flags a class, enum and typedef without ///',
      () async {
        write('roy_casual_kit.dart', "export 'a.dart';\n");
        write(
          'a.dart',
          'class Bare {}\nenum Mode { a }\ntypedef Fn = void Function();\n',
        );
        final r = await _run(['--root=${root.path}']);
        expect(r.exitCode, 1);
        final err = r.stderr as String;
        expect(err, contains('a.dart:Bare'));
        expect(err, contains('a.dart:Mode'));
        expect(err, contains('a.dart:Fn'));
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    test(
      'accepts docs above annotations, ignores private and unexported',
      () async {
        write('roy_casual_kit.dart', "export 'a.dart' show Shown;\n");
        write(
          'a.dart',
          '/// Documented.\n@immutable\nclass Shown {}\nclass Hidden {}\nclass _Private {}\n',
        );
        final r = await _run(['--root=${root.path}']);
        expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    test(
      'a plain // comment is not a doc',
      () async {
        write('roy_casual_kit.dart', "export 'a.dart';\n");
        write('a.dart', '// not a doc\nclass Bare {}\n');
        final r = await _run(['--root=${root.path}']);
        expect(r.exitCode, 1);
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });
}
