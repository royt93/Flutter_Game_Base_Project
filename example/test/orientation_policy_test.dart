import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit_example/core/orientation_policy.dart';
import 'support/leak_tracking.dart';

void main() {
  enableLeakTracking();
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <List<String>>[];

  setUp(() {
    calls.clear();
    resetOrientationPolicyForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (c) async {
          if (c.method == 'SystemChrome.setPreferredOrientations') {
            calls.add([...(c.arguments as List).cast<String>()]);
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('phones are locked to portrait, 600dp and wider are free', () {
    expect(orientationsFor(320), [DeviceOrientation.portraitUp]);
    expect(orientationsFor(599.9), [DeviceOrientation.portraitUp]);
    expect(orientationsFor(600), DeviceOrientation.values);
    expect(orientationsFor(840), DeviceOrientation.values);
  });

  test('applies once per screen class', () async {
    await applyOrientationPolicy(400);
    await applyOrientationPolicy(390);
    expect(calls.length, 1);
    await applyOrientationPolicy(700);
    expect(calls.length, 2);
    expect(calls.last.length, 4);
    await applyOrientationPolicy(900);
    expect(calls.length, 2);
    await applyOrientationPolicy(400);
    expect(calls.length, 3);
    expect(calls.last, ['DeviceOrientation.portraitUp']);
  });

  testWidgets('widget re-applies when the window crosses 600dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> show(Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(home: OrientationPolicy(child: SizedBox())),
      );
      await tester.pump();
    }

    await show(const Size(360, 800));
    expect(calls.length, 1);
    await show(const Size(800, 360));
    expect(calls.length, 1, reason: 'rotation alone keeps the phone class');
    await show(const Size(700, 900));
    expect(calls.length, 2);
    expect(calls.last.length, 4);
  });

  testWidgets('first view size converts physical pixels to dp', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(1200, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    expect(firstViewShortestSideDp(), 600);
    tester.view.physicalSize = const Size(1000, 2000);
    await tester.pump();
    expect(firstViewShortestSideDp(), 500);
  });
}
