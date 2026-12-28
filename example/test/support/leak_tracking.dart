import 'package:get/get.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:roy_casual_kit/core/storage_service.dart';

/// Turns leak tracking on for the test file that calls it from `main()`.
///
/// Each test file runs in its own isolate, so this stays per file. It is
/// opt-in because tracking the Flame/Arena tests makes them far slower and
/// they leak inside Flame itself (see AOS17-08).
///
/// [ignoredNotDisposed] maps a class name to the exact number of leaks of it
/// that a library outside this repo is known to leave behind; one more than
/// that count still fails the file.
void enableLeakTracking({Map<String, int?> ignoredNotDisposed = const {}}) {
  LeakTesting.settings = LeakTesting.settings.withIgnored(
    notDisposed: ignoredNotDisposed,
  );
  LeakTesting.enable();
}

/// GetX teardown for tests. `Get.reset()` alone only clears the registry and
/// never calls `onClose()`, so the notifiers a `StorageService` owns stay
/// undisposed; deleting it first releases them.
Future<void> resetGet() async {
  await Get.delete<StorageService>(force: true);
  Get.reset();
}

/// What GetX left undisposed in a test file that pushes ONE route with
/// `Get.to`, measured with creation stack traces: a `ValueNotifier<String?>`
/// from `GetPageRouteTransitionMixin.didChangePrevious` and two
/// `CurvedAnimation`s from `buildPageTransitions` (get 4.7.3). A file that
/// pushes N routes was measured at N and 2N; pass its own numbers.
const getxRouteLeaks = <String, int?>{
  'ValueNotifier<String?>': 1,
  'CurvedAnimation': 2,
};
