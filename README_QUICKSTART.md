# Quickstart

Build a first screen with `roy_casual_kit`, then run one test against its real button.

## 1. Add the package

```sh
flutter pub add roy_casual_kit
```

## 2. Initialize the kit

In `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RoyCasualKit.initialize(
    config: const RoyCasualKitConfig(
      modules: {RoyCasualKitModule.storage, RoyCasualKitModule.locale},
    ),
  );
  runApp(const MaterialApp(home: FirstScreen()));
}

class FirstScreen extends StatefulWidget {
  const FirstScreen({super.key});

  @override
  State<FirstScreen> createState() => _FirstScreenState();
}

class _FirstScreenState extends State<FirstScreen> {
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
```

## 3. Test the screen

Put this in `test/first_screen_test.dart` (import `FirstScreen` from your app):

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:your_app/main.dart';

void main() {
  testWidgets('Play increments the counter', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: FirstScreen()));
    await tester.tap(find.byKey(const ValueKey('play')));
    await tester.pump();
    expect(find.text('Plays: 1'), findsOneWidget);
  });
}
```

The widget test does not initialize plugins or services because this screen uses neither. For storage or locale features, initialize only the services the screen needs. The `NeonBg` animation continues indefinitely, so use bounded `pump()` calls rather than `pumpAndSettle()` in screen tests.

The package's canonical feature and adapter documentation remains in the [README](README.md) and [integration guide](https://github.com/royt93/Flutter_Game_Base_Project/blob/main/doc/INTEGRATION_GUIDE.md) (Vietnamese) and the runnable [`example/`](https://github.com/royt93/Flutter_Game_Base_Project/tree/main/example) app. `test/quickstart_example_test.dart` runs the example above's UI flow so the snippets do not silently drift.
