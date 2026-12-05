import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/onboarding_coordinator_service.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_button.dart';
import 'package:roy_casual_kit/presentation/widgets/common/onboarding_carousel.dart';
import 'package:roy_casual_kit/presentation/widgets/common/paginated_dots_indicator.dart';

import '../../support/owned_storage.dart';
import '../../support/viewport_sweep.dart';

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  bool reducedMotion = false,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(body: child),
);

List<Widget> _pages(int n) => [
  for (var i = 0; i < n; i++) Text('Page content $i'),
];

OnboardingCarousel _carousel(
  int n, {
  VoidCallback? onFinished,
  VoidCallback? onSkipped,
  ValueChanged<int>? onPageChanged,
  int initialPage = 0,
}) => OnboardingCarousel(
  pages: _pages(n),
  onFinished: onFinished ?? () {},
  onSkipped: onSkipped,
  onPageChanged: onPageChanged,
  initialPage: initialPage,
);

final _skip = find.byKey(const ValueKey('onboardingSkip'));
final _next = find.byKey(const ValueKey('onboardingNext'));

/// The primary button's label (CommonButton paints text twice, stroke + fill).
String _nextLabel(WidgetTester tester) =>
    tester.widget<CommonButton>(_next).label!;

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('constructor validation', () {
    test('pages must be 1 to 6', () {
      for (final n in [0, 7, 12]) {
        expect(() => _carousel(n), throwsArgumentError, reason: '$n pages');
      }
      for (final n in [1, 3, 6]) {
        expect(() => _carousel(n), returnsNormally);
      }
    });
    test('initialPage must be inside the list', () {
      expect(() => _carousel(3, initialPage: -1), throwsArgumentError);
      expect(() => _carousel(3, initialPage: 3), throwsArgumentError);
      expect(() => _carousel(3, initialPage: 2), returnsNormally);
    });
  });

  group('navigation', () {
    testWidgets('Next moves one page; the last page offers Done', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(_wrap(_carousel(3, onPageChanged: changes.add)));
      expect(find.text('Page content 0'), findsOneWidget);
      expect(_nextLabel(tester), 'Next');
      await tester.tap(_next);
      await _settle(tester);
      expect(find.text('Page content 1'), findsOneWidget);
      await tester.tap(_next);
      await _settle(tester);
      expect(find.text('Page content 2'), findsOneWidget);
      expect(_nextLabel(tester), 'Done');
      expect(changes, [1, 2]);
    });

    testWidgets('swiping changes the page and the dots follow', (tester) async {
      await tester.pumpWidget(_wrap(_carousel(3)));
      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await _settle(tester);
      expect(find.text('Page content 1'), findsOneWidget);
      final dots = tester.widget<PaginatedDotsIndicator>(
        find.byType(PaginatedDotsIndicator),
      );
      expect(dots.currentIndex, 1);
      expect(dots.count, 3);
    });

    testWidgets('initialPage opens on that page', (tester) async {
      await tester.pumpWidget(_wrap(_carousel(4, initialPage: 2)));
      expect(find.text('Page content 2'), findsOneWidget);
    });

    testWidgets('a single page shows Done at once and no Skip', (tester) async {
      var finished = 0;
      await tester.pumpWidget(
        _wrap(_carousel(1, onFinished: () => finished++)),
      );
      expect(_nextLabel(tester), 'Done');
      expect(_skip, findsNothing);
      await tester.tap(_next);
      await tester.pump();
      expect(finished, 1);
    });

    testWidgets('reduced motion changes page without sliding', (tester) async {
      await tester.pumpWidget(_wrap(_carousel(3), reducedMotion: true));
      await tester.tap(_next);
      await tester.pump();
      expect(find.text('Page content 1'), findsOneWidget);
      expect(find.text('Page content 0'), findsNothing);
    });
  });

  group('finishing', () {
    testWidgets('Done on the last page calls onFinished once', (tester) async {
      var finished = 0;
      await tester.pumpWidget(
        _wrap(_carousel(2, initialPage: 1, onFinished: () => finished++)),
      );
      await tester.tap(_next);
      await tester.pump();
      expect(finished, 1);
    });

    testWidgets('a double tap on Done does not finish twice', (tester) async {
      var finished = 0;
      await tester.pumpWidget(
        _wrap(_carousel(2, initialPage: 1, onFinished: () => finished++)),
      );
      await tester.tap(_next);
      await tester.tap(_next);
      await tester.pump();
      expect(finished, 1);
    });

    testWidgets('Skip calls onSkipped, not onFinished', (tester) async {
      var finished = 0;
      var skipped = 0;
      await tester.pumpWidget(
        _wrap(
          _carousel(
            3,
            onFinished: () => finished++,
            onSkipped: () => skipped++,
          ),
        ),
      );
      await tester.tap(_skip);
      await tester.pump();
      expect(skipped, 1);
      expect(finished, 0);
    });

    testWidgets('Skip falls back to onFinished when no onSkipped is given', (
      tester,
    ) async {
      var finished = 0;
      await tester.pumpWidget(
        _wrap(_carousel(3, onFinished: () => finished++)),
      );
      await tester.tap(_skip);
      await tester.pump();
      expect(finished, 1);
    });

    testWidgets('after Skip, Done on the last page cannot fire a second call', (
      tester,
    ) async {
      var finished = 0;
      var skipped = 0;
      await tester.pumpWidget(
        _wrap(
          _carousel(
            2,
            onFinished: () => finished++,
            onSkipped: () => skipped++,
          ),
        ),
      );
      await tester.tap(_skip);
      await tester.pump();
      await tester.tap(_next);
      await tester.pump();
      await tester.tap(_next);
      await tester.pump();
      expect(skipped + finished, 1, reason: 'one completion event in total');
    });

    testWidgets('Skip is hidden on the last page', (tester) async {
      await tester.pumpWidget(_wrap(_carousel(2, initialPage: 1)));
      expect(_skip, findsNothing);
    });
  });

  group('parallax', () {
    OnboardingCarousel withOptions({
      double parallax = 0.35,
      Widget? background,
      double backgroundParallax = 0.15,
    }) => OnboardingCarousel(
      pages: _pages(3),
      onFinished: () {},
      parallax: parallax,
      background: background,
      backgroundParallax: backgroundParallax,
    );

    // Where page content really is on screen, versus where a flat slide puts it.
    double contentX(WidgetTester t, int i) =>
        t.getCenter(find.text('Page content $i').first).dx;

    testWidgets('parameters outside 0..1 or NaN are rejected', (tester) async {
      for (final bad in [-0.1, 1.1, double.nan, double.infinity]) {
        expect(() => withOptions(parallax: bad), throwsArgumentError);
        expect(() => withOptions(backgroundParallax: bad), throwsArgumentError);
      }
      expect(() => withOptions(parallax: 0), returnsNormally);
      expect(() => withOptions(parallax: 1), returnsNormally);
    });

    testWidgets('mid-swipe, content trails the flat slide by the factor', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<double> midSwipeX(double factor) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_wrap(withOptions(parallax: factor)));
        await tester.pump();
        final gesture = await tester.startGesture(const Offset(300, 300));
        await gesture.moveBy(const Offset(-200, 0));
        await tester.pump();
        final x = contentX(tester, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        return x;
      }

      final flat = await midSwipeX(0);
      final deep = await midSwipeX(0.5);
      // Page 0 is leaving to the left; with parallax it should be pulled back
      // toward the centre, so it sits to the RIGHT of where a flat slide is.
      expect(deep, greaterThan(flat + 20));
    });

    testWidgets('at rest, parallax leaves content exactly centred', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_wrap(withOptions(parallax: 1)));
      await tester.pump();
      expect(contentX(tester, 0), closeTo(200, 1));
      await tester.tap(_next);
      await _settle(tester);
      expect(contentX(tester, 1), closeTo(200, 1));
    });

    testWidgets('reduced motion turns parallax off', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<double> midSwipeX({required bool reduced}) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _wrap(withOptions(parallax: 1), reducedMotion: reduced),
        );
        await tester.pump();
        final gesture = await tester.startGesture(const Offset(300, 300));
        await gesture.moveBy(const Offset(-200, 0));
        await tester.pump();
        final x = contentX(tester, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        return x;
      }

      final withMotion = await midSwipeX(reduced: false);
      final reducedX = await midSwipeX(reduced: true);
      expect(reducedX, lessThan(withMotion - 20), reason: 'plain slide');
    });

    testWidgets('background moves slower than the pages', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          withOptions(
            parallax: 0,
            background: const SizedBox(
              key: ValueKey('bg'),
              width: 400,
              height: 400,
            ),
            backgroundParallax: 0.25,
          ),
        ),
      );
      await tester.pump();
      // Measure the background widget itself: Transform.translate moves its
      // child, so the child's box shows the real on-screen position.
      final bg = find.byKey(const ValueKey('bg'));
      final start = tester.getTopLeft(bg).dx;
      await tester.tap(_next);
      await _settle(tester);
      final moved = (tester.getTopLeft(bg).dx - start).abs();
      expect(moved, closeTo(400 * 0.25, 2), reason: 'a quarter of one page');
    });

    testWidgets('RTL parallax pulls the leaving page the other way', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(withOptions(parallax: 0.5), dir: TextDirection.rtl),
      );
      await tester.pump();
      final gesture = await tester.startGesture(const Offset(100, 300));
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      // In RTL, page 0 leaves to the RIGHT; parallax pulls it back to the left.
      final deep = contentX(tester, 0);
      await gesture.up();
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _wrap(withOptions(parallax: 0), dir: TextDirection.rtl),
      );
      await tester.pump();
      final g2 = await tester.startGesture(const Offset(100, 300));
      await g2.moveBy(const Offset(200, 0));
      await tester.pump();
      final flat = contentX(tester, 0);
      await g2.up();
      await tester.pumpAndSettle();
      expect(deep, lessThan(flat - 20));
    });

    testWidgets('disposing mid-swipe leaves no error', (tester) async {
      await tester.pumpWidget(_wrap(withOptions(parallax: 1)));
      final gesture = await tester.startGesture(const Offset(300, 300));
      await gesture.moveBy(const Offset(-150, 0));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await gesture.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('seen state through the app (OnboardingCoordinatorService)', () {
    tearDown(Get.reset);

    testWidgets('shows once, then not again after markFlowSeen', (
      tester,
    ) async {
      Get.put(await ownedStorage(), permanent: true);
      final service = OnboardingCoordinatorService();
      Widget app() => _wrap(
        service.isFlowSeen('intro')
            ? const Text('Home')
            : _carousel(2, onFinished: () => service.markFlowSeen('intro')),
      );
      await tester.pumpWidget(app());
      expect(find.text('Page content 0'), findsOneWidget);
      await tester.tap(_next);
      await _settle(tester);
      await tester.tap(_next);
      await tester.pump();
      expect(service.isFlowSeen('intro'), isTrue);
      await tester.pumpWidget(app());
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(OnboardingCarousel), findsNothing);
      await service.debugPendingSaves;
    });
  });

  group('semantics', () {
    testWidgets('announces the page position and labels the buttons', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(_carousel(3)));
      expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Skip'), findsOneWidget);
      await tester.tap(_next);
      await _settle(tester);
      expect(find.bySemanticsLabel('Page 2 of 3'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('pageLabelBuilder can translate the page announcement', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          OnboardingCarousel(
            pages: _pages(2),
            onFinished: () {},
            pageLabelBuilder: (p, n) => 'Trang ${p + 1} trên $n',
          ),
        ),
      );
      expect(find.bySemanticsLabel('Trang 1 trên 2'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('custom button labels are shown', (tester) async {
      await tester.pumpWidget(
        _wrap(
          OnboardingCarousel(
            pages: _pages(2),
            onFinished: () {},
            skipLabel: 'Bỏ qua',
            nextLabel: 'Tiếp',
            doneLabel: 'Xong',
          ),
        ),
      );
      expect(find.text('Bỏ qua'), findsOneWidget);
      expect(_nextLabel(tester), 'Tiếp');
    });
  });

  group('layout', () {
    testWidgets('RTL: Skip is on the right and the next page is to the left', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_carousel(3), dir: TextDirection.rtl));
      expect(
        tester.getCenter(find.text('Skip')).dx,
        greaterThan(tester.getCenter(_next).dx),
      );
      await tester.drag(find.byType(PageView), const Offset(600, 0));
      await _settle(tester);
      expect(find.text('Page content 1'), findsOneWidget);
    });

    testWidgets('tall page content scrolls instead of overflowing', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          OnboardingCarousel(
            pages: [
              Column(children: [for (var i = 0; i < 30; i++) Text('Line $i')]),
              const Text('second'),
            ],
            onFinished: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pump();
      expect(find.text('Line 29'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => OnboardingCarousel(
            pages: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star, size: 64),
                      Text('Welcome $i', style: const TextStyle(fontSize: 24)),
                      const Text('A short description of this step.'),
                    ],
                  ),
                ),
            ],
            onFinished: () {},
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
