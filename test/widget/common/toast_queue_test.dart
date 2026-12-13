import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/presentation/widgets/common/toast_banner.dart';

late BuildContext _ctx;

Future<void> _app(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    home: Builder(
      builder: (context) {
        _ctx = context;
        return const Scaffold(body: SizedBox());
      },
    ),
  ),
);

Finder _toast(String m) => find.text(m);

List<String> _visible(Iterable<String> all) => [
  for (final m in all)
    if (_toast(m).evaluate().isNotEmpty) m,
];

/// Lets the in-animation, the hold, and the out-animation of one toast finish.
Future<void> _finishOne(WidgetTester tester, Duration hold) async {
  await tester.pump(hold);
  await tester.pump(const Duration(milliseconds: 400));
}

const _hold = Duration(milliseconds: 500);

void _show(String m, {bool queue = true, bool dedupe = false, int max = 5}) =>
    ToastBanner.show(
      _ctx,
      message: m,
      duration: _hold,
      queue: queue,
      dedupe: dedupe,
      maxQueued: max,
    );

void main() {
  testWidgets('default mode: three quick toasts all show at the same spot', (
    tester,
  ) async {
    await _app(tester);
    for (final m in ['one', 'two', 'three']) {
      _show(m, queue: false);
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(_visible(['one', 'two', 'three']), ['one', 'two', 'three']);
    final tops = {
      for (final m in ['one', 'two', 'three']) tester.getTopLeft(_toast(m)).dy,
    };
    expect(tops, hasLength(1), reason: 'documented old behavior: they overlap');
    await tester.pump(const Duration(seconds: 2));
  });

  group('queue: true', () {
    testWidgets('toasts appear one at a time, in order', (tester) async {
      await _app(tester);
      for (final m in ['one', 'two', 'three']) {
        _show(m);
      }
      const all = ['one', 'two', 'three'];
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(all), ['one']);
      await _finishOne(tester, _hold);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(all), ['two']);
      await _finishOne(tester, _hold);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(all), ['three']);
      await _finishOne(tester, _hold);
      await tester.pump();
      expect(_visible(all), isEmpty);
    });

    testWidgets('after the queue drains a new toast shows immediately', (
      tester,
    ) async {
      await _app(tester);
      _show('first');
      await tester.pump();
      await _finishOne(tester, _hold);
      await tester.pump();
      expect(_visible(['first']), isEmpty);
      _show('second');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(['second']), ['second']);
      await _finishOne(tester, _hold);
    });

    testWidgets('maxQueued drops the oldest waiting toast', (tester) async {
      await _app(tester);
      for (final m in ['a', 'b', 'c', 'd', 'e']) {
        _show(m, max: 2);
      }
      // 'a' shows; b, c, d, e compete for 2 waiting slots: d and e survive.
      final seen = <String>[];
      const all = ['a', 'b', 'c', 'd', 'e'];
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        seen.addAll(_visible(all));
        await _finishOne(tester, _hold);
      }
      await tester.pump();
      expect(seen, ['a', 'd', 'e']);
    });

    testWidgets('maxQueued 1 keeps only the newest waiting toast', (
      tester,
    ) async {
      await _app(tester);
      for (final m in ['a', 'b', 'c']) {
        _show(m, max: 1);
      }
      const all = ['a', 'b', 'c'];
      final seen = <String>[];
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        seen.addAll(_visible(all));
        await _finishOne(tester, _hold);
      }
      await tester.pump();
      expect(seen, ['a', 'c']);
    });

    testWidgets('maxQueued below 1 is an ArgumentError', (tester) async {
      await _app(tester);
      expect(
        () => ToastBanner.show(_ctx, message: 'x', queue: true, maxQueued: 0),
        throwsArgumentError,
      );
      expect(
        () => ToastBanner.show(_ctx, message: 'x', maxQueued: -1),
        throwsArgumentError,
      );
    });

    testWidgets('dedupe ignores a message that is showing or waiting', (
      tester,
    ) async {
      await _app(tester);
      _show('same', dedupe: true);
      _show('same', dedupe: true);
      _show('other', dedupe: true);
      _show('other', dedupe: true);
      _show('same', dedupe: true);
      final seen = <String>[];
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        seen.addAll(_visible(['same', 'other']));
        await _finishOne(tester, _hold);
      }
      await tester.pump();
      expect(seen, ['same', 'other']);
    });

    testWidgets('dedupe lets the same message through once it is gone', (
      tester,
    ) async {
      await _app(tester);
      _show('same', dedupe: true);
      await tester.pump();
      await _finishOne(tester, _hold);
      await tester.pump();
      _show('same', dedupe: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(['same']), ['same']);
      await _finishOne(tester, _hold);
    });

    testWidgets('without dedupe equal messages are all shown', (tester) async {
      await _app(tester);
      _show('same');
      _show('same');
      var shown = 0;
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        if (_visible(['same']).isNotEmpty) shown++;
        await _finishOne(tester, _hold);
      }
      await tester.pump();
      expect(shown, 2);
    });

    testWidgets('dedupe is ignored without queue', (tester) async {
      await _app(tester);
      _show('same', queue: false, dedupe: true);
      _show('same', queue: false, dedupe: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_toast('same'), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('queued and unqueued toasts do not interfere', (tester) async {
      await _app(tester);
      _show('queued');
      _show('direct', queue: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(['queued', 'direct']), ['queued', 'direct']);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('reduced motion still shows them one at a time', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                _ctx = context;
                return const Scaffold(body: SizedBox());
              },
            ),
          ),
        ),
      );
      _show('one');
      _show('two');
      await tester.pump();
      expect(_visible(['one', 'two']), ['one']);
      await tester.pump(_hold);
      await tester.pump();
      expect(_visible(['one', 'two']), ['two']);
      await tester.pump(_hold);
      await tester.pump();
      expect(_visible(['one', 'two']), isEmpty);
    });
  });

  group('colour', () {
    testWidgets('default is the theme purple, a given colour is kept', (
      tester,
    ) async {
      await _app(tester);
      ToastBanner.show(_ctx, message: 'plain', duration: _hold, queue: true);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<ToastBanner>(find.byType(ToastBanner)).color,
        NeonTheme.purple,
      );
      await _finishOne(tester, _hold);
      ToastBanner.show(
        _ctx,
        message: 'red',
        color: Colors.red,
        duration: _hold,
        queue: true,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<ToastBanner>(find.byType(ToastBanner)).color,
        Colors.red,
      );
      await _finishOne(tester, _hold);
    });

    testWidgets('a waiting toast keeps its own colour', (tester) async {
      await _app(tester);
      ToastBanner.show(_ctx, message: 'a', duration: _hold, queue: true);
      ToastBanner.show(
        _ctx,
        message: 'b',
        color: Colors.green,
        duration: _hold,
        queue: true,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _finishOne(tester, _hold);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<ToastBanner>(find.byType(ToastBanner)).color,
        Colors.green,
      );
      await _finishOne(tester, _hold);
    });

    testWidgets('without queue the colour works too', (tester) async {
      await _app(tester);
      ToastBanner.show(
        _ctx,
        message: 'c',
        color: Colors.orange,
        duration: _hold,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<ToastBanner>(find.byType(ToastBanner)).color,
        Colors.orange,
      );
      await _finishOne(tester, _hold);
    });
  });

  group('overlay teardown', () {
    testWidgets('removing the app while toasts wait leaves no error', (
      tester,
    ) async {
      await _app(tester);
      for (final m in ['a', 'b', 'c']) {
        _show(m);
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a fresh overlay after teardown starts with no leftovers', (
      tester,
    ) async {
      await _app(tester);
      for (final m in ['old1', 'old2']) {
        _show(m);
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await _app(tester);
      _show('fresh');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_visible(['old1', 'old2', 'fresh']), ['fresh']);
      await _finishOne(tester, _hold);
      await tester.pump(const Duration(seconds: 1));
      expect(_visible(['old1', 'old2']), isEmpty);
    });
  });
}
