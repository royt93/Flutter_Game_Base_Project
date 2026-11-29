// ENH-129: every type exported from lib/roy_casual_kit.dart needs a `///` doc.
// Types only (class/enum/mixin/typedef/extension type), not members: turning on
// `public_member_api_docs` for the whole package flags ~3000 members, so this
// guard stops the type count from growing without that noise.
//
//   dart run tool/dartdoc_coverage_check.dart          # fail on any undocumented type
//   dart run tool/dartdoc_coverage_check.dart --list   # print them and exit 0
import 'dart:io';

/// Path prefix of the package being checked (`lib/...` paths are resolved
/// under it); tests point this at a fixture.
String packageRoot = '';

final _export = RegExp(
  r'''^export\s+['"]([^'"]+)['"]\s*(show\s+([^;]+))?[^;]*;''',
  multiLine: true,
);
final _decl = RegExp(
  r'^(?:(?:abstract|sealed|final|base|interface|mixin|augment)\s+)*'
  r'(class|enum|mixin|typedef|extension\s+type)\s+([A-Za-z]\w*)',
);

/// Exported files reachable from [entry], with the `show` filter (or null).
Map<String, Set<String>?> exportedFiles(String entry) {
  final out = <String, Set<String>?>{};
  void visit(String path, Set<String>? show) {
    if (out.containsKey(path)) return;
    out[path] = show;
    final file = File(path);
    if (!file.existsSync()) return;
    for (final m in _export.allMatches(file.readAsStringSync())) {
      final target = m.group(1)!;
      if (target.startsWith('dart:')) continue;
      final resolved = target.startsWith('package:roy_casual_kit/')
          ? '${packageRoot}lib/${target.substring('package:roy_casual_kit/'.length)}'
          : File(path).parent.uri.resolve(target).toFilePath();
      final names = m
          .group(3)
          ?.split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();
      visit(resolved, names);
    }
  }

  visit(entry, null);
  out.remove(entry);
  return out;
}

/// `path:Type` for each exported type with no `///` directly above it.
List<String> undocumentedTypes(String entry) {
  final missing = <String>[];
  exportedFiles(entry).forEach((path, show) {
    final file = File(path);
    if (!file.existsSync()) return;
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final m = _decl.firstMatch(lines[i]);
      if (m == null) continue;
      final name = m.group(2)!;
      if (name.startsWith('_')) continue;
      if (show != null && !show.contains(name)) continue;
      var j = i - 1;
      while (j >= 0 && lines[j].trimLeft().startsWith('@')) {
        j--;
      }
      final documented = j >= 0 && lines[j].trimLeft().startsWith('///');
      if (!documented) {
        missing.add('${path.replaceFirst('${packageRoot}lib/', '')}:$name');
      }
    }
  });
  return missing..sort();
}

void main(List<String> args) {
  final rootArg = args.where((a) => a.startsWith('--root=')).firstOrNull;
  if (rootArg != null) {
    packageRoot = rootArg.substring('--root='.length);
    if (!packageRoot.endsWith('/')) packageRoot += '/';
  }
  final missing = undocumentedTypes('${packageRoot}lib/roy_casual_kit.dart');
  if (args.contains('--list')) {
    missing.forEach(stdout.writeln);
    stdout.writeln('${missing.length} exported type(s) without dartdoc.');
    return;
  }
  if (missing.isEmpty) {
    stdout.writeln('Dartdoc coverage: every exported type is documented.');
    return;
  }
  stderr.writeln('${missing.length} exported type(s) without a /// doc:');
  missing.forEach(stderr.writeln);
  exitCode = 1;
}
