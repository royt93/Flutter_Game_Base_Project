import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/economy_certificate.dart';
import 'package:roy_casual_kit/core/replay_recorder.dart';
import 'package:roy_casual_kit/core/save_integrity.dart';
import 'package:roy_casual_kit/core/utils/akari.dart';
import 'package:roy_casual_kit/core/utils/futoshiki.dart';
import 'package:roy_casual_kit/core/utils/grid_pathfinding.dart';
import 'package:roy_casual_kit/core/utils/hitori.dart';
import 'package:roy_casual_kit/core/utils/kakuro.dart';
import 'package:roy_casual_kit/core/utils/masyu.dart';
import 'package:roy_casual_kit/core/utils/nurikabe.dart';
import 'package:roy_casual_kit/core/utils/remote_schema_compiler.dart';
import 'package:roy_casual_kit/core/utils/safe_json.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/slitherlink.dart';
import 'package:roy_casual_kit/core/utils/tents_and_trees.dart';

/// Functions whose doc comment promises "never throws". Each entry feeds the
/// bad inputs that have broken such a promise before (an empty secret, a
/// tampered or empty envelope) and asserts no exception escapes. Add a new
/// entry when a function gains that doc promise (see CLAUDE.md, BUG-112).
void main() {
  final signed = signExport({'a': 1}, 'k');
  final badEnvelopes = <String, Map<String, Object?>>{
    'empty map': {},
    'tampered checksum': {'a': 1, checksumKey: 'nope'},
    'validly signed other data': signed,
  };
  const badSecrets = ['', 'wrong'];

  group('never-throws contracts survive bad secrets and envelopes', () {
    for (final secret in badSecrets) {
      for (final e in badEnvelopes.entries) {
        final label = 'secret="$secret", ${e.key}';
        test('EconomyCertificate.verify: $label', () {
          expect(
            () => EconomyCertificate.verify(e.value, secret),
            returnsNormally,
          );
        });
        test('ReplayCapsule.importSigned: $label', () {
          expect(
            () => ReplayCapsule.importSigned(e.value, secret),
            returnsNormally,
          );
        });
        test('verifySignedFixture: $label', () {
          final schema = RemoteSchemaDef(
            packName: 'pack',
            versions: const [
              RemoteSchemaVersion(
                version: 1,
                fields: [
                  RemoteSchemaField(
                    name: 'title',
                    type: RemoteSchemaFieldType.string,
                  ),
                ],
              ),
            ],
          );
          late SdkResult<Map<String, Object?>> result;
          expect(
            () => result = verifySignedFixture(schema, e.value, secret),
            returnsNormally,
          );
          expect(result, isA<SdkFailure>(), reason: label);
        });
      }
    }

    test('asIntOr tolerates any runtime type', () {
      for (final v in <Object?>[null, 'x', 1.5, true, [], {}]) {
        expect(() => asIntOr(v, 7), returnsNormally);
      }
    });

    test('Futoshiki and Kakuro APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      expect(
        () => Futoshiki.solve(size: 0, givens: g1, constraints: const []),
        returnsNormally,
      );
      expect(
        () => Futoshiki.check(
          size: 0,
          givens: g1,
          constraints: const [],
          board: g1,
        ),
        returnsNormally,
      );
      expect(
        () => FutoshikiGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
      expect(
        () => Kakuro.solve(
          size: 0,
          rowSums: const [],
          colSums: const [],
          givens: g1,
        ),
        returnsNormally,
      );
      expect(
        () => Kakuro.check(
          size: 0,
          rowSums: const [],
          colSums: const [],
          givens: g1,
          board: g1,
        ),
        returnsNormally,
      );
      expect(
        () => KakuroGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
    });

    test('Slitherlink APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      expect(() => Slitherlink.solve(size: 0, clues: g1), returnsNormally);
      expect(
        () => Slitherlink.check(
          size: 0,
          clues: g1,
          edges: SlitherlinkEdges.empty(1),
        ),
        returnsNormally,
      );
      expect(
        () => SlitherlinkGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
    });

    test('Tents and Trees APIs never throw on invalid inputs', () {
      final b1 = Grid.filled(1, 1, false);
      expect(
        () => TentsAndTrees.solve(
          size: 0,
          trees: b1,
          rowCounts: const [],
          columnCounts: const [],
        ),
        returnsNormally,
      );
      expect(
        () => TentsAndTrees.check(
          size: 0,
          trees: b1,
          rowCounts: const [],
          columnCounts: const [],
          tents: b1,
        ),
        returnsNormally,
      );
      expect(
        () => TentsAndTreesGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
    });

    test('Nurikabe APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      final b1 = Grid.filled(1, 1, false);
      expect(() => Nurikabe.solve(size: 0, clues: g1), returnsNormally);
      expect(
        () => Nurikabe.check(size: 0, clues: g1, sea: b1),
        returnsNormally,
      );
      expect(
        () => NurikabeGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
    });

    test('Masyu APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      expect(() => Masyu.solve(size: 0, circles: g1), returnsNormally);
      expect(
        () => Masyu.check(size: 0, circles: g1, edges: MasyuEdges.empty(2)),
        returnsNormally,
      );
      expect(() => MasyuGenerator.generate(size: 99, seed: 0), returnsNormally);
    });

    test('Akari APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      final b1 = Grid.filled(1, 1, false);
      expect(() => Akari.solve(size: 0, black: b1, clues: g1), returnsNormally);
      expect(
        () => Akari.check(size: 0, black: b1, clues: g1, lights: b1),
        returnsNormally,
      );
      expect(() => AkariGenerator.generate(size: 99, seed: 0), returnsNormally);
    });

    test('Hitori APIs never throw on invalid inputs', () {
      final g1 = Grid.filled(1, 1, 0);
      final b1 = Grid.filled(1, 1, false);
      expect(() => Hitori.solve(size: 0, numbers: g1), returnsNormally);
      expect(
        () => Hitori.check(size: 0, numbers: g1, shaded: b1),
        returnsNormally,
      );
      expect(
        () => HitoriGenerator.generate(size: 99, seed: 0),
        returnsNormally,
      );
    });
  });
}
