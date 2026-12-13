import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/core/onboarding_coordinator_service.dart';
import 'package:roy_casual_kit/core/storage_service.dart';
import 'package:roy_casual_kit/presentation/widgets/common/coach_mark.dart';
import 'package:roy_casual_kit/presentation/widgets/common/tooltip_bubble.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/viewport_sweep.dart';

late BuildContext _ctx;
final _key = GlobalKey();

/// A screen with a tappable button as the target. [alignment] places it.
Widget _app({
  Alignment alignment = Alignment.center,
  TextDirection dir = TextDirection.ltr,
  bool reduceMotion = false,
  double textScale = 1,
  VoidCallback? onTapTarget,
  Widget? targetOverride,
  bool showTarget = true,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Builder(
    builder: (context) {
      _ctx = context;
      return Scaffold(
        body: Align(
          alignment: alignment,
          child: showTarget
              ? (targetOverride ??
                    GestureDetector(
                      onTap: onTapTarget,
                      child: Container(
                        key: _key,
                        width: 80,
                        height: 40,
                        color: Colors.blue,
                      ),
                    ))
              : const SizedBox(),
        ),
      );
    },
  ),
);

Finder get _bubble => find.byType(TooltipBubble);

Rect _rectOf(WidgetTester t, Finder f) => t.getRect(f);

CoachMarkHandle? _show({
  CoachMarkPlacement placement = CoachMarkPlacement.auto,
  String message = 'Tap here',
  Duration? duration,
  VoidCallback? onDismissed,
}) => CoachMark.show(
  _ctx,
  target: _key,
  message: message,
  placement: placement,
  duration: duration,
  onDismissed: onDismissed,
);

void main() {
  group('validation', () {
    testWidgets('blank message and non-positive duration are ArgumentErrors', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      expect(() => _show(message: '  '), throwsArgumentError);
      expect(() => _show(message: ''), throwsArgumentError);
      expect(() => _show(duration: Duration.zero), throwsArgumentError);
      expect(
        () => _show(duration: const Duration(seconds: -1)),
        throwsArgumentError,
      );
      expect(_bubble, findsNothing);
    });

    testWidgets('showOnce validates id and version', (tester) async {
      await tester.pumpWidget(_app());
      expect(
        () => CoachMark.showOnce(_ctx, id: ' ', target: _key, message: 'x'),
        throwsArgumentError,
      );
      expect(
        () => CoachMark.showOnce(
          _ctx,
          id: 'a',
          target: _key,
          message: 'x',
          version: 0,
        ),
        throwsArgumentError,
      );
    });

    testWidgets('a target that is not mounted shows nothing', (tester) async {
      await tester.pumpWidget(_app(showTarget: false));
      expect(_show(), isNull);
      await tester.pump();
      expect(_bubble, findsNothing);
    });
  });

  group('showing and closing', () {
    testWidgets('shows the message next to the target', (tester) async {
      await tester.pumpWidget(_app());
      expect(_show(), isNotNull);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tap here'), findsOneWidget);
      expect(_bubble, findsOneWidget);
    });

    testWidgets('tapping the bubble closes it and reports once', (
      tester,
    ) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      _show(onDismissed: () => closed++);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Tap here'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing);
      expect(closed, 1);
    });

    testWidgets('a duration closes it by itself', (tester) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      _show(duration: const Duration(seconds: 2), onDismissed: () => closed++);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(_bubble, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing);
      expect(closed, 1);
    });

    testWidgets('without a duration it stays', (tester) async {
      await tester.pumpWidget(_app());
      _show();
      await tester.pump();
      await tester.pump(const Duration(seconds: 30));
      expect(_bubble, findsOneWidget);
      _show();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('handle.dismiss closes it, twice is harmless', (tester) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      final h = _show(onDismissed: () => closed++)!;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      h.dismiss();
      h.dismiss();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing);
      expect(closed, 1);
      h.dismiss();
      expect(closed, 1);
    });

    testWidgets('a pending duration timer is cancelled when it closes early', (
      tester,
    ) async {
      // flutter_test fails a test that ends with a Timer still pending, so
      // ending right after the early close proves the timer was cancelled.
      await tester.pumpWidget(_app());
      final h = _show(duration: const Duration(seconds: 30))!;
      await tester.pump();
      h.dismiss();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing);
    });

    testWidgets(
      'the text has no fallback underline (it sits inside a Material)',
      (tester) async {
        await tester.pumpWidget(_app());
        _show();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final text = tester.widget<Text>(find.text('Tap here'));
        final style = DefaultTextStyle.of(
          tester.element(find.text('Tap here')),
        );
        final decoration = text.style?.decoration ?? style.style.decoration;
        expect(decoration, anyOf(isNull, TextDecoration.none));
        expect(
          find.ancestor(
            of: find.text('Tap here'),
            matching: find.byType(Material),
          ),
          findsWidgets,
        );
      },
    );

    testWidgets('the default colour is the theme purple, a given one is kept', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<TooltipBubble>(_bubble).color, NeonTheme.purple);
      await tester.tap(find.text('Tap here'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      CoachMark.show(
        _ctx,
        target: _key,
        message: 'Tap here',
        color: Colors.orange,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<TooltipBubble>(_bubble).color, Colors.orange);
    });

    testWidgets('the timer does not fire after a manual dismiss', (
      tester,
    ) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      final h = _show(
        duration: const Duration(seconds: 1),
        onDismissed: () => closed++,
      )!;
      await tester.pump();
      h.dismiss();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 3));
      expect(closed, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('does not block the screen underneath', () {
    testWidgets('a tap on the target still reaches it, and closes the hint', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(_app(onTapTarget: () => taps++));
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(_key));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(taps, 1);
      expect(_bubble, findsNothing);
    });

    testWidgets('a tap anywhere else reaches the app and closes the hint', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              _ctx = context;
              return Scaffold(
                body: Stack(
                  children: [
                    Positioned(
                      left: 300,
                      top: 400,
                      child: GestureDetector(
                        onTap: () => taps++,
                        child: Container(
                          width: 60,
                          height: 60,
                          color: Colors.red,
                        ),
                      ),
                    ),
                    Center(child: SizedBox(key: _key, width: 80, height: 40)),
                  ],
                ),
              );
            },
          ),
        ),
      );
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(const Offset(330, 430));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(taps, 1, reason: 'the hint must not swallow the tap');
      expect(_bubble, findsNothing);
    });

    testWidgets('scrolling underneath is not blocked either', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              _ctx = context;
              return Scaffold(
                body: ListView(
                  controller: controller,
                  children: [
                    SizedBox(key: _key, height: 50),
                    for (var i = 0; i < 40; i++)
                      SizedBox(height: 60, child: Text('row $i')),
                  ],
                ),
              );
            },
          ),
        ),
      );
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.drag(find.text('row 5'), const Offset(0, -200));
      await tester.pump();
      expect(controller.offset, greaterThan(100));
    });
  });

  group('placement', () {
    testWidgets('auto goes below when the target is near the top', (
      tester,
    ) async {
      await tester.pumpWidget(_app(alignment: Alignment.topCenter));
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        _rectOf(tester, _bubble).top,
        greaterThan(_rectOf(tester, find.byKey(_key)).bottom - 1),
      );
    });

    testWidgets('auto goes above when the target is near the bottom', (
      tester,
    ) async {
      await tester.pumpWidget(_app(alignment: Alignment.bottomCenter));
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        _rectOf(tester, _bubble).bottom,
        lessThan(_rectOf(tester, find.byKey(_key)).top + 1),
      );
    });

    testWidgets('explicit above and below are honoured', (tester) async {
      await tester.pumpWidget(_app());
      final target = _rectOf(tester, find.byKey(_key));
      _show(placement: CoachMarkPlacement.above);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_rectOf(tester, _bubble).bottom, lessThan(target.top + 1));
      await tester.tap(find.text('Tap here'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      _show(placement: CoachMarkPlacement.below);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_rectOf(tester, _bubble).top, greaterThan(target.bottom - 1));
    });

    testWidgets('the arrow points down when above and up when below', (
      tester,
    ) async {
      await tester.pumpWidget(_app());
      _show(placement: CoachMarkPlacement.above);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<TooltipBubble>(_bubble).direction,
        TooltipPointerDirection.down,
      );
      await tester.tap(find.text('Tap here'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      _show(placement: CoachMarkPlacement.below);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<TooltipBubble>(_bubble).direction,
        TooltipPointerDirection.up,
      );
    });

    testWidgets('stays inside the screen when the target is at an edge', (
      tester,
    ) async {
      for (final a in [Alignment.centerLeft, Alignment.centerRight]) {
        await tester.pumpWidget(_app(alignment: a));
        _show();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
        final b = _rectOf(tester, _bubble);
        // Kept a small margin (8) away from the screen edge, not just inside.
        expect(b.left, greaterThanOrEqualTo(8), reason: '$a');
        expect(b.right, lessThanOrEqualTo(screen.width - 8), reason: '$a');
        await tester.tap(find.text('Tap here'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }
    });

    testWidgets(
      'the arrow stays aimed at the target when the bubble is shifted',
      (tester) async {
        await tester.pumpWidget(_app(alignment: Alignment.centerLeft));
        _show();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Target centre is near the left edge, so the nub sits left of centre.
        expect(tester.widget<TooltipBubble>(_bubble).nubAlign, lessThan(0.5));
        await tester.pumpWidget(_app(alignment: Alignment.centerRight));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets('RTL mirrors the arrow position (reading-relative nubAlign)', (
      tester,
    ) async {
      double nub(TextDirection d) {
        return tester.widget<TooltipBubble>(_bubble).nubAlign;
      }

      await tester.pumpWidget(_app(alignment: Alignment.centerLeft));
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final ltr = nub(TextDirection.ltr);
      await tester.tap(find.text('Tap here'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(
        _app(alignment: Alignment.centerLeft, dir: TextDirection.rtl),
      );
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final rtl = nub(TextDirection.rtl);
      expect(ltr, lessThan(0.5));
      expect(
        rtl,
        greaterThan(0.5),
        reason: 'physical left = reading end in RTL',
      );
    });
  });

  group('following the target', () {
    testWidgets('the bubble moves when the target moves', (tester) async {
      await tester.pumpWidget(_app(alignment: Alignment.centerLeft));
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final before = _rectOf(tester, _bubble).center.dx;
      await tester.pumpWidget(_app(alignment: Alignment.centerRight));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(_rectOf(tester, _bubble).center.dx, greaterThan(before + 100));
    });

    testWidgets('the hint closes when the target is removed', (tester) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      _show(onDismissed: () => closed++);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(_app(showTarget: false));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing);
      expect(closed, 1);
    });

    testWidgets('an idle hint does not ask for extra frames', (tester) async {
      await tester.pumpWidget(_app());
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets(
      'while the target is just off screen the hint hides, then returns',
      (tester) async {
        var closed = 0;
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                _ctx = context;
                return Scaffold(
                  body: ListView(
                    controller: controller,
                    children: [
                      SizedBox(key: _key, height: 50),
                      for (var i = 0; i < 40; i++)
                        SizedBox(height: 60, child: Text('row $i')),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        _show(onDismissed: () => closed++);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(_bubble, findsOneWidget);
        // Target now sits just above the screen but is still built (cache area).
        controller.jumpTo(120);
        await tester.pump();
        await tester.pump();
        expect(find.byKey(_key, skipOffstage: false), findsOneWidget);
        expect(_bubble, findsNothing, reason: 'hidden, not left floating');
        expect(closed, 0, reason: 'hidden is not dismissed');
        controller.jumpTo(0);
        await tester.pump();
        await tester.pump();
        expect(_bubble, findsOneWidget);
      },
    );

    testWidgets('the hint closes when the target is scrolled far off screen', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              _ctx = context;
              return Scaffold(
                body: ListView(
                  controller: controller,
                  children: [
                    SizedBox(key: _key, height: 50),
                    for (var i = 0; i < 40; i++)
                      SizedBox(height: 60, child: Text('row $i')),
                  ],
                ),
              );
            },
          ),
        ),
      );
      _show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_bubble, findsOneWidget);
      controller.jumpTo(2000);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_bubble, findsNothing, reason: 'target is above the screen');
    });
  });

  group('motion and semantics', () {
    testWidgets('reduced motion shows it at full opacity at once', (
      tester,
    ) async {
      await tester.pumpWidget(_app(reduceMotion: true));
      _show();
      await tester.pump();
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: _bubble, matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, 1.0);
    });

    testWidgets('the message is one live-region node with a tap action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      _show(message: 'Tap here');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.bySemanticsLabel('Tap here'), findsOneWidget);
      final node = tester.getSemantics(find.bySemanticsLabel('Tap here'));
      // ignore: deprecated_member_use
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      final live = node
          .getSemanticsData()
          // ignore: deprecated_member_use
          .hasFlag(SemanticsFlag.isLiveRegion);
      expect(live, isTrue);
      handle.dispose();
    });
  });

  group('teardown', () {
    testWidgets('removing the whole app with a hint showing is quiet', (
      tester,
    ) async {
      var closed = 0;
      await tester.pumpWidget(_app());
      _show(duration: const Duration(seconds: 5), onDismissed: () => closed++);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      expect(tester.takeException(), isNull);
      expect(closed, 1);
    });
  });

  group('showOnce', () {
    late StorageService storage;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = StorageService(await SharedPreferences.getInstance());
      Get.put(storage, permanent: true);
    });
    tearDown(Get.reset);

    testWidgets('without the service it shows every time', (tester) async {
      await tester.pumpWidget(_app());
      for (var i = 0; i < 2; i++) {
        final h = CoachMark.showOnce(
          _ctx,
          id: 'tip',
          target: _key,
          message: 'Tap here',
        );
        expect(h, isNotNull, reason: 'run $i');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        h!.dismiss();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }
    });

    testWidgets('with the service it shows once and remembers on close', (
      tester,
    ) async {
      final service = OnboardingCoordinatorService();
      Get.put(service);
      await tester.pumpWidget(_app());
      final h = CoachMark.showOnce(
        _ctx,
        id: 'tip',
        target: _key,
        message: 'Tap here',
      );
      expect(h, isNotNull);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        service.isFlowSeen('coach_mark:tip'),
        isFalse,
        reason: 'not seen until it closes',
      );
      h!.dismiss();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(service.isFlowSeen('coach_mark:tip'), isTrue);
      expect(
        CoachMark.showOnce(_ctx, id: 'tip', target: _key, message: 'Tap here'),
        isNull,
      );
      await tester.pump();
      expect(_bubble, findsNothing);
    });

    testWidgets('a different id is independent', (tester) async {
      final service = OnboardingCoordinatorService();
      Get.put(service);
      service.markFlowSeen('coach_mark:a');
      await tester.pumpWidget(_app());
      expect(
        CoachMark.showOnce(_ctx, id: 'a', target: _key, message: 'x'),
        isNull,
      );
      final h = CoachMark.showOnce(_ctx, id: 'b', target: _key, message: 'x');
      expect(h, isNotNull);
      await tester.pump();
      h!.dismiss();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('a higher version shows again', (tester) async {
      final service = OnboardingCoordinatorService();
      Get.put(service);
      service.markFlowSeen('coach_mark:tip');
      await tester.pumpWidget(_app());
      expect(
        CoachMark.showOnce(_ctx, id: 'tip', target: _key, message: 'x'),
        isNull,
      );
      final h = CoachMark.showOnce(
        _ctx,
        id: 'tip',
        version: 2,
        target: _key,
        message: 'x',
      );
      expect(h, isNotNull);
      await tester.pump();
      h!.dismiss();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(service.isFlowSeen('coach_mark:tip', version: 2), isTrue);
    });

    testWidgets('an unmounted target is not marked seen', (tester) async {
      final service = OnboardingCoordinatorService();
      Get.put(service);
      await tester.pumpWidget(_app(showTarget: false));
      expect(
        CoachMark.showOnce(_ctx, id: 'tip', target: _key, message: 'x'),
        isNull,
      );
      expect(service.isFlowSeen('coach_mark:tip'), isFalse);
    });

    testWidgets('the caller callback still runs', (tester) async {
      var called = 0;
      await tester.pumpWidget(_app());
      final h = CoachMark.showOnce(
        _ctx,
        id: 'cb',
        target: _key,
        message: 'x',
        onDismissed: () => called++,
      )!;
      await tester.pump();
      h.dismiss();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(called, 1);
    });
  });

  group('layout', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => Builder(
            builder: (context) {
              _ctx = context;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_key.currentContext != null) {
                  CoachMark.show(
                    context,
                    target: _key,
                    message: 'Tap here to start the next round',
                  );
                }
              });
              return Center(child: SizedBox(key: _key, width: 80, height: 40));
            },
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
