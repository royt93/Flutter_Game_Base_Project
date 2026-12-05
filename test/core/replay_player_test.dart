import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/game_time_controller.dart';
import 'package:roy_casual_kit/core/replay_player.dart';
import 'package:roy_casual_kit/core/replay_recorder.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';

ReplayEvent _e(int ms, String id) =>
    ReplayEvent(offsetMs: ms, type: 'tap', payload: {'id': id});

ReplayPlayer _load(List<ReplayEvent> events) {
  final r = ReplayPlayer.load(
    ReplayCapsule(seed: 1, appVersion: '1.0.0', events: events),
  );
  return (r as SdkSuccess<ReplayPlayer>).value;
}

List<String> _ids(SdkResult<List<ReplayEvent>> r) => [
  for (final e in (r as SdkSuccess<List<ReplayEvent>>).value)
    e.payload['id'] as String,
];

void main() {
  group('advance', () {
    test('returns events as they fall due, in order, once each', () {
      final p = _load([_e(0, 'a'), _e(100, 'b'), _e(250, 'c')]);
      expect(_ids(p.advance(0)), ['a'], reason: 'offset 0 is due at start');
      expect(_ids(p.advance(0.05)), isEmpty);
      expect(_ids(p.advance(0.06)), ['b']);
      expect(_ids(p.advance(0.1)), isEmpty);
      expect(_ids(p.advance(0.1)), ['c']);
      expect(p.isFinished, isTrue);
      expect(_ids(p.advance(5)), isEmpty);
    });

    test(
      'one large step returns every event it passes, none skipped or twice',
      () {
        final p = _load([for (var i = 0; i < 50; i++) _e(i * 10, 'e$i')]);
        final first = _ids(p.advance(1));
        expect(first, [for (var i = 0; i < 50; i++) 'e$i']);
        expect(_ids(p.advance(1)), isEmpty);
      },
    );

    test('equal offsets keep the recorded order', () {
      final p = _load([_e(100, 'x'), _e(100, 'y'), _e(100, 'z'), _e(50, 'w')]);
      expect(_ids(p.advance(1)), ['w', 'x', 'y', 'z']);
    });

    test(
      'many equal offsets keep recorded order (sort is not stable alone)',
      () {
        // Dart's List.sort is an unstable introsort above ~32 items, so a large
        // block of equal offsets proves the explicit index tie-break.
        final events = [for (var i = 0; i < 400; i++) _e(100, 'e$i')];
        final p = _load(events);
        expect(_ids(p.advance(1)), [for (var i = 0; i < 400; i++) 'e$i']);
      },
    );

    test('an event exactly on the boundary is returned, one after is not', () {
      final p = _load([_e(100, 'a'), _e(101, 'b')]);
      expect(_ids(p.advance(0.1)), ['a'], reason: 'offset 100 at 100ms');
      expect(_ids(p.advance(0.001)), ['b']);
    });

    test('unsorted input is played in time order', () {
      final p = _load([_e(300, 'c'), _e(100, 'a'), _e(200, 'b')]);
      expect(_ids(p.advance(1)), ['a', 'b', 'c']);
    });

    test('rejects negative, NaN and infinite dt and keeps the position', () {
      final p = _load([_e(100, 'a')]);
      for (final bad in [-0.1, double.nan, double.infinity]) {
        final r = p.advance(bad);
        expect(r, isA<SdkFailure<List<ReplayEvent>>>());
        expect((r as SdkFailure).kind, SdkErrorKind.validation);
      }
      expect(p.positionMs, 0);
      expect(_ids(p.advance(0.2)), ['a']);
    });

    test('an empty capsule is finished and returns nothing', () {
      final p = _load(const []);
      expect(p.isFinished, isTrue);
      expect(p.durationMs, 0);
      expect(_ids(p.advance(10)), isEmpty);
    });
  });

  group('pause / resume', () {
    test('paused time is not counted and nothing is returned', () {
      final p = _load([_e(100, 'a')]);
      p.pause();
      expect(p.isPaused, isTrue);
      expect(_ids(p.advance(10)), isEmpty);
      expect(p.positionMs, 0);
      p.resume();
      expect(_ids(p.advance(0.1)), ['a']);
    });
  });

  group('speed', () {
    test('double speed reaches events in half the time', () {
      final p = _load([_e(1000, 'a')]);
      expect(p.setSpeed(2), isA<SdkSuccess<double>>());
      expect(_ids(p.advance(0.4)), isEmpty);
      expect(_ids(p.advance(0.1)), ['a']);
    });

    test('half speed needs twice the time', () {
      final p = _load([_e(1000, 'a')]);
      p.setSpeed(0.5);
      expect(_ids(p.advance(1.9)), isEmpty);
      expect(_ids(p.advance(0.1)), ['a']);
    });

    test('rejects 0, negative, NaN and infinity and keeps the old speed', () {
      final p = _load([_e(1000, 'a')]);
      p.setSpeed(2);
      for (final bad in [0.0, -1.0, double.nan, double.infinity]) {
        expect(p.setSpeed(bad), isA<SdkFailure<double>>());
      }
      expect(p.speed, 2);
    });

    test('follows GameClock.scale semantics (same validation)', () {
      final clock = GameClock();
      final p = _load([_e(0, 'a')]);
      for (final v in [0.0, -1.0, double.nan, double.infinity, 0.25, 3.0]) {
        expect(
          p.setSpeed(v).runtimeType.toString().startsWith('SdkSuccess'),
          clock.setScale(v).runtimeType.toString().startsWith('SdkSuccess'),
          reason: 'speed $v accepted the same way as the clock scale',
        );
      }
    });
  });

  group('seek', () {
    test('returns everything up to the target from the start', () {
      final p = _load([_e(0, 'a'), _e(100, 'b'), _e(200, 'c'), _e(300, 'd')]);
      p.advance(1);
      expect(_ids(p.seek(200)), ['a', 'b', 'c'], reason: 'inclusive');
      expect(p.positionMs, 200);
      expect(_ids(p.advance(0.1)), ['d']);
    });

    test('seeking back replays from the start', () {
      final p = _load([_e(100, 'a'), _e(200, 'b')]);
      p.advance(1);
      expect(_ids(p.seek(100)), ['a']);
      expect(p.isFinished, isFalse);
    });

    test('seek 0 returns only events at offset 0', () {
      final p = _load([_e(0, 'a'), _e(1, 'b')]);
      expect(_ids(p.seek(0)), ['a']);
    });

    test('seeking past the end returns all and finishes', () {
      final p = _load([_e(100, 'a'), _e(200, 'b')]);
      expect(_ids(p.seek(99999)), ['a', 'b']);
      expect(p.isFinished, isTrue);
    });

    test('negative offset is rejected and changes nothing', () {
      final p = _load([_e(100, 'a')]);
      p.advance(1);
      expect(p.seek(-1), isA<SdkFailure<List<ReplayEvent>>>());
      expect(p.isFinished, isTrue);
    });

    test('reset rewinds without returning events', () {
      final p = _load([_e(0, 'a')]);
      p.advance(1);
      p.reset();
      expect(p.isFinished, isFalse);
      expect(p.positionMs, 0);
      expect(_ids(p.advance(0)), ['a']);
    });
  });

  group('loading', () {
    test('a negative event offset fails validation, does not throw', () {
      final r = ReplayPlayer.load(
        ReplayCapsule(seed: 1, appVersion: '1', events: [_e(-5, 'a')]),
      );
      expect(r, isA<SdkFailure<ReplayPlayer>>());
      expect((r as SdkFailure).kind, SdkErrorKind.validation);
    });

    test('a signed capsule loads; a tampered or wrong-secret one does not', () {
      final capsule = ReplayCapsule(
        seed: 7,
        appVersion: '1.0.0',
        events: [_e(10, 'a')],
      );
      final signed = capsule.exportSigned('secret');
      expect(ReplayPlayer.loadSigned(signed, 'secret'), isA<SdkSuccess>());
      expect(ReplayPlayer.loadSigned(signed, 'other'), isA<SdkFailure>());
      final tampered = {...signed, 'seed': 8};
      expect(ReplayPlayer.loadSigned(tampered, 'secret'), isA<SdkFailure>());
      expect(
        ReplayPlayer.loadSigned(signed, ''),
        isA<SdkFailure>(),
        reason: 'empty secret must not throw',
      );
      expect(ReplayPlayer.loadSigned(const {}, 'secret'), isA<SdkFailure>());
    });
  });

  test('works with events produced by a real ReplayRecorder', () async {
    final rec = ReplayRecorder(capacity: 10);
    rec.start(seed: 3);
    rec.record('tap', {'id': 'one'});
    rec.record('tap', {'id': 'two'});
    rec.stop();
    final p = _load(rec.buildCapsule(appVersion: '1').events);
    expect(_ids(p.advance(60)), ['one', 'two']);
  });
}
