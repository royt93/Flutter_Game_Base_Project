import 'dart:convert';

import 'package:get/get.dart';

import 'storage_service.dart';
import 'utils/async_action_guard.dart';
import 'utils/sdk_result.dart';

/// On-device balance ledger for a game's soft/hard currencies, persisted in
/// [StorageService].
///
/// [earn] and [trySpend] take a `transactionId`: replaying an id that was
/// already applied returns the current balance without applying it twice, so a
/// retry after a crash or timeout is safe (the last 200 ids are remembered).
/// [batchTransaction] applies several currencies all-or-nothing. A balance can
/// never go below 0 or above 2,147,483,647; breaking that returns an
/// [SdkFailure] with `validation` and changes nothing. Writes are serialized so
/// two concurrent calls cannot interleave.
///
/// This only records balances. Verifying a purchase with a store is the job of
/// a `PurchaseSeam` adapter plus `PurchaseLedgerService`, not this class.
class EconomyWallet extends GetxService {
  EconomyWallet({
    required this.storage,
    AsyncActionGuard? guard,
    String? storageKey,
  }) : _guard = guard ?? AsyncActionGuard(),
       _key = storageKey ?? StorageKeys.economyWalletV1 {
    // BUG-40: hydrate here too, not only in onInit() — onInit() only runs
    // when this service is registered via Get.put/Get.lazyPut. A caller
    // that constructs it directly (a local helper, a test, a consumer app
    // that doesn't go through RoyCasualKit.initialize) would otherwise see
    // an empty wallet even when storage already has a saved balance.
    _hydrate();
    // BUG-117: also here, for the same reason: a directly constructed wallet
    // never gets onInit(), but a restore or erase must still reach it.
    storage.replaceEpoch.addListener(_onStorageReplaced);
  }
  final StorageService storage;
  final AsyncActionGuard _guard;
  final balances = <String, int>{}.obs;
  // Bounded FIFO of recently-processed transaction ids — a plain List (not
  // a fancier LRU) is the simplest structure that satisfies "don't grow
  // unboundedly", same posture as ReplayRecorder's ring buffer (IDEA-42).
  // Persisted alongside `balances` (see `_hydrate`/`_apply`) so idempotency
  // survives a restart: without this, a store replaying an already-applied
  // receipt after the app was killed would double-apply it.
  final _transactions = <String>[];
  static const _transactionsCapacity = 200;

  // ENH-73: instance field (was `static const`) so 2 instances can point
  // at 2 independent wallets — e.g. 1 per SaveSlotManager slot via its
  // `keyFor(slotId, suffix)` (same pattern ENH-69/71 used for the other 7
  // per-player services). Defaulting to the same literal every prior
  // release used keeps an existing consumer app's save reading exactly the
  // same table it always did.
  final String _key;

  /// Gets the instance if already registered (safe to call from
  /// game/widget tests).
  static EconomyWallet? get maybe =>
      Get.isRegistered<EconomyWallet>() ? Get.find<EconomyWallet>() : null;

  @override
  void onInit() {
    super.onInit();
    _hydrate();
  }

  @override
  void onClose() {
    storage.replaceEpoch.removeListener(_onStorageReplaced);
    super.onClose();
  }

  // BUG-117: a restore or erase rewrote storage behind this service's back;
  // reload so the next earn/spend does not write the stale copy back.
  void _onStorageReplaced() => _hydrate();

  void _hydrate() {
    final raw = storage.getString(_key);
    if (raw == null) {
      balances.clear();
      _transactions.clear();
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;

      // ENH-62: the new format wraps balances under a 'balances' key; the
      // OLD format (before this change) WAS the balances map itself, so
      // whether that key is present is exactly how the two are told apart
      // — a save from before this change has no 'balances' key at all.
      final rawBalances = decoded.containsKey('balances')
          ? decoded['balances']
          : decoded;
      if (rawBalances is Map) {
        final next = <String, int>{};
        for (final entry in rawBalances.entries) {
          if (entry.key is String &&
              entry.value is int &&
              (entry.value as int) >= 0) {
            next[entry.key as String] = entry.value as int;
          }
        }
        balances.assignAll(next);
      }

      // A missing key (old format) or a wrong-typed value (corrupt) both
      // fall back to "no transactions known" rather than throwing — worst
      // case a single already-applied transaction gets re-applied once
      // right after this migration, never a crash or a lost balance read.
      final rawTransactions = decoded['transactions'];
      if (rawTransactions is List) {
        _transactions
          ..clear()
          ..addAll(rawTransactions.whereType<String>());
      }
    } catch (_) {
      balances.clear();
    }
  }

  int balanceOf(String currency) => balances[currency] ?? 0;

  /// Adds [amount] (must be > 0) of [currency]. A zero or negative amount is
  /// rejected with [SdkFailure] (validation) instead of flipping the direction
  /// of the transaction (BUG-116).
  Future<SdkResult<int>> earn({
    required String currency,
    required int amount,
    required String transactionId,
  }) => amount <= 0
      ? Future.value(_invalidAmount)
      : _apply(currency, amount, transactionId);

  /// Spends [amount] (must be > 0) of [currency] if the balance allows it. A
  /// zero or negative amount is rejected with [SdkFailure] (validation): a
  /// negative one used to ADD that many units through the spend API (BUG-116).
  Future<SdkResult<int>> trySpend({
    required String currency,
    required int amount,
    required String transactionId,
  }) => amount <= 0
      ? Future.value(_invalidAmount)
      : _apply(currency, -amount, transactionId);

  static const SdkResult<int> _invalidAmount = SdkFailure(
    kind: SdkErrorKind.validation,
    message: 'Invalid wallet transaction: amount must be greater than 0',
  );

  Future<SdkResult<int>> _apply(
    String currency,
    int delta,
    String transactionId,
  ) => _guard.runExclusive('wallet', () async {
    if (currency.isEmpty || transactionId.isEmpty || delta == 0) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'Invalid wallet transaction',
      );
    }
    if (_transactions.contains(transactionId)) {
      return SdkSuccess(balanceOf(currency));
    }
    final current = balanceOf(currency);
    final next = current + delta;
    if (next < 0 || next > 0x7fffffff) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'Insufficient or invalid balance',
      );
    }
    final snapshot = {...balances, currency: next};
    final nextTransactions = [..._transactions, transactionId];
    if (nextTransactions.length > _transactionsCapacity) {
      nextTransactions.removeRange(
        0,
        nextTransactions.length - _transactionsCapacity,
      );
    }
    try {
      await storage.setString(
        _key,
        jsonEncode({'balances': snapshot, 'transactions': nextTransactions}),
      );
      balances.assignAll(snapshot);
      _transactions
        ..clear()
        ..addAll(nextTransactions);
      return SdkSuccess(next);
    } catch (error, stack) {
      return SdkFailure(
        kind: SdkErrorKind.storage,
        message: 'Wallet could not be saved',
        cause: error,
        stackTrace: stack,
      );
    }
  });

  /// Applies every currency delta in [deltas] atomically — either ALL of
  /// them take effect (one combined balance update, one disk write) or
  /// NONE do (BUG-90). Built for `PrestigeService.prestige()`'s "reset N
  /// soft-reset currencies, then grant 1 meta currency" sequence, which
  /// used to be N+1 separate [_apply] transactions — any one of them
  /// failing partway (storage error, process kill) left some currencies
  /// already reset with no relic grant, an inconsistent state [_apply]'s
  /// single-currency transaction has no way to avoid on its own.
  ///
  /// Validates every resulting balance (same `[0, 0x7fffffff]` bound
  /// [_apply] enforces) BEFORE mutating anything — a single currency
  /// that would go negative or overflow fails the whole batch with no
  /// balance changed at all, not just that one currency.
  ///
  /// [transactionId] makes the whole batch idempotent the same way a
  /// single [_apply] call is: retrying the same id after an app restart
  /// (or a caller's own retry-on-timeout policy) is a safe no-op rather
  /// than double-applying every delta a second time.
  Future<SdkResult<void>> batchTransaction({
    required Map<String, int> deltas,
    required String transactionId,
  }) => _guard.runExclusive('wallet', () async {
    if (deltas.isEmpty || transactionId.isEmpty) {
      return const SdkFailure(
        kind: SdkErrorKind.validation,
        message: 'Invalid batch wallet transaction',
      );
    }
    if (_transactions.contains(transactionId)) {
      return const SdkSuccess<void>(null);
    }

    final snapshot = {...balances};
    for (final entry in deltas.entries) {
      if (entry.key.isEmpty) {
        return const SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'Invalid batch wallet transaction',
        );
      }
      final next = (snapshot[entry.key] ?? 0) + entry.value;
      if (next < 0 || next > 0x7fffffff) {
        return const SdkFailure(
          kind: SdkErrorKind.validation,
          message: 'Insufficient or invalid balance',
        );
      }
      snapshot[entry.key] = next;
    }

    final nextTransactions = [..._transactions, transactionId];
    if (nextTransactions.length > _transactionsCapacity) {
      nextTransactions.removeRange(
        0,
        nextTransactions.length - _transactionsCapacity,
      );
    }
    try {
      await storage.setString(
        _key,
        jsonEncode({'balances': snapshot, 'transactions': nextTransactions}),
      );
      balances.assignAll(snapshot);
      _transactions
        ..clear()
        ..addAll(nextTransactions);
      return const SdkSuccess<void>(null);
    } catch (error, stack) {
      return SdkFailure(
        kind: SdkErrorKind.storage,
        message: 'Wallet could not be saved',
        cause: error,
        stackTrace: stack,
      );
    }
  });
}
