import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/consumer_contract_test_kit.dart';
import 'package:roy_casual_kit/core/kit_bootstrap.dart';
import 'package:roy_casual_kit/core/storage_service.dart';

/// Stands up a [RoyCasualKitTestFixture] for one test and registers cleanup
/// before returning. Consumer tests call
/// `final storage = await setupConsumerTest(tester);` and then exercise their
/// real services against `StorageService.to` without configuring plugins or
/// real preferences.
Future<StorageService> setupConsumerTest() async {
  final fixture = RoyCasualKitTestFixture();
  addTearDown(RoyCasualKit.resetForTesting);
  final result = await RoyCasualKit.initialize(config: fixture.config);
  if (result.errors.isNotEmpty) {
    throw StateError('Consumer test bootstrap failed: ${result.errors}');
  }
  return StorageService.to;
}
