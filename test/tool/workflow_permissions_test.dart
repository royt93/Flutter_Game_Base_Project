import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Every workflow must state what its GITHUB_TOKEN may do, so a repo whose
// default token is read-write cannot quietly widen a job's reach. Parsing is
// line based on purpose: a top-level `permissions:` key starts at column 0.
void main() {
  final workflows =
      Directory('.github/workflows')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('there are workflows to check', () {
    expect(workflows, isNotEmpty);
  });

  for (final file in workflows) {
    final name = file.uri.pathSegments.last;
    final lines = file.readAsLinesSync();

    test('$name declares top-level permissions', () {
      expect(
        lines.any((l) => RegExp(r'^permissions:').hasMatch(l)),
        isTrue,
        reason: 'add a top-level permissions: block to $name',
      );
    });

    test('$name never uses pull_request_target', () {
      expect(lines.any((l) => l.contains('pull_request_target')), isFalse);
    });
  }

  test('ci.yml only reads', () {
    final lines = File('.github/workflows/ci.yml').readAsLinesSync();
    final start = lines.indexWhere((l) => l.startsWith('permissions:'));
    expect(start, isNonNegative);
    final block = <String>[];
    for (var i = start + 1; i < lines.length && lines[i].startsWith(' '); i++) {
      block.add(lines[i].trim());
    }
    expect(block, isNotEmpty);
    expect(block.where((l) => l.endsWith(': write')), isEmpty);
    expect(block, contains('contents: read'));
  });
}
