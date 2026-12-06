import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roy_casual_kit/core/conditioned_providers.dart';
import 'package:roy_casual_kit/core/plugin_adapter_conformance_suite.dart';

void main() {
  group('successful purchase', () {
    test(
      'default buy succeeds, owns the product and creates a receipt',
      () async {
        final fake = FakePurchaseSeam();
        expect(await fake.buy('gems'), isTrue);
        expect(fake.buyCalls, 1);
        expect(fake.isOwned('gems'), isTrue);
        expect(fake.lastReceipt, isNotNull);
        expect(fake.storeReceipts[fake.lastReceipt], 'gems');
        expect(fake.network.calls, 1);
      },
    );

    test(
      'buyResult=false behaves like a cancelled or declined purchase',
      () async {
        final fake = FakePurchaseSeam(buyResult: false);
        expect(await fake.buy('gems'), isFalse);
        expect(fake.isOwned('gems'), isFalse);
        expect(fake.storeReceipts, isEmpty);
        expect(fake.lastReceipt, isNull);
        expect(fake.buyCalls, 1);
      },
    );

    test('onBuy can decide success per product', () async {
      final fake = FakePurchaseSeam(onBuy: (id) async => id == 'good');
      expect(await fake.buy('good'), isTrue);
      expect(await fake.buy('bad'), isFalse);
      expect(fake.isOwned('good'), isTrue);
      expect(fake.isOwned('bad'), isFalse);
    });

    test('each successful purchase has a distinct receipt id', () async {
      final fake = FakePurchaseSeam();
      await fake.buy('gems');
      final first = fake.lastReceipt;
      await fake.buy('gems');
      expect(fake.storeReceipts, hasLength(2));
      expect(fake.lastReceipt, isNot(first));
    });
  });

  group('scripted network', () {
    test('buy fails without owning when the network fails', () async {
      final fake = FakePurchaseSeam(network: NetworkScript([NetStep.fail]));
      await expectLater(fake.buy('gems'), throwsA(isA<TransportError>()));
      expect(fake.buyCalls, 1);
      expect(fake.isOwned('gems'), isFalse);
      expect(fake.storeReceipts, isEmpty);
    });

    test('a lost confirmation can still leave a store receipt', () async {
      final fake = FakePurchaseSeam(
        network: NetworkScript([NetStep.fail]),
        chargeEvenIfBuyThrows: true,
      );
      await expectLater(fake.buy('gems'), throwsA(isA<TransportError>()));
      expect(
        fake.isOwned('gems'),
        isFalse,
        reason: 'app never got confirmation',
      );
      expect(fake.storeReceipts.values, ['gems'], reason: 'store charged');
      expect(fake.lastReceipt, isNull);
    });

    test('slow buy parks until the test releases it', () async {
      final fake = FakePurchaseSeam(network: NetworkScript([NetStep.slow]));
      var done = false;
      final pending = fake.buy('gems').then((value) => done = value);
      await Future<void>.delayed(Duration.zero);
      expect(fake.network.parked, hasLength(1));
      expect(done, isFalse);
      fake.script.release();
      await pending;
      expect(done, isTrue);
      expect(fake.isOwned('gems'), isTrue);
    });

    test(
      'hang stays pending until caller timeout (then may be abandoned)',
      () async {
        final fake = FakePurchaseSeam(network: NetworkScript([NetStep.hang]));
        var done = false;
        fake.buy('gems').then((_) => done = true);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(done, isFalse);
        expect(fake.buyCalls, 1);
      },
    );
  });

  group('restore and restart', () {
    test('restore reports store receipts as unfinished and owned', () async {
      final fake = FakePurchaseSeam(initiallyOwned: {'lifetime'});
      await fake.buy('consumable');
      fake.restartApp();
      expect(fake.isOwned('lifetime'), isFalse);
      expect(fake.isOwned('consumable'), isFalse);
      expect(fake.lastReceipt, isNull);
      await fake.restorePurchases();
      expect(fake.isOwned('lifetime'), isTrue);
      expect(fake.isOwned('consumable'), isTrue);
      expect(fake.unfinished, hasLength(2));
      expect(
        fake.unfinished.map((e) => e.$2),
        containsAll(['lifetime', 'consumable']),
      );
      expect(fake.restoreCalls, 1);
    });

    test('scripted restore failure does not change app entitlements', () async {
      final fake = FakePurchaseSeam(
        initiallyOwned: {'lifetime'},
        network: NetworkScript([NetStep.fail]),
      );
      await expectLater(
        fake.restorePurchases(),
        throwsA(isA<TransportError>()),
      );
      expect(fake.isOwned('lifetime'), isTrue);
      expect(fake.unfinished, isEmpty);
      expect(fake.restoreCalls, 1);
    });

    test(
      'restore callback can be held pending then released by the test',
      () async {
        final gate = Completer<void>();
        final fake = FakePurchaseSeam(onRestore: () => gate.future);
        var done = false;
        final restore = fake.restorePurchases().then((_) => done = true);
        await Future<void>.delayed(Duration.zero);
        expect(done, isFalse);
        expect(fake.restoreCalls, 1);
        gate.complete();
        await restore;
        expect(done, isTrue);
      },
    );
  });

  test('FakePurchaseSeam passes the adapter conformance suite', () async {
    final report = await PluginAdapterConformanceSuite.verifyPurchaseSeam(
      FakePurchaseSeam(),
    );
    expect(report.passed, isTrue, reason: report.failures.join(', '));
  });
}
