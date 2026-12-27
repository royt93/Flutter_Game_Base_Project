import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/` is published to pub.dev as is, so it must hold source code only: a
/// stray prompt or notes file there would ship to every consumer.
void main() {
  test('lib/ contains no Markdown or text notes', () {
    final stray = [
      for (final e in Directory('lib').listSync(recursive: true))
        if (e is File &&
            RegExp(
              r'\.(md|txt)(\.[a-z]+)?$',
              caseSensitive: false,
            ).hasMatch(e.path))
          e.path,
    ];
    expect(stray, isEmpty);
  });

  test('the internal audit prompts in doc/ stay out of the package', () {
    final rules = File('.pubignore')
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'));
    expect(rules, contains('doc/'));
    expect(File('doc/audit/aos17.MD').existsSync(), isTrue);
  });
}
