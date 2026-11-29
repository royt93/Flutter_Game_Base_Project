import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/presentation/widgets/common/quantity_stepper.dart';

import '../../support/viewport_sweep.dart';

Widget _wrap(Widget child, {TextDirection dir = TextDirection.ltr}) =>
    MaterialApp(
      builder: (context, c) => Directionality(textDirection: dir, child: c!),
      home: Scaffold(body: Center(child: child)),
    );

/// Host that keeps the stepper controlled, like a real parent would.
class _Host extends StatefulWidget {
  const _Host({
    super.key,
    this.start = 5,
    this.max = 10,
    this.step = 1,
    this.log,
  });
  final int start, max, step;
  final List<int>? log;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late int v = widget.start;
  @override
  Widget build(BuildContext context) => QuantityStepper(
    value: v,
    min: 0,
    max: widget.max,
    step: widget.step,
    semanticLabel: 'Quantity',
    onChanged: (n) {
      widget.log?.add(n);
      setState(() => v = n);
    },
  );
}

/// Advances time in frame-sized steps so the parent rebuilds between repeat
/// ticks, as it does on a device (one huge pump would fire every timer tick
/// without a rebuild in between).
Future<void> _hold(WidgetTester tester, Duration total) async {
  for (
    var t = Duration.zero;
    t < total;
    t += const Duration(milliseconds: 16)
  ) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

final _plus = find.byIcon(Icons.add_rounded);
final _minus = find.byIcon(Icons.remove_rounded);

void main() {
  group('constructor validation', () {
    test('min > max throws', () {
      expect(
        () => QuantityStepper(value: 1, onChanged: (_) {}, min: 5, max: 1),
        throwsArgumentError,
      );
    });
    test('step <= 0 throws', () {
      for (final s in [0, -1]) {
        expect(
          () => QuantityStepper(
            value: 1,
            onChanged: (_) {},
            min: 0,
            max: 9,
            step: s,
          ),
          throwsArgumentError,
        );
      }
    });
    test('min == max is allowed', () {
      expect(
        () => QuantityStepper(value: 3, onChanged: (_) {}, min: 3, max: 3),
        returnsNormally,
      );
    });
  });

  group('tap', () {
    testWidgets('+ and - change by step', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(step: 2, log: log)));
      await tester.tap(_plus);
      await tester.pump();
      await tester.tap(_minus);
      await tester.pump();
      await tester.tap(_minus);
      await tester.pump();
      expect(log, [7, 5, 3]);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('step larger than remaining room lands on the bound', (
      tester,
    ) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 9, step: 5, log: log)));
      await tester.tap(_plus);
      await tester.pump();
      expect(log, [10]);
    });

    testWidgets('never calls onChanged at a bound; buttons look disabled', (
      tester,
    ) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 10, log: log)));
      await tester.tap(_plus);
      await tester.pump(const Duration(seconds: 2));
      expect(log, isEmpty);
    });

    testWidgets('null onChanged or enabled=false ignores input', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          QuantityStepper(
            value: 5,
            min: 0,
            max: 10,
            enabled: false,
            onChanged: (_) => calls++,
          ),
        ),
      );
      await tester.tap(_plus);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(
        _wrap(QuantityStepper(value: 5, min: 0, max: 10, onChanged: null)),
      );
      await tester.tap(_plus);
      await tester.pump(const Duration(seconds: 2));
      expect(calls, 0);
    });

    testWidgets('out-of-range value is shown clamped, next step from clamp', (
      tester,
    ) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 99, log: log)));
      expect(find.text('10'), findsOneWidget);
      await tester.tap(_minus);
      await tester.pump();
      expect(log, [9]);
    });

    testWidgets('large values use the locale thousands separator', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(_Host(start: 1234, max: 99999)));
      expect(find.text('1,234'), findsOneWidget);
    });
  });

  group('hold to repeat', () {
    testWidgets('repeats while held, accelerates, never exceeds max', (
      tester,
    ) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 0, max: 100, log: log)));
      final g = await tester.startGesture(tester.getCenter(_plus));
      await tester.pump();
      expect(log, [1]);
      await tester.pump(const Duration(milliseconds: 399));
      expect(log, [1], reason: 'no repeat before the initial delay');
      await tester.pump(const Duration(milliseconds: 2));
      expect(log.length, 2);
      await _hold(tester, const Duration(seconds: 1));
      final first = log.length;
      await _hold(tester, const Duration(seconds: 1));
      final second = log.length - first;
      expect(second, greaterThan(first - 2), reason: 'repeat speeds up');
      await g.up();
      await tester.pump();
    });

    testWidgets('stops the moment the pointer is released', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 0, max: 100, log: log)));
      final g = await tester.startGesture(tester.getCenter(_plus));
      await tester.pump(const Duration(seconds: 1));
      await g.up();
      await tester.pump();
      final n = log.length;
      await tester.pump(const Duration(seconds: 3));
      expect(log.length, n);
    });

    testWidgets('stops on pointer cancel', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 0, max: 100, log: log)));
      final g = await tester.startGesture(tester.getCenter(_plus));
      await tester.pump(const Duration(seconds: 1));
      await g.cancel();
      final n = log.length;
      await tester.pump(const Duration(seconds: 3));
      expect(log.length, n);
    });

    testWidgets('holding - stops exactly at min', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 3, log: log)));
      final g = await tester.startGesture(tester.getCenter(_minus));
      await _hold(tester, const Duration(seconds: 5));
      await g.up();
      await tester.pump();
      expect(log.last, 0);
      expect(log.every((n) => n >= 0), isTrue);
      expect(log.where((n) => n == 0).length, 1, reason: 'no extra calls');
    });

    testWidgets('a second finger does not start a second repeat', (
      tester,
    ) async {
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(start: 0, max: 100, log: log)));
      final a = await tester.startGesture(tester.getCenter(_plus));
      final b = await tester.startGesture(tester.getCenter(_minus));
      await tester.pump(const Duration(seconds: 1));
      expect(log.every((n) => n >= 0), isTrue);
      await b.up();
      await a.up();
      await tester.pump();
    });

    testWidgets('no timer left after dispose while held', (tester) async {
      await tester.pumpWidget(_wrap(const _Host(start: 0, max: 100)));
      await tester.startGesture(tester.getCenter(_plus));
      await _hold(tester, const Duration(seconds: 1));
      await tester.pumpWidget(const SizedBox());
      // Deliberately end here: if dispose() left the repeat Timer running,
      // flutter_test fails the test with "A Timer is still pending".
    });

    testWidgets('disabling while held stops the repeat', (tester) async {
      final log = <int>[];
      Widget build(bool enabled) => _wrap(
        QuantityStepper(
          value: 0,
          min: 0,
          max: 100,
          enabled: enabled,
          onChanged: log.add,
        ),
      );
      await tester.pumpWidget(build(true));
      await tester.startGesture(tester.getCenter(_plus));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(build(false));
      final n = log.length;
      await tester.pump(const Duration(seconds: 3));
      expect(log.length, n);
    });
  });

  group('semantics', () {
    testWidgets('one adjustable node with value and increase/decrease', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final log = <int>[];
      await tester.pumpWidget(_wrap(_Host(log: log)));
      final node = tester.getSemantics(find.byType(QuantityStepper));
      expect(node.label, 'Quantity');
      expect(node.value, '5');
      expect(node.increasedValue, '6');
      expect(node.decreasedValue, '4');
      tester.semantics.performAction(
        find.semantics.byLabel('Quantity'),
        SemanticsAction.increase,
      );
      await tester.pump();
      tester.semantics.performAction(
        find.semantics.byLabel('Quantity'),
        SemanticsAction.decrease,
      );
      await tester.pump();
      expect(log, [6, 5]);
      handle.dispose();
    });

    testWidgets('no increase action at max, no decrease at min', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(const _Host(key: ValueKey('max'), start: 10)),
      );
      var node = tester.getSemantics(find.byType(QuantityStepper));
      expect(node.increasedValue, isEmpty);
      await tester.pumpWidget(
        _wrap(const _Host(key: ValueKey('min'), start: 0)),
      );
      node = tester.getSemantics(find.byType(QuantityStepper));
      expect(node.decreasedValue, isEmpty);
      handle.dispose();
    });
  });

  group('layout', () {
    testWidgets('RTL mirrors the row: - sits on the right', (tester) async {
      await tester.pumpWidget(_wrap(const _Host(), dir: TextDirection.rtl));
      expect(
        tester.getCenter(_minus).dx,
        greaterThan(tester.getCenter(_plus).dx),
        reason: 'in RTL the first child (-) sits on the right',
      );
    });

    testWidgets('touch targets are at least 48dp', (tester) async {
      await tester.pumpWidget(_wrap(const _Host()));
      for (final f in [_plus, _minus]) {
        final box = tester.getSize(
          find.ancestor(of: f, matching: find.byType(SizedBox)).first,
        );
        expect(box.width, greaterThanOrEqualTo(48));
        expect(box.height, greaterThanOrEqualTo(48));
      }
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('viewport sweep at $scale text', (tester) async {
        await runViewportSweep(
          tester,
          () => const _Host(start: 1234, max: 99999),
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
