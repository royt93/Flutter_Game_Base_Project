import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/presentation/widgets/common/candy_radio_group.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_button.dart';
import 'package:roy_casual_kit/presentation/widgets/common/feedback_sheet.dart';
import 'package:roy_casual_kit/presentation/widgets/common/toggle_switch.dart';

import '../../support/viewport_sweep.dart';

const _cats = [
  CandyRadioOption(value: 'bug', label: 'Bug'),
  CandyRadioOption(value: 'idea', label: 'Idea'),
];

Widget _wrap(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  double textScale = 1,
}) => MaterialApp(
  builder: (context, c) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: true,
      textScaler: TextScaler.linear(textScale),
    ),
    child: Directionality(textDirection: dir, child: c!),
  ),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<SdkResult<void>> _ok(FeedbackSubmission _) async =>
    const SdkSuccess<void>(null);

FeedbackSheet _sheet({
  Future<SdkResult<void>> Function(FeedbackSubmission)? onSubmit,
  VoidCallback? onSent,
  Future<Map<String, Object?>> Function()? diagnostics,
  bool allowed = true,
  String? reason,
  String? summary,
  int maxLength = 1000,
  List<CandyRadioOption<String>> categories = _cats,
}) => FeedbackSheet(
  categories: categories,
  onSubmit: onSubmit ?? _ok,
  onSent: onSent,
  diagnosticsBuilder: diagnostics,
  diagnosticsAllowed: allowed,
  diagnosticsBlockedReason: reason,
  diagnosticsSummary: summary,
  maxLength: maxLength,
);

final _send = find.byKey(const ValueKey('feedbackSend'));
final _field = find.byKey(const ValueKey('feedbackText'));
final _attach = find.byKey(const ValueKey('feedbackAttach'));

bool _sendEnabled(WidgetTester t) {
  return t.widget<CommonButton>(_send).onTap != null;
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(
    find.descendant(of: _field, matching: find.byType(TextFormField)),
    text,
  );
  await t.pump();
}

void main() {
  group('constructor validation', () {
    test('categories, values, length and blocked reason', () {
      expect(() => _sheet(categories: const []), throwsArgumentError);
      expect(
        () => _sheet(
          categories: [
            for (var i = 0; i < 6; i++)
              CandyRadioOption(value: 'c$i', label: 'c$i'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => _sheet(
          categories: const [
            CandyRadioOption(value: 'a', label: 'A'),
            CandyRadioOption(value: 'a', label: 'B'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => _sheet(
          categories: const [CandyRadioOption(value: ' ', label: 'A')],
        ),
        throwsArgumentError,
      );
      expect(() => _sheet(maxLength: 0), throwsArgumentError);
      expect(
        () => _sheet(diagnostics: () async => {}, allowed: false),
        throwsArgumentError,
      );
      expect(
        () => _sheet(diagnostics: () async => {}, allowed: false, reason: ' '),
        throwsArgumentError,
      );
      expect(
        () => _sheet(diagnostics: () async => {}, allowed: false, reason: 'No'),
        returnsNormally,
      );
    });
  });

  group('sending', () {
    testWidgets('Send is disabled when empty or blank, enabled with text', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_sheet()));
      expect(_sendEnabled(tester), isFalse);
      await _type(tester, '   ');
      expect(_sendEnabled(tester), isFalse);
      await _type(tester, 'It crashes');
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets('nothing is sent until Send is tapped', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) async {
              calls++;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.pump(const Duration(seconds: 2));
      expect(calls, 0);
    });

    testWidgets('submission carries the category and the trimmed text', (
      tester,
    ) async {
      FeedbackSubmission? got;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, '  great game  ');
      await tester.tap(find.text('Idea'));
      await tester.pump();
      await tester.tap(_send);
      await tester.pump();
      expect(got!.category, 'idea');
      expect(got!.text, 'great game');
      expect(got!.diagnostics, isNull);
    });

    testWidgets('the first category is selected by default', (tester) async {
      FeedbackSubmission? got;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'x');
      await tester.tap(_send);
      await tester.pump();
      expect(got!.category, 'bug');
    });

    testWidgets('a double tap calls onSubmit once', (tester) async {
      var calls = 0;
      final gate = Completer<SdkResult<void>>();
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) {
              calls++;
              return gate.future;
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.tap(_send, warnIfMissed: false);
      await tester.pump();
      await tester.tap(_send, warnIfMissed: false);
      await tester.pump();
      expect(calls, 1);
      gate.complete(const SdkSuccess<void>(null));
      await tester.pump();
    });

    testWidgets('inputs are locked while sending', (tester) async {
      final gate = Completer<SdkResult<void>>();
      await tester.pumpWidget(_wrap(_sheet(onSubmit: (s) => gate.future)));
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(
        tester
            .widget<TextFormField>(
              find.descendant(of: _field, matching: find.byType(TextFormField)),
            )
            .enabled,
        isFalse,
      );
      expect(_sendEnabled(tester), isFalse);
      gate.complete(const SdkSuccess<void>(null));
      await tester.pump();
    });

    testWidgets('success shows thanks and then calls onSent once', (
      tester,
    ) async {
      var sent = 0;
      await tester.pumpWidget(_wrap(_sheet(onSent: () => sent++)));
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(find.byKey(const ValueKey('feedbackThanks')), findsOneWidget);
      expect(find.byKey(const ValueKey('feedbackSend')), findsNothing);
      expect(sent, 1);
    });

    testWidgets('failure shows the error, keeps the text, allows a retry', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) async {
              calls++;
              return calls == 1
                  ? const SdkFailure<void>(
                      kind: SdkErrorKind.network,
                      message: 'No connection',
                      retryable: true,
                    )
                  : const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Please keep me');
      await tester.tap(_send);
      await tester.pump();
      expect(find.text('No connection'), findsOneWidget);
      expect(find.text('Please keep me'), findsOneWidget);
      expect(_sendEnabled(tester), isTrue);
      await tester.tap(_send);
      await tester.pump();
      expect(calls, 2);
      expect(find.byKey(const ValueKey('feedbackThanks')), findsOneWidget);
    });

    testWidgets('a thrown error is shown as a retryable failure', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_sheet(onSubmit: (s) async => throw StateError('boom'))),
      );
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(find.byKey(const ValueKey('feedbackError')), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets('a retry clears the old error', (tester) async {
      final gate = Completer<SdkResult<void>>();
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            onSubmit: (s) {
              calls++;
              if (calls == 1) {
                return Future.value(
                  const SdkFailure<void>(
                    kind: SdkErrorKind.network,
                    message: 'No connection',
                  ),
                );
              }
              return gate.future;
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(find.text('No connection'), findsOneWidget);
      await tester.tap(_send);
      await tester.pump();
      expect(find.text('No connection'), findsNothing);
      gate.complete(const SdkSuccess<void>(null));
      await tester.pump();
    });

    testWidgets('disposing while sending does not throw', (tester) async {
      final gate = Completer<SdkResult<void>>();
      await tester.pumpWidget(_wrap(_sheet(onSubmit: (s) => gate.future)));
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      gate.complete(const SdkSuccess<void>(null));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('text field', () {
    testWidgets('typing is capped at maxLength', (tester) async {
      await tester.pumpWidget(_wrap(_sheet(maxLength: 10)));
      await _type(tester, 'abcdefghijklmnop');
      expect(find.text('abcdefghij'), findsOneWidget);
    });

    testWidgets('a single category hides the picker', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _sheet(
            categories: const [CandyRadioOption(value: 'x', label: 'Only')],
          ),
        ),
      );
      expect(find.text('Only'), findsNothing);
      FeedbackSubmission? got;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            categories: const [CandyRadioOption(value: 'x', label: 'Only')],
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'hi');
      await tester.tap(_send);
      await tester.pump();
      expect(got!.category, 'x');
    });
  });

  group('diagnostics', () {
    testWidgets('the switch is hidden without a diagnosticsBuilder', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_sheet()));
      expect(_attach, findsNothing);
    });

    testWidgets('the switch starts off and the builder is not called', (
      tester,
    ) async {
      var built = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async {
              built++;
              return {'fps': 60};
            },
          ),
        ),
      );
      expect(tester.widget<CandyToggleSwitch>(_attach).value, isFalse);
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(built, 0);
    });

    testWidgets('off: the submission has no diagnostics', (tester) async {
      FeedbackSubmission? got;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async => {'fps': 60},
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_send);
      await tester.pump();
      expect(got!.diagnostics, isNull);
    });

    testWidgets('on: shows a preview and attaches what was previewed', (
      tester,
    ) async {
      FeedbackSubmission? got;
      var built = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async {
              built++;
              return {'fps': 60, 'device': 'x'};
            },
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      expect(find.text('Will send: fps, device'), findsOneWidget);
      await tester.tap(_send);
      await tester.pump();
      expect(got!.diagnostics, {'fps': 60, 'device': 'x'});
      expect(built, 1);
    });

    testWidgets('a custom summary replaces the key list', (tester) async {
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async => {'fps': 60},
            summary: 'Device model and recent errors',
          ),
        ),
      );
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      expect(find.text('Device model and recent errors'), findsOneWidget);
      expect(find.textContaining('fps'), findsNothing);
    });

    testWidgets('turning it off again drops the attachment and preview', (
      tester,
    ) async {
      FeedbackSubmission? got;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async => {'fps': 60},
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      expect(find.byKey(const ValueKey('feedbackPreview')), findsNothing);
      await tester.tap(_send);
      await tester.pump();
      expect(got!.diagnostics, isNull);
    });

    testWidgets('off then on again builds a fresh attachment', (tester) async {
      FeedbackSubmission? got;
      var built = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async => {'n': ++built},
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      await tester.tap(_send);
      await tester.pump();
      expect(built, 2);
      expect(got!.diagnostics, {'n': 2});
    });

    testWidgets('a slow builder finishing after the switch was turned off '
        'does not attach or show anything', (tester) async {
      FeedbackSubmission? got;
      final gate = Completer<Map<String, Object?>>();
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () => gate.future,
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      gate.complete({'secret': 'x'});
      await tester.pump();
      expect(find.byKey(const ValueKey('feedbackPreview')), findsNothing);
      await tester.tap(_send);
      await tester.pump();
      expect(got!.diagnostics, isNull);
    });

    testWidgets('turning it off hides the preview text immediately', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_sheet(diagnostics: () async => {'fps': 60})),
      );
      await tester.tap(_attach);
      await tester.pump();
      await tester.pump();
      expect(find.text('Will send: fps'), findsOneWidget);
      await tester.tap(_attach);
      await tester.pump();
      expect(find.byKey(const ValueKey('feedbackPreview')), findsNothing);
      expect(find.textContaining('fps'), findsNothing);
    });

    testWidgets('off then on while the first build is still running ignores '
        'the stale result', (tester) async {
      FeedbackSubmission? got;
      final gates = <Completer<Map<String, Object?>>>[];
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () {
              final c = Completer<Map<String, Object?>>();
              gates.add(c);
              return c.future;
            },
            onSubmit: (s) async {
              got = s;
              return const SdkSuccess<void>(null);
            },
          ),
        ),
      );
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      await tester.tap(_attach);
      await tester.pump();
      expect(gates, hasLength(2));
      gates[0].complete({'old': 1});
      await tester.pump();
      expect(_sendEnabled(tester), isFalse, reason: 'second build still runs');
      expect(find.textContaining('old'), findsNothing);
      gates[1].complete({'fresh': 1});
      await tester.pump();
      expect(find.text('Will send: fresh'), findsOneWidget);
      await tester.tap(_send);
      await tester.pump();
      expect(got!.diagnostics, {'fresh': 1});
    });

    testWidgets(
      'a builder failing after the switch was turned off is ignored',
      (tester) async {
        final gate = Completer<Map<String, Object?>>();
        await tester.pumpWidget(_wrap(_sheet(diagnostics: () => gate.future)));
        await tester.tap(_attach);
        await tester.pump();
        await tester.tap(_attach);
        await tester.pump();
        gate.completeError(StateError('late'));
        await tester.pump();
        expect(find.byKey(const ValueKey('feedbackError')), findsNothing);
      },
    );

    testWidgets(
      'a failing builder switches the attachment off with a message',
      (tester) async {
        await tester.pumpWidget(
          _wrap(_sheet(diagnostics: () async => throw StateError('x'))),
        );
        await tester.tap(_attach);
        await tester.pump();
        await tester.pump();
        expect(tester.widget<CandyToggleSwitch>(_attach).value, isFalse);
        expect(find.byKey(const ValueKey('feedbackError')), findsOneWidget);
      },
    );

    testWidgets('Send waits while the preview is still being built', (
      tester,
    ) async {
      final gate = Completer<Map<String, Object?>>();
      await tester.pumpWidget(_wrap(_sheet(diagnostics: () => gate.future)));
      await _type(tester, 'Hello');
      await tester.tap(_attach);
      await tester.pump();
      expect(_sendEnabled(tester), isFalse);
      gate.complete({'a': 1});
      await tester.pump();
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets('not allowed: switch disabled and the reason is shown', (
      tester,
    ) async {
      var built = 0;
      await tester.pumpWidget(
        _wrap(
          _sheet(
            diagnostics: () async {
              built++;
              return {};
            },
            allowed: false,
            reason: 'Turn on diagnostics sharing in Settings first',
          ),
        ),
      );
      expect(
        find.text('Turn on diagnostics sharing in Settings first'),
        findsOneWidget,
      );
      await tester.tap(_attach, warnIfMissed: false);
      await tester.pump();
      expect(tester.widget<CandyToggleSwitch>(_attach).value, isFalse);
      expect(built, 0);
    });
  });

  group('semantics', () {
    testWidgets('title is a header and the switch has a label', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(_sheet(diagnostics: () async => {})));
      expect(find.bySemanticsLabel('Send feedback'), findsOneWidget);
      expect(find.bySemanticsLabel('Attach diagnostics'), findsWidgets);
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('RTL moves the toggle to the left and the text to the right', (
      tester,
    ) async {
      Future<(double, double)> positions(TextDirection dir) async {
        await tester.pumpWidget(
          _wrap(_sheet(diagnostics: () async => {}), dir: dir),
        );
        return (
          tester.getCenter(find.text('Attach diagnostics')).dx,
          tester.getCenter(_attach).dx,
        );
      }

      final (ltrLabel, ltrToggle) = await positions(TextDirection.ltr);
      final (rtlLabel, rtlToggle) = await positions(TextDirection.rtl);
      expect(ltrLabel, lessThan(ltrToggle));
      expect(rtlLabel, greaterThan(rtlToggle));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => _sheet(diagnostics: () async => {'fps': 60}),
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
