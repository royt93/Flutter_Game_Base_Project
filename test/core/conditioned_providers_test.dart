import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/conditioned_providers.dart';
import 'package:roy_casual_kit/core/offline_outbox_service.dart';

void main() {
  group('NetworkScript', () {
    test(
      'an empty script always succeeds and still counts the calls',
      () async {
        final script = NetworkScript();
        await script.apply('a');
        await script.apply('b');
        expect(script.calls, 2);
      },
    );

    test(
      'steps are used once each, in order, then it goes back to ok',
      () async {
        final script = NetworkScript([NetStep.fail, NetStep.ok, NetStep.fail]);
        await expectLater(script.apply('1'), throwsA(isA<TransportError>()));
        await script.apply('2');
        await expectLater(script.apply('3'), throwsA(isA<TransportError>()));
        await script.apply('4');
        await script.apply('5');
        expect(script.calls, 5);
      },
    );

    test('a failed call is still a call', () async {
      final script = NetworkScript([NetStep.fail]);
      await expectLater(script.apply('x'), throwsA(isA<TransportError>()));
      expect(script.calls, 1);
    });

    test('the error names what failed', () async {
      final script = NetworkScript([NetStep.fail]);
      await expectLater(
        script.apply('download'),
        throwsA(
          isA<TransportError>().having(
            (e) => e.toString(),
            'text',
            allOf(contains('download'), contains('TransportError')),
          ),
        ),
      );
    });

    test('hang never completes', () async {
      final script = NetworkScript([NetStep.hang]);
      var done = false;
      unawaited(script.apply('x').then((_) => done = true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(done, isFalse);
    });

    test(
      'slow parks until released, and release frees the OLDEST call first',
      () async {
        final script = NetworkScript([NetStep.slow, NetStep.slow]);
        final order = <String>[];
        final first = script.apply('first').then((_) => order.add('first'));
        final second = script.apply('second').then((_) => order.add('second'));
        await Future<void>.delayed(Duration.zero);
        expect(script.parked.length, 2);
        script.release();
        await first;
        expect(order, ['first'], reason: 'the second is still parked');
        expect(script.parked.length, 1);
        script.release();
        await second;
        expect(order, ['first', 'second']);
      },
    );

    test('release with nothing parked is a StateError, not a silent no-op', () {
      expect(NetworkScript().release, throwsStateError);
    });
  });

  group('ConditionedCloudSaveProvider', () {
    test(
      'upload stores a copy: later changes to the caller map do not leak in',
      () async {
        final cloud = ConditionedCloudSaveProvider();
        final data = <String, Object?>{'coins': 1};
        await cloud.upload(data);
        data['coins'] = 999;
        expect(cloud.remote, {'coins': 1});
        expect(cloud.uploaded.single, {'coins': 1});
      },
    );

    test('download returns what the server holds', () async {
      final cloud = ConditionedCloudSaveProvider(remote: {'a': 1});
      expect(await cloud.download(), {'a': 1});
    });

    test('download of an empty server is null', () async {
      expect(await ConditionedCloudSaveProvider().download(), isNull);
    });

    test(
      'a failed upload leaves the server untouched and records nothing',
      () async {
        final cloud = ConditionedCloudSaveProvider(
          upload: NetworkScript([NetStep.fail]),
          remote: {'v': 1},
        );
        await expectLater(
          cloud.upload({'v': 2}),
          throwsA(isA<TransportError>()),
        );
        expect(cloud.remote, {'v': 1});
        expect(cloud.uploaded, isEmpty);
      },
    );

    test('uploads are recorded in arrival order', () async {
      final cloud = ConditionedCloudSaveProvider();
      await cloud.upload({'n': 1});
      await cloud.upload({'n': 2});
      expect(cloud.uploaded, [
        {'n': 1},
        {'n': 2},
      ]);
      expect(cloud.remote, {'n': 2});
    });

    test('upload and download follow separate scripts', () async {
      final cloud = ConditionedCloudSaveProvider(
        download: NetworkScript([NetStep.fail]),
      );
      await cloud.upload({'ok': true});
      await expectLater(cloud.download(), throwsA(isA<TransportError>()));
      expect(await cloud.download(), {'ok': true});
    });

    test('signIn always succeeds', () async {
      await ConditionedCloudSaveProvider().signIn();
    });
  });

  group('ConditionedOutboxUploader', () {
    test('an acked key is recorded, and an ack is returned', () async {
      final uploader = ConditionedOutboxUploader();
      final outcome = await uploader.call({'x': 1}, 'key-1');
      expect(outcome, isA<SyncAck>());
      expect(uploader.acked, ['key-1']);
    });

    test('a failed upload is never recorded as acked', () async {
      final uploader = ConditionedOutboxUploader(NetworkScript([NetStep.fail]));
      await expectLater(
        uploader.call({'x': 1}, 'key-1'),
        throwsA(isA<TransportError>()),
      );
      expect(uploader.acked, isEmpty);
      await uploader.call({'x': 1}, 'key-1');
      expect(uploader.acked, ['key-1']);
    });
  });
}
