import 'dart:async';

import 'cloud_save_provider.dart';
import 'offline_outbox_service.dart';

/// What the next call to a conditioned provider does: `ok` completes normally,
/// `fail` throws a [TransportError] at once, `hang` never completes (only a
/// caller-side timeout ends it) and `slow` completes only after the test calls
/// [NetworkScript.release]. Consumed in order; once the script is exhausted the
/// provider behaves as `ok`.
enum NetStep {
  /// Completes normally.
  ok,

  /// Throws a transport error right away (dropped connection, DNS failure).
  fail,

  /// Never completes (a hung socket); only a caller-side timeout ends it.
  hang,

  /// Completes, but only after a caller-controlled gate: see `release`.
  slow,
}

/// A scripted, deterministic stand-in for the network, for tests of an app's
/// own offline, retry and sync handling.
///
/// Nothing here sleeps or reads a real clock: "latency" is a `Completer` the
/// test releases, so tests assert ordering instead of waiting. It needs no
/// test library, so it can sit in an app's own test helpers.
class NetworkScript {
  NetworkScript([Iterable<NetStep> steps = const []]) : _steps = List.of(steps);

  final List<NetStep> _steps;

  /// How many calls reached the provider (every call counts, even failures).
  int calls = 0;

  /// Completers of calls currently parked on [NetStep.slow].
  final List<Completer<void>> parked = [];

  /// Pass a [NetStep] only if one is left; otherwise [NetStep.ok].
  NetStep next() {
    calls++;
    return _steps.isEmpty ? NetStep.ok : _steps.removeAt(0);
  }

  /// Applies the next step: returns normally, throws, hangs or parks.
  Future<void> apply(String what) async {
    switch (next()) {
      case NetStep.ok:
        return;
      case NetStep.fail:
        throw TransportError('$what: connection dropped');
      case NetStep.hang:
        await Completer<void>().future;
      case NetStep.slow:
        final gate = Completer<void>();
        parked.add(gate);
        await gate.future;
    }
  }

  /// Releases the oldest parked [NetStep.slow] call. Throws [StateError] when
  /// nothing is parked, so a test that releases too early fails clearly.
  void release() {
    if (parked.isEmpty) {
      throw StateError('release() called with no NetStep.slow call parked');
    }
    parked.removeAt(0).complete();
  }
}

/// The error a [NetStep.fail] step throws, standing in for a dropped
/// connection or a DNS failure.
class TransportError implements Exception {
  TransportError(this.message);
  final String message;

  @override
  String toString() => 'TransportError($message)';
}

/// A [CloudSaveProvider] whose `download`/`upload` follow a [NetworkScript],
/// holding the "server" copy in [remote] and every payload that reached it in
/// [uploaded].
class ConditionedCloudSaveProvider implements CloudSaveProvider {
  ConditionedCloudSaveProvider({
    NetworkScript? download,
    NetworkScript? upload,
    this.remote,
  }) : downloadScript = download ?? NetworkScript(),
       uploadScript = upload ?? NetworkScript();

  final NetworkScript downloadScript;
  final NetworkScript uploadScript;

  /// What the "server" holds; `upload` replaces it, `download` returns it.
  Map<String, Object?>? remote;

  /// Every payload that reached the server, in arrival order.
  final List<Map<String, Object?>> uploaded = [];

  @override
  Future<void> signIn() async {}

  @override
  Future<Map<String, Object?>?> download() async {
    await downloadScript.apply('download');
    return remote;
  }

  @override
  Future<void> upload(Map<String, Object?> data) async {
    await uploadScript.apply('upload');
    uploaded.add(Map.of(data));
    remote = Map.of(data);
  }
}

/// An uploader for `OfflineOutboxService` that follows a [NetworkScript] and
/// records what the "server" saw, so tests can assert order and duplicates. Pass
/// its `call` as the outbox's uploader.
class ConditionedOutboxUploader {
  ConditionedOutboxUploader([NetworkScript? script])
    : script = script ?? NetworkScript();

  final NetworkScript script;

  /// `idempotencyKey` of every upload that was ACKed by the server, in order.
  final List<String> acked = [];

  Future<SyncOutcome> call(
    Map<String, Object?> payload,
    String idempotencyKey,
  ) async {
    await script.apply('outbox upload $idempotencyKey');
    acked.add(idempotencyKey);
    return const SyncAck();
  }
}
