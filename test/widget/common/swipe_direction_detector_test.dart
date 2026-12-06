import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/swipe_classifier.dart';
import 'package:roy_casual_kit/presentation/widgets/common/swipe_direction_detector.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(Widget child, {TextDirection dir = TextDirection.ltr}) =>
    MaterialApp(
      builder: (context, c) => Directionality(textDirection: dir, child: c!),
      home: Scaffold(body: Center(child: child)),
    );

final _area = find.byKey(const ValueKey('area'));

Widget _detector(
  List<SwipeDirection> log, {
  double minDistance = 24,
  double minVelocity = 0,
  bool enabled = true,
  Widget? child,
}) => SwipeDirectionDetector(
  onSwipe: log.add,
  minDistance: minDistance,
  minVelocity: minVelocity,
  enabled: enabled,
  child:
      child ?? const SizedBox(key: ValueKey('area'), width: 300, height: 300),
);

Future<void> _swipe(
  WidgetTester tester,
  Offset by, {
  Duration over = const Duration(milliseconds: 100),
}) async {
  final g = await tester.startGesture(tester.getCenter(_area));
  await g.moveBy(by, timeStamp: over);
  await g.up(timeStamp: over);
  await tester.pump();
}

void main() {
  group('constructor validation', () {
    test('bad minDistance or minVelocity throw', () {
      for (final bad in [0.0, -1.0, double.nan]) {
        expect(
          () => SwipeDirectionDetector(
            onSwipe: (_) {},
            minDistance: bad,
            child: const SizedBox(),
          ),
          throwsArgumentError,
        );
      }
      expect(
        () => SwipeDirectionDetector(
          onSwipe: (_) {},
          minVelocity: -1,
          child: const SizedBox(),
        ),
        throwsArgumentError,
      );
    });
  });

  group('directions', () {
    for (final c in {
      'right': (const Offset(120, 0), SwipeDirection.right),
      'left': (const Offset(-120, 0), SwipeDirection.left),
      'down': (const Offset(0, 120), SwipeDirection.down),
      'up': (const Offset(0, -120), SwipeDirection.up),
    }.entries) {
      testWidgets('swipe ${c.key}', (tester) async {
        final log = <SwipeDirection>[];
        await tester.pumpWidget(_wrap(_detector(log)));
        await _swipe(tester, c.value.$1);
        expect(log, [c.value.$2]);
      });
    }

    testWidgets('a diagonal goes to the longer axis', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      await _swipe(tester, const Offset(100, 40));
      await _swipe(tester, const Offset(-30, -110));
      expect(log, [SwipeDirection.right, SwipeDirection.up]);
    });

    testWidgets('left stays left in a right-to-left layout', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log), dir: TextDirection.rtl));
      await _swipe(tester, const Offset(-120, 0));
      await _swipe(tester, const Offset(120, 0));
      expect(log, [SwipeDirection.left, SwipeDirection.right]);
    });
  });

  group('thresholds', () {
    testWidgets('too short is ignored', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      await _swipe(tester, const Offset(10, 0));
      expect(log, isEmpty);
    });

    testWidgets('too slow is ignored when minVelocity is set', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log, minVelocity: 500)));
      await _swipe(
        tester,
        const Offset(100, 0),
        over: const Duration(seconds: 1),
      );
      expect(log, isEmpty);
      await _swipe(
        tester,
        const Offset(100, 0),
        over: const Duration(milliseconds: 50),
      );
      expect(log, [SwipeDirection.right]);
    });

    testWidgets('a tap is not a swipe', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      await tester.tap(_area);
      await tester.pump();
      expect(log, isEmpty);
    });
  });

  group('one call per touch, at the lift', () {
    testWidgets('nothing is reported while the finger is still down', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(log, isEmpty);
      await g.up();
      await tester.pump();
      expect(log, [SwipeDirection.right]);
    });

    testWidgets('a finger that wandered and came back is not a swipe', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await g.moveBy(const Offset(-200, 0));
      await g.up();
      await tester.pump();
      expect(log, isEmpty, reason: 'start and end are the same point');
    });

    testWidgets('a cancelled touch gives no call', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await g.cancel();
      await tester.pump();
      expect(log, isEmpty);
      await _swipe(tester, const Offset(0, 120));
      expect(log, [SwipeDirection.down], reason: 'the next touch works');
    });
  });

  group('multi-touch', () {
    testWidgets('a second finger cancels the swipe (a pinch is not a swipe)', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final a = await tester.startGesture(tester.getCenter(_area));
      final b = await tester.startGesture(
        tester.getCenter(_area) + const Offset(40, 0),
      );
      await a.moveBy(const Offset(-150, 0));
      await b.moveBy(const Offset(150, 0));
      await a.up();
      await b.up();
      await tester.pump();
      expect(log, isEmpty);
    });

    testWidgets('after a pinch, a clean swipe is reported again', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final a = await tester.startGesture(tester.getCenter(_area));
      final b = await tester.startGesture(
        tester.getCenter(_area) + const Offset(40, 0),
      );
      await a.moveBy(const Offset(-150, 0));
      await a.up();
      await b.up();
      await tester.pump();
      await _swipe(tester, const Offset(0, -120));
      expect(log, [SwipeDirection.up]);
    });
  });

  group('does not take over its child', () {
    testWidgets('a button inside still taps and a swipe over it is reported', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          _detector(
            log,
            child: SizedBox(
              key: const ValueKey('area'),
              width: 300,
              height: 300,
              child: Center(
                child: ElevatedButton(
                  onPressed: () => taps++,
                  child: const Text('tap me'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('tap me'));
      await tester.pump();
      expect(taps, 1);
      expect(log, isEmpty);
      await _swipe(tester, const Offset(0, 120));
      expect(log, [SwipeDirection.down]);
    });

    testWidgets('a list inside still scrolls while the swipe is reported', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _wrap(
          _detector(
            log,
            child: SizedBox(
              key: const ValueKey('area'),
              width: 300,
              height: 300,
              child: ListView(
                controller: controller,
                children: [
                  for (var i = 0; i < 40; i++)
                    SizedBox(height: 50, child: Text('row $i')),
                ],
              ),
            ),
          ),
        ),
      );
      await _swipe(tester, const Offset(0, -150));
      expect(controller.offset, greaterThan(0), reason: 'the list scrolled');
      expect(log, [SwipeDirection.up], reason: 'and the swipe was reported');
    });
  });

  group('enabled', () {
    testWidgets('enabled false reports nothing; turning it on works', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log, enabled: false)));
      await _swipe(tester, const Offset(120, 0));
      expect(log, isEmpty);
      await tester.pumpWidget(_wrap(_detector(log)));
      await _swipe(tester, const Offset(120, 0));
      expect(log, [SwipeDirection.right]);
    });

    testWidgets('disabling mid-swipe drops it', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await tester.pumpWidget(_wrap(_detector(log, enabled: false)));
      await g.up();
      await tester.pump();
      expect(log, isEmpty);
    });
  });

  group('timing and enabled edge cases', () {
    testWidgets('the speed uses the time since THIS touch started', (
      tester,
    ) async {
      // flutter_test's own gestures always start at time 0, which cannot tell
      // "time since the touch began" from "time since zero", so send raw
      // pointer events whose clock starts well after zero.
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log, minVelocity: 500)));
      final center = tester.getCenter(_area);

      Future<void> touch(Duration start, Duration lift) async {
        final binding = TestWidgetsFlutterBinding.instance;
        binding.handlePointerEvent(
          PointerDownEvent(pointer: 7, position: center, timeStamp: start),
        );
        binding.handlePointerEvent(
          PointerUpEvent(
            pointer: 7,
            position: center + const Offset(100, 0),
            timeStamp: lift,
          ),
        );
        await tester.pump();
      }

      // 100px in 50ms = 2000 px/s, but it starts at t = 10s.
      await touch(
        const Duration(seconds: 10),
        const Duration(seconds: 10, milliseconds: 50),
      );
      expect(log, [
        SwipeDirection.right,
      ], reason: 'fast, measured from its own start');
      // 100px in 2s = 50 px/s is too slow even though it ends at t = 20s.
      await touch(const Duration(seconds: 18), const Duration(seconds: 20));
      expect(log.length, 1, reason: 'slow touch is rejected');
    });

    testWidgets('a swipe that began enabled is dropped if the lift happens '
        'while disabled', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await tester.pumpWidget(_wrap(_detector(log, enabled: false)));
      await g.up();
      await tester.pump();
      expect(log, isEmpty);
    });

    testWidgets('disabled for the whole touch reports nothing and leaves no '
        'half-started swipe behind', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log, enabled: false)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      // Enabled while the finger is still down: this touch started disabled,
      // so it must not turn into a swipe at the lift.
      await tester.pumpWidget(_wrap(_detector(log)));
      await g.up();
      await tester.pump();
      expect(log, isEmpty);
    });

    testWidgets('disabled then re-enabled mid-touch does not report', (
      tester,
    ) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(200, 0));
      await tester.pumpWidget(_wrap(_detector(log, enabled: false)));
      await tester.pumpWidget(_wrap(_detector(log)));
      await g.up();
      await tester.pump();
      expect(log, isEmpty, reason: 'the disabled moment dropped this swipe');
    });

    testWidgets('behavior: translucent lets the widget behind see the touch, '
        'opaque hides it', (tester) async {
      var behindDowns = 0;
      Widget stack(HitTestBehavior b) => _wrap(
        Stack(
          children: [
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => behindDowns++,
              child: const SizedBox(width: 300, height: 300),
            ),
            SwipeDirectionDetector(
              onSwipe: (_) {},
              behavior: b,
              child: const SizedBox(
                key: ValueKey('front'),
                width: 300,
                height: 300,
              ),
            ),
          ],
        ),
      );
      await tester.pumpWidget(stack(HitTestBehavior.translucent));
      var g = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('front'))),
      );
      await g.up();
      expect(behindDowns, 1, reason: 'translucent passes the touch behind');
      await tester.pumpWidget(stack(HitTestBehavior.opaque));
      g = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('front'))),
      );
      await g.up();
      expect(behindDowns, 1, reason: 'opaque swallows it');
    });
  });

  group('layout', () {
    testWidgets('disposing mid-swipe leaves no error', (tester) async {
      final log = <SwipeDirection>[];
      await tester.pumpWidget(_wrap(_detector(log)));
      final g = await tester.startGesture(tester.getCenter(_area));
      await g.moveBy(const Offset(100, 0));
      await tester.pumpWidget(const SizedBox());
      await g.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(log, isEmpty);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => SwipeDirectionDetector(
            onSwipe: (_) {},
            child: const Center(child: Text('Swipe me in any direction')),
          ),
          viewports: const [
            ViewportCase('320x480', Size(320, 480)),
            ViewportCase('568x320-landscape', Size(568, 320)),
            ViewportCase('640x320-landscape', Size(640, 320)),
          ],
          textScale: scale,
        );
      });
    }
  });
}
