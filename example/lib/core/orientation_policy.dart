import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Android 17 (targetSdk 37) ignores orientation locks on screens of 600dp or
/// more, so the example only locks phones to portrait and leaves tablets and
/// unfolded foldables free to rotate.
const double largeScreenDp = 600;

/// Orientations to allow for a screen whose shorter side is [shortestSideDp].
List<DeviceOrientation> orientationsFor(double shortestSideDp) =>
    shortestSideDp < largeScreenDp
    ? const [DeviceOrientation.portraitUp]
    : DeviceOrientation.values;

bool? _lockedToPhone;

/// Applies [orientationsFor] once per screen class, so a test or a developer
/// who set a different orientation by hand is not overridden on every rebuild.
Future<void> applyOrientationPolicy(double shortestSideDp) async {
  final phone = shortestSideDp < largeScreenDp;
  if (_lockedToPhone == phone) return;
  _lockedToPhone = phone;
  await SystemChrome.setPreferredOrientations(orientationsFor(shortestSideDp));
}

/// Shorter side of the first view in dp, or `null` before any view exists.
double? firstViewShortestSideDp() {
  final view = WidgetsBinding.instance.platformDispatcher.views.firstOrNull;
  if (view == null) return null;
  return view.physicalSize.shortestSide / view.devicePixelRatio;
}

/// Re-applies the policy when the window crosses 600dp (a foldable opening).
class OrientationPolicy extends StatelessWidget {
  const OrientationPolicy({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shortest = MediaQuery.sizeOf(context).shortestSide;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => applyOrientationPolicy(shortest),
    );
    return child;
  }
}

/// Resets the cached class; only for tests.
void resetOrientationPolicyForTest() => _lockedToPhone = null;
