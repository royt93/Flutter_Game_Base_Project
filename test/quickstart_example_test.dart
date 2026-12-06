import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

class _QuickstartFirstScreen extends StatefulWidget {
  const _QuickstartFirstScreen();

  @override
  State<_QuickstartFirstScreen> createState() => _QuickstartFirstScreenState();
}

class _QuickstartFirstScreenState extends State<_QuickstartFirstScreen> {
  int _plays = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: NeonBg(
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Plays: $_plays'),
              CommonButton(
                key: const ValueKey('play'),
                label: 'Play',
                onTap: () => setState(() => _plays++),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('Quickstart bootstrap registers its selected modules', () async {
    addTearDown(RoyCasualKit.resetForTesting);
    final fixture = RoyCasualKitTestFixture(
      modules: {RoyCasualKitModule.storage, RoyCasualKitModule.locale},
    );
    final result = await RoyCasualKit.initialize(config: fixture.config);
    expect(result.errors, isEmpty);
    expect(result.registeredModules, containsAll(fixture.modules));
  });

  testWidgets('Quickstart Play button increments the displayed counter', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _QuickstartFirstScreen()));
    await tester.tap(find.byKey(const ValueKey('play')));
    await tester.pump();
    expect(find.text('Plays: 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
