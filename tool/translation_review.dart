import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/app_translations.dart';

const _locales = ['es', 'pt', 'id', 'th', 'ja'];
const _header = ['key', 'en', 'current', 'reviewed'];

List<List<String>> readCsv(String csv) {
  if (csv.startsWith('\ufeff')) csv = csv.substring(1);
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var closed = false;
  for (var i = 0; i < csv.length; i++) {
    final c = csv[i];
    if (quoted) {
      if (c != '"') {
        field.write(c);
      } else if (i + 1 < csv.length && csv[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
        closed = true;
      }
    } else if (c == ',' || c == '\n' || c == '\r') {
      row.add(field.toString());
      field = StringBuffer();
      closed = false;
      if (c != ',') {
        if (c == '\r') {
          if (i + 1 >= csv.length || csv[i + 1] != '\n') {
            throw const FormatException('Use LF or CRLF row separators');
          }
          i++;
        }
        rows.add(row);
        row = [];
      }
    } else if (c == '"' && field.isEmpty && !closed) {
      quoted = true;
    } else {
      if (c == '"' || closed) {
        throw const FormatException('Invalid CSV quoting');
      }
      field.write(c);
    }
  }
  if (quoted) throw const FormatException('Unterminated CSV quote');
  if (field.isNotEmpty || closed || row.isNotEmpty) {
    rows.add([...row, field.toString()]);
  }
  return rows;
}

String writeCsv(List<List<String>> rows) =>
    '${rows.map((row) => row.map((s) => '"${s.replaceAll('"', '""')}"').join(',')).join('\r\n')}\r\n';

void _validateLocale(Map<String, Map<String, String>> maps, String locale) {
  if (!_locales.contains(locale) || !maps.containsKey(locale)) {
    throw const FormatException('Locale must be es, pt, id, th or ja');
  }
  if (!maps.containsKey('en') ||
      maps['en']!.keys
          .toSet()
          .difference(maps[locale]!.keys.toSet())
          .isNotEmpty ||
      maps[locale]!.keys
          .toSet()
          .difference(maps['en']!.keys.toSet())
          .isNotEmpty) {
    throw const FormatException('English/locale keys differ');
  }
}

String exportCsv(Map<String, Map<String, String>> maps, String locale) {
  _validateLocale(maps, locale);
  return writeCsv([
    _header,
    for (final key in maps['en']!.keys)
      [key, maps['en']![key]!, maps[locale]![key]!, ''],
  ]);
}

List<String> _placeholders(String text) =>
    [...RegExp(r'@\w+|\{[^{}]+\}').allMatches(text).map((m) => m.group(0)!)]
      ..sort();

String _literal(String s) =>
    "'${s.replaceAll('\\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$').replaceAll('\n', r'\n').replaceAll('\r', r'\r').replaceAll('\t', r'\t')}'";

String importCsv(
  String source,
  Map<String, Map<String, String>> maps,
  String locale,
  String csv,
) {
  _validateLocale(maps, locale);
  final rows = readCsv(csv);
  if (rows.isEmpty ||
      rows.first.join('|') != _header.join('|') ||
      rows.first.length != 4) {
    throw const FormatException('Expected header: key,en,current,reviewed');
  }
  final edited = Map<String, String>.of(maps[locale]!);
  final seen = <String>{};
  var changes = 0;
  for (final row in rows.skip(1)) {
    if (row.length != 4) {
      throw const FormatException('Each row must have 4 fields');
    }
    final [key, english, current, reviewed] = row;
    if (!seen.add(key)) throw FormatException('Duplicate key: $key');
    if (!edited.containsKey(key)) throw FormatException('Unknown key: $key');
    if (maps['en']![key] != english || edited[key] != current) {
      throw FormatException('Stale baseline: $key; export again');
    }
    if (reviewed.isEmpty) continue;
    if (_placeholders(english).join('|') != _placeholders(reviewed).join('|')) {
      throw FormatException('Placeholder mismatch: $key');
    }
    if (reviewed.trim().isEmpty) {
      throw FormatException('Blank translation: $key');
    }
    if (reviewed != current) {
      edited[key] = reviewed;
      changes++;
    }
  }
  if (changes == 0) return source;
  // ponytail: these flat literal maps use fixed indentation; reject other source shapes.
  final block = RegExp(
    "^    '$locale': \\{\\n.*?^    \\},",
    multiLine: true,
    dotAll: true,
  );
  final matches = block.allMatches(source).toList();
  if (matches.length != 1) {
    throw const FormatException('Locale source block not found uniquely');
  }
  final replacement =
      "    '$locale': {\n${edited.entries.map((e) => '      ${_literal(e.key)}: ${_literal(e.value)},').join('\n')}\n    },";
  return source.replaceRange(
    matches.single.start,
    matches.single.end,
    replacement,
  );
}

void main() {
  test('translation review CSV', () {
    const action = String.fromEnvironment('ACTION');
    const locale = String.fromEnvironment('LOCALE');
    const path = String.fromEnvironment('FILE');
    if (!['export', 'import'].contains(action) || path.isEmpty) {
      throw const FormatException(
        'Use ACTION=export|import, LOCALE=es|pt|id|th|ja, FILE=path',
      );
    }
    final maps = AppTranslations().keys;
    final file = File(path);
    final source = File('lib/core/app_translations.dart');
    if (file.absolute.path == source.absolute.path ||
        (file.existsSync() &&
            file.resolveSymbolicLinksSync() ==
                source.resolveSymbolicLinksSync())) {
      throw const FormatException('CSV must not overwrite Dart source');
    }
    if (action == 'export') {
      if (file.existsSync()) {
        throw const FormatException('Output exists; choose a new CSV path');
      }
      file.writeAsStringSync(exportCsv(maps, locale), flush: true);
      stdout.writeln(
        'Exported $locale: ${maps['en']!.length} keys. Native review pending.',
      );
    } else {
      final original = source.readAsStringSync();
      final updated = importCsv(
        original,
        maps,
        locale,
        file.readAsStringSync(),
      );
      if (updated == original) {
        stdout.writeln('No reviewed changes.');
        return;
      }
      final temporary = File('${source.path}.review-$pid.tmp');
      try {
        temporary.writeAsStringSync(updated, flush: true);
        if (source.readAsStringSync() != original) {
          throw const FormatException('Source changed during import; retry');
        }
        temporary.renameSync(source.path);
      } finally {
        if (temporary.existsSync()) temporary.deleteSync();
      }
      stdout.writeln(
        'Imported $locale. Run dart format and translation parity tests.',
      );
    }
  });
}
