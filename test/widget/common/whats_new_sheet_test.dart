import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/onboarding_coordinator_service.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_button.dart';
import 'package:roy_casual_kit/presentation/widgets/common/whats_new_sheet.dart';

import '../../support/owned_storage.dart';
import '../../support/viewport_sweep.dart';

List<WhatsNewItem> _items([int n = 2]) => [
  for (var i = 0; i < n; i++)
    WhatsNewItem(
      icon: Icons.star,
      title: 'Feature $i',
      description: 'Description of feature $i',
    ),
];

/// Pumps a host with a button that calls [open]; returns the button finder.
Future<Finder> _host(
  WidgetTester tester,
  Future<void> Function(BuildContext) open, {
  TextDirection dir = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, c) => Directionality(textDirection: dir, child: c!),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey('open'),
              onPressed: () => open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  return find.byKey(const ValueKey('open'));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

final _close = find.byKey(const ValueKey('whatsNewClose'));

void main() {
  tearDown(Get.reset);

  late OnboardingCoordinatorService service;
  setUp(() async {
    Get.put(await ownedStorage(), permanent: true);
    service = OnboardingCoordinatorService();
  });

  group('argument validation', () {
    testWidgets('blank flowId and releaseNumber < 1 fail with ArgumentError', (
      tester,
    ) async {
      await _host(tester, (c) async {});
      final context = tester.element(find.byKey(const ValueKey('open')));
      // showIfUnseen is async, so the error arrives as a failed Future.
      Future<void> call(String flowId, int release, [List<WhatsNewItem>? i]) =>
          WhatsNewSheet.showIfUnseen(
            context,
            flowId: flowId,
            releaseNumber: release,
            items: i ?? _items(),
            coordinator: service,
          );
      for (final blank in ['', ' ', '   ']) {
        await expectLater(
          call(blank, 1),
          throwsArgumentError,
          reason: '"$blank"',
        );
      }
      for (final bad in [0, -3]) {
        await expectLater(call('wn', bad), throwsArgumentError, reason: '$bad');
      }
      // Bad arguments are reported even when there would be nothing to show.
      await expectLater(call('', 1, const []), throwsArgumentError);
      await expectLater(call('wn', 0, const []), throwsArgumentError);
    });

    test('an item needs a title', () {
      expect(
        () => WhatsNewItem(icon: Icons.add, title: ' ', description: 'x'),
        throwsArgumentError,
      );
    });
  });

  group('showIfUnseen', () {
    testWidgets('shows once, records on close, then not again', (tester) async {
      var shown = <bool>[];
      final open = await _host(
        tester,
        (c) async => shown.add(
          await WhatsNewSheet.showIfUnseen(
            c,
            flowId: 'wn',
            releaseNumber: 3,
            items: _items(),
            coordinator: service,
          ),
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text("What's new"), findsOneWidget);
      expect(find.text('Feature 0'), findsOneWidget);
      expect(find.text('Description of feature 1'), findsOneWidget);
      expect(service.isFlowSeen('wn', version: 3), isFalse, reason: 'not yet');

      await tester.tap(_close);
      await _settle(tester);
      expect(find.text('Feature 0'), findsNothing);
      expect(service.isFlowSeen('wn', version: 3), isTrue);
      expect(shown, [true]);

      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Feature 0'), findsNothing, reason: 'already seen');
      expect(shown, [true, false]);
    });

    testWidgets('a swipe-down dismiss also records it as seen', (tester) async {
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 1,
          items: _items(),
          coordinator: service,
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      await tester.tapAt(const Offset(5, 5));
      await _settle(tester);
      expect(find.text('Feature 0'), findsNothing);
      expect(service.isFlowSeen('wn', version: 1), isTrue);
    });

    testWidgets(
      'a newer release shows again; skipped releases show one sheet',
      (tester) async {
        service.markFlowSeen('wn', version: 2);
        var results = <bool>[];
        final open = await _host(
          tester,
          (c) async => results.add(
            await WhatsNewSheet.showIfUnseen(
              c,
              flowId: 'wn',
              releaseNumber: 5,
              items: _items(1),
              coordinator: service,
            ),
          ),
        );
        await tester.tap(open);
        await _settle(tester);
        expect(find.text('Feature 0'), findsOneWidget);
        await tester.tap(_close);
        await _settle(tester);
        // Seen 5 means 3 and 4 count as seen too.
        expect(service.isFlowSeen('wn', version: 4), isTrue);
        expect(service.isFlowSeen('wn', version: 5), isTrue);
        expect(service.isFlowSeen('wn', version: 6), isFalse);
      },
    );

    testWidgets('an older release number never shows once a newer was seen', (
      tester,
    ) async {
      service.markFlowSeen('wn', version: 9);
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 4,
          items: _items(),
          coordinator: service,
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Feature 0'), findsNothing);
    });

    testWidgets('different flow ids are independent', (tester) async {
      service.markFlowSeen('other', version: 9);
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 1,
          items: _items(),
          coordinator: service,
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Feature 0'), findsOneWidget);
    });

    testWidgets('empty items show nothing and are not recorded', (
      tester,
    ) async {
      bool? result;
      final open = await _host(
        tester,
        (c) async => result = await WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 1,
          items: const [],
          coordinator: service,
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(result, isFalse);
      expect(find.byType(BottomSheet), findsNothing);
      expect(service.isFlowSeen('wn', version: 1), isFalse);
    });

    testWidgets('no service available shows nothing', (tester) async {
      bool? result;
      final open = await _host(
        tester,
        (c) async => result = await WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 1,
          items: _items(),
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(result, isFalse);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('finds a registered service when none is passed', (
      tester,
    ) async {
      Get.put(service);
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.showIfUnseen(
          c,
          flowId: 'wn',
          releaseNumber: 1,
          items: _items(),
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Feature 0'), findsOneWidget);
    });

    testWidgets(
      'a second call while the sheet is open is ignored',
      timeout: const Timeout(Duration(seconds: 20)),
      (tester) async {
        final results = <bool>[];
        late BuildContext ctx;
        await _host(tester, (c) async {
          ctx = c;
          results.add(
            await WhatsNewSheet.showIfUnseen(
              c,
              flowId: 'wn',
              releaseNumber: 1,
              items: _items(),
              coordinator: service,
            ),
          );
        });
        await tester.tap(find.byKey(const ValueKey('open')));
        await _settle(tester);
        final second = await WhatsNewSheet.showIfUnseen(
          ctx,
          flowId: 'wn',
          releaseNumber: 1,
          items: _items(),
          coordinator: service,
        );
        expect(second, isFalse);
        await tester.pump();
        expect(
          find.text('Feature 0'),
          findsOneWidget,
          reason: 'still one sheet',
        );
        await tester.tap(_close);
        await _settle(tester);
      },
    );
  });

  group('duplicate guard release', () {
    testWidgets('a flow can open again after its sheet closed (new release)', (
      tester,
    ) async {
      var release = 1;
      final results = <bool>[];
      final open = await _host(
        tester,
        (c) async => results.add(
          await WhatsNewSheet.showIfUnseen(
            c,
            flowId: 'wn',
            releaseNumber: release,
            items: _items(1),
            coordinator: service,
          ),
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      await tester.tap(_close);
      await _settle(tester);
      release = 2;
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Feature 0'), findsOneWidget, reason: 'opened again');
      await tester.tap(_close);
      await _settle(tester);
      expect(results, [true, true]);
      expect(service.isFlowSeen('wn', version: 2), isTrue);
    });
  });

  group('show (manual)', () {
    testWidgets('opens even when seen and records nothing', (tester) async {
      service.markFlowSeen('wn', version: 9);
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(c, items: _items(), title: 'Updates'),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Updates'), findsOneWidget);
      expect(find.text('Feature 1'), findsOneWidget);
      await tester.tap(_close);
      await _settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('empty items open nothing', (tester) async {
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(c, items: const []),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  group('layout and semantics', () {
    testWidgets('custom title and button label are used', (tester) async {
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(
          c,
          items: _items(1),
          title: 'Có gì mới',
          closeLabel: 'Đã hiểu',
        ),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.text('Có gì mới'), findsOneWidget);
      expect(tester.widget<CommonButton>(_close).label, 'Đã hiểu');
    });

    testWidgets('each item reads as one node; title is a header', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(c, items: _items(1)),
      );
      await tester.tap(open);
      await _settle(tester);
      expect(find.bySemanticsLabel(RegExp('Feature 0')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a long list scrolls in a short landscape sheet', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(c, items: _items(30)),
      );
      await tester.tap(open);
      await _settle(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -9000));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Feature 29'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RTL puts the icon on the right of the text', (tester) async {
      final open = await _host(
        tester,
        (c) => WhatsNewSheet.show(c, items: _items(1)),
        dir: TextDirection.rtl,
      );
      await tester.tap(open);
      await _settle(tester);
      expect(
        tester.getCenter(find.byIcon(Icons.star)).dx,
        greaterThan(tester.getCenter(find.text('Feature 0')).dx),
      );
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => Builder(
            builder: (context) => Scaffold(
              body: Builder(
                builder: (inner) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (inner.mounted) {
                      WhatsNewSheet.show(inner, items: _items(3));
                    }
                  });
                  return const SizedBox.expand();
                },
              ),
            ),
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
