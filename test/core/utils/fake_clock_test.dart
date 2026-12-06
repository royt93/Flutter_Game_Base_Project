import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/core/energy_service.dart';
import 'package:roy_casual_kit/core/storage_service.dart';
import 'package:roy_casual_kit/core/utils/clamped_clock.dart';
import 'package:roy_casual_kit/core/utils/fake_clock.dart';

import '../../support/owned_storage.dart';

void main() {
  tearDown(() {
    setDebugTimeOffsetMs(0);
    Get.reset();
  });

  group('FakeClock', () {
    test('starts at no offset and advance adds to what the clamp sees', () {
      final clock = FakeClock();
      addTearDown(clock.dispose);
      expect(debugTimeOffsetMs, 0);
      clock.advance(const Duration(hours: 2));
      expect(debugTimeOffsetMs, const Duration(hours: 2).inMilliseconds);
      clock.advance(const Duration(minutes: 30));
      expect(
        debugTimeOffsetMs,
        const Duration(hours: 2, minutes: 30).inMilliseconds,
      );
      expect(clock.elapsed, const Duration(hours: 2, minutes: 30));
    });

    test('nowMsClamped moves forward by exactly the advanced time', () async {
      final storage = await ownedStorage();
      final clock = FakeClock();
      addTearDown(clock.dispose);
      final before = nowMsClamped(storage);
      clock.advance(const Duration(hours: 5));
      final after = nowMsClamped(storage);
      expect(after - before, greaterThanOrEqualTo(5 * 3600 * 1000));
      expect(after - before, lessThan(5 * 3600 * 1000 + 5000));
    });

    test('advance rejects a negative duration and changes nothing', () {
      final clock = FakeClock();
      addTearDown(clock.dispose);
      clock.advance(const Duration(minutes: 1));
      expect(
        () => clock.advance(const Duration(seconds: -1)),
        throwsArgumentError,
      );
      expect(clock.elapsed, const Duration(minutes: 1));
    });

    test('a zero advance is allowed and changes nothing', () {
      final clock = FakeClock();
      addTearDown(clock.dispose);
      clock.advance(Duration.zero);
      expect(debugTimeOffsetMs, 0);
    });

    test('reset puts the offset back to zero', () {
      final clock = FakeClock();
      addTearDown(clock.dispose);
      clock.advance(const Duration(days: 3));
      clock.reset();
      expect(debugTimeOffsetMs, 0);
      expect(clock.elapsed, Duration.zero);
    });

    test('dispose resets the offset so it cannot leak into the next test', () {
      final clock = FakeClock();
      clock.advance(const Duration(days: 1));
      expect(debugTimeOffsetMs, isNot(0));
      clock.dispose();
      expect(debugTimeOffsetMs, 0);
    });

    test('use after dispose is a StateError, not a silent no-op', () {
      final clock = FakeClock()..dispose();
      expect(() => clock.advance(const Duration(hours: 1)), throwsStateError);
      expect(clock.reset, throwsStateError);
    });

    test('a late second dispose does not disturb the next clock', () {
      // If dispose were not idempotent, the stale clock's second call would
      // free the slot and zero the offset under the clock that replaced it.
      final stale = FakeClock()..dispose();
      final current = FakeClock();
      addTearDown(current.dispose);
      current.advance(const Duration(hours: 4));
      stale.dispose();
      expect(debugTimeOffsetMs, const Duration(hours: 4).inMilliseconds);
      expect(FakeClock.new, throwsStateError, reason: 'slot is still taken');
    });

    test('a second clock is refused while one is active', () {
      final first = FakeClock();
      addTearDown(first.dispose);
      expect(FakeClock.new, throwsStateError);
      first.dispose();
      final second = FakeClock();
      addTearDown(second.dispose);
      expect(second.elapsed, Duration.zero);
    });

    test('a clock created after a dirty offset starts from zero', () {
      setDebugTimeOffsetMs(999999);
      final clock = FakeClock();
      addTearDown(clock.dispose);
      expect(debugTimeOffsetMs, 0);
    });
  });

  group('consumer example: a time system tested in a few lines', () {
    test('EnergyService refills one heart after the refill interval', () async {
      Get.put<StorageService>(await ownedStorage(), permanent: true);
      final clock = FakeClock();
      addTearDown(clock.dispose);
      final energy = EnergyService(
        maxEnergy: 3,
        refillInterval: const Duration(minutes: 30),
      );
      energy.consumeEnergy(3);
      expect(energy.currentEnergy, 0);
      clock.advance(const Duration(minutes: 29));
      expect(energy.currentEnergy, 0);
      clock.advance(const Duration(minutes: 2));
      expect(energy.currentEnergy, 1);
      await energy.debugPendingSaves;
    });
  });
}
