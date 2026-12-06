import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/energy_service.dart';
import '../../support/consumer_test_harness.dart';
import 'package:roy_casual_kit/core/utils/fake_clock.dart';

void main() {
  test('consumer example: refill energy without waiting', () async {
    await setupConsumerTest();
    final clock = FakeClock();
    addTearDown(clock.dispose);
    final energy = EnergyService(maxEnergy: 2);
    energy.consumeEnergy(2);
    expect(energy.currentEnergy, 0);
    clock.advance(const Duration(minutes: 31));
    expect(energy.currentEnergy, 1);
    await energy.debugPendingSaves;
  });
}
