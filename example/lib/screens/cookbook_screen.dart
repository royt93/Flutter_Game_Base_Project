import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:roy_casual_kit/roy_casual_kit.dart';

/// Live demo for every core service NOT already exercised by another
/// example screen (Settings/WidgetShowcase/GameDemo already cover
/// StorageService, LocaleService, AudioManager, NeonTheme, EconomyWallet,
/// RewardTransactionPipeline, PlayerProgressionService, InventoryService,
/// EnergyService, DailyLoginService, AchievementService,
/// LocalScoreboardService, PurchaseLedgerService, SaveSlotManager,
/// ConsentStateService, ExperimentBucketingService, OnboardingCoordinatorService,
/// PersistentCooldownService, ConnectivityCoordinator, DeepLinkCommandRouter,
/// AppSessionTracker, PlatformCapabilityRegistry, OfflineOutboxService,
/// ReminderService, CrashReporter, GameSessionController, and save_integrity
/// via `BackupRestorePanel`). Each tile below fires one real call and shows
/// its real result in a `ToastBanner` — not a mockup.
///
/// `tool/*_check.dart` CLI gates (Dev/CI tooling) and the pure formatting
/// helpers under `lib/core/utils/` (Utilities) have no in-app UI to demo —
/// see the README Cookbook section for those instead.
class CookbookScreen extends StatefulWidget {
  const CookbookScreen({super.key, this.remoteContentBundle});

  /// Test-only seam: `RemoteConfigService` is registered via the usual
  /// `Get.put`/`.maybe` pattern below (a test can pre-register its own
  /// instance with a fake `AssetBundle` before pumping), but
  /// `RemoteContentPack` below isn't GetX-registered — this is its
  /// equivalent injection point, so a test never has to touch the real
  /// `rootBundle`.
  final AssetBundle? remoteContentBundle;

  @override
  State<CookbookScreen> createState() => _CookbookScreenState();
}

class _CookbookScreenState extends State<CookbookScreen> {
  late final RemoteConfigService _remoteConfig;
  late final RemoteContentPack<Map<String, Object?>> _seasonEventPack;
  late final RemoteContentPack<Map<String, Object?>> _historyPack;
  late final GameSessionController _timelineSession;
  late final RemoteKillSwitchController _killSwitch;
  late final AppVersionGateController _versionGate;
  late final SeasonEventService _seasonEvents;
  late final DailyQuestService _quests;
  late final CheckpointCoordinator _checkpoints;
  late final SdkEventSchemaRegistry _schemas;
  late final SdkHealthReport _health;
  late final DiagnosticsExportBundle _diagnostics;
  late final GameTimeController _gameTime;
  late final HapticChoreographer _haptics;
  late final AssetPreloadCoordinator _preloader;
  late final PerformanceTierService _performanceTier;
  late final LeaderboardSyncCoordinator _leaderboardSync;

  int _checkpointCounter = 0;

  @override
  void initState() {
    super.initState();
    _remoteConfig =
        RemoteConfigService.maybe ??
        Get.put(
          RemoteConfigService(
            assetPath: 'assets/remote_config/remote_config_defaults.json',
          ),
          permanent: true,
        );
    _seasonEventPack = RemoteContentPack<Map<String, Object?>>.withCache(
      assetPath: 'assets/remote_config/season_event_defaults.json',
      schemaVersion: 1,
      fromJson: (json) => json,
      bundle: widget.remoteContentBundle,
      // ENH-94: demo-only cache key — this screen constructs a fresh
      // RemoteContentPack every time it's opened (not GetX-registered, see
      // widget.remoteContentBundle's own doc comment), so without a durable
      // cache a verified fetch's content never survives navigating away and
      // back, let alone an app restart.
      storage: StorageService.to,
      cacheKey: 'cookbook_season_event_pack_cache_v1',
    );
    // ENH-96: separate pack instance so the content-history/rollback demo
    // below doesn't share state with the plain `.withCache` demo above —
    // same "fresh instance per screen open, same reason" posture as
    // `_seasonEventPack`'s own doc comment.
    _historyPack = RemoteContentPack<Map<String, Object?>>.withHistory(
      assetPath: 'assets/remote_config/season_event_defaults.json',
      schemaVersion: 1,
      fromJson: (json) => json,
      bundle: widget.remoteContentBundle,
      storage: StorageService.to,
      cacheKey: 'cookbook_history_pack_cache_v1',
      contentSecret: 'cookbook_demo_secret',
      historyCapacity: 5,
    );
    // ENH-96: separate session instance (not GetX-registered) so the
    // timeline/export demo below doesn't interfere with any real
    // `GameSessionController` the consuming app may already have running
    // (e.g. GameDemoScreen's own session).
    _timelineSession = GameSessionController.withTimeline(
      hookName: 'cookbook_timeline_demo',
      allowedMetadataKeys: {'combo'},
    );
    _killSwitch =
        RemoteKillSwitchController.maybe ??
        Get.put(
          RemoteKillSwitchController(remoteConfig: _remoteConfig),
          permanent: true,
        );
    _versionGate =
        AppVersionGateController.maybe ??
        Get.put(
          AppVersionGateController(remoteConfig: _remoteConfig),
          permanent: true,
        );
    _seasonEvents =
        SeasonEventService.maybe ??
        Get.put(SeasonEventService(), permanent: true);
    _quests =
        DailyQuestService.maybe ??
        Get.put(DailyQuestService(), permanent: true);
    _checkpoints =
        CheckpointCoordinator.maybe ??
        Get.put(
          CheckpointCoordinator(storage: StorageService.to),
          permanent: true,
        );
    _checkpoints.registerParticipant(
      'cookbook_counter',
      snapshot: () => _checkpointCounter,
      restore: (data) => _checkpointCounter = data as int? ?? 0,
    );
    _schemas = SdkEventSchemaRegistry()
      ..register(
        EventSchema(
          name: 'cookbook_demo_event',
          version: 1,
          params: {
            'source': EventParamSchema(
              type: EventParamType.string,
              required: true,
            ),
          },
        ),
      );
    _health = SdkHealthReport()..registerAll(defaultHealthCollectors());
    _diagnostics = DiagnosticsExportBundle();
    _gameTime = GameTimeController();
    _haptics = HapticChoreographer();
    _preloader = AssetPreloadCoordinator(
      loader: (item) async =>
          Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    // ENH-80: reuse the REAL instance main.dart's bootstrap already
    // registered (the `performance` module) — same `.maybe ?? Get.put`
    // pattern as _remoteConfig/_killSwitch above, so this demo exercises
    // the exact tracker AuroraBgLayer/NeonAuraLayer would check, not a
    // separate throwaway one.
    _performanceTier =
        PerformanceTierService.maybe ??
        Get.put(PerformanceTierService(), permanent: true);

    if (!Get.isRegistered<PurchaseSeam>()) {
      Get.put<PurchaseSeam>(FakePurchaseSeam(), permanent: true);
    }
    if (!Get.isRegistered<CloudSaveProvider>()) {
      Get.put<CloudSaveProvider>(FakeCloudSaveProvider(), permanent: true);
    }
    if (!Get.isRegistered<SecureStorageAdapter>()) {
      Get.put<SecureStorageAdapter>(
        FakeSecureStorageAdapter(),
        permanent: true,
      );
    }
    // FEAT-87: reuse the SAME LocalScoreboardService instance
    // WidgetShowcaseScreen's LeaderboardList demo already registered, same
    // reasoning as `_performanceTier` above — this demo exercises the real
    // shared instance, not a throwaway one.
    if (!Get.isRegistered<LeaderboardSyncSeam>()) {
      Get.put<LeaderboardSyncSeam>(_FakeLeaderboardSyncSeam(), permanent: true);
    }
    _leaderboardSync = LeaderboardSyncCoordinator(
      local:
          LocalScoreboardService.maybe ??
          Get.put(LocalScoreboardService(), permanent: true),
    );
  }

  // BUG-64: `registerParticipant`'s `snapshot`/`restore` closures both
  // capture `this` (read/write `_checkpointCounter`). `_checkpoints` is a
  // `permanent: true` GetxService that outlives this screen — without
  // unregistering here, closing this screen for good (never reopened)
  // leaves those closures in `_checkpoints`' map forever, referencing a
  // disposed State: a real `requestCheckpoint()` call from anywhere else
  // in the app would keep invoking them, reading/writing a field on a
  // screen that isn't even shown.
  @override
  void dispose() {
    _checkpoints.removeParticipant('cookbook_counter');
    super.dispose();
  }

  void _toast(String message) {
    if (!mounted) return;
    ToastBanner.show(context, message: message);
  }

  Future<void> _run(String label, FutureOr<String> Function() action) async {
    try {
      final result = await action();
      _toast('$label: $result');
    } catch (e) {
      _toast('$label failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NeonBg(
        // ENH-80: `aurora: true` stacks a real `AuroraBgLayer`
        // (`ShaderTickerLayerState`) on top of the background — the same
        // mechanism that checks `PerformanceTierService.maybe` and reacts
        // live to tier changes. Without this, nothing in `example/` ever
        // actually exercised that connection (a `null` service was always
        // treated as "stay high tier forever").
        aurora: true,
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'Cookbook', onBack: Get.back),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(NeonTheme.s16),
                  children: [
                    _section('Storage & save data', [
                      _tile('VersionedJsonStore — save + load', () async {
                        final store = VersionedJsonStore<Map<String, Object?>>(
                          storage: StorageService.to,
                          key: 'cookbook_versioned_demo',
                          schemaVersion: 1,
                          toJson: (m) => m,
                          fromJson: (j) => j,
                          migrate: (fromVersion, json) => json,
                        );
                        await store.save({
                          'demo': DateTime.now().millisecondsSinceEpoch,
                        });
                        final loaded = store.load();
                        return 'round-tripped: $loaded';
                      }),
                      _tile('Save backup — downgrade, then restore', () async {
                        const key = 'cookbook_backup_demo';
                        VersionedJsonStore<Map<String, Object?>> open(int v) =>
                            VersionedJsonStore<Map<String, Object?>>(
                              storage: StorageService.to,
                              key: key,
                              schemaVersion: v,
                              toJson: (m) => m,
                              fromJson: (j) => j,
                              migrate: (_, json) => json,
                            );
                        // A save written by a NEWER app (v3), then an older
                        // app (v2) saves over it: the newer save is set aside,
                        // not destroyed.
                        await StorageService.to.setString(
                          key,
                          '{"schemaVersion":3,"level":12}',
                        );
                        final older = open(2);
                        await older.save({'level': 1});
                        final kept = older.hasBackup;
                        // The player updates the app again (v3): restore it.
                        final newer = open(3);
                        final restored = await newer.restoreBackup();
                        return 'backed up: $kept, restored: $restored, '
                            'level=${newer.load()?['level']}';
                      }),
                      _tile(
                        'CheckpointCoordinator — request + restore',
                        () async {
                          _checkpointCounter++;
                          await _checkpoints.requestCheckpoint(critical: true);
                          final result = _checkpoints.restoreLatest();
                          return 'saved counter=$_checkpointCounter, restored=${result.value}';
                        },
                      ),
                      _tile(
                        // IDEA-66: ties 4 pieces that each already exist
                        // independently (save_integrity.dart's HMAC,
                        // SaveMigrationRegistry's multi-hop migration,
                        // VersionedJsonStore, CloudSaveProvider's conflict
                        // resolution from ENH-83) into ONE continuous
                        // flow, not 4 separate demos — see CLAUDE.md's
                        // "Unified save security story" note for why this
                        // combination (not any single piece) is the real
                        // differentiator.
                        'Unified save story: verify HMAC → migrate → sync '
                        '(differentiator demo)',
                        () async {
                          const secret = 'cookbook_unified_demo_secret';

                          // 1. An "old" V1 save, as it would arrive from
                          // disk/cloud — already signed at rest.
                          final oldSave = <String, Object?>{
                            'schemaVersion': 1,
                            'level': 5,
                          };
                          final signed = signExport(oldSave, secret);

                          // 2. Load & verify BEFORE trusting any of it —
                          // throws FormatException on a tampered/corrupt
                          // blob (not caught here on purpose: a real
                          // caller should refuse to import, not silently
                          // continue).
                          final verified = verifyAndStrip(signed, secret);

                          // 3. Bring the verified-but-stale save up to the
                          // current schema.
                          final registry = SaveMigrationRegistry(
                            currentVersion: 2,
                            steps: [
                              SaveMigrationStep(
                                fromVersion: 1,
                                toVersion: 2,
                                migrate: (j) => {
                                  ...j,
                                  'schemaVersion': 2,
                                  'gems': 0,
                                },
                              ),
                            ],
                          );
                          final migrated = registry.migrate(
                            verified['schemaVersion']! as int,
                            verified,
                          );

                          // 4. Persist it, then sync — simulating the
                          // cloud already holding a genuinely different
                          // value, so this demo actually exercises
                          // conflict resolution, not just a clean upload.
                          final store =
                              VersionedJsonStore<Map<String, Object?>>(
                                storage: StorageService.to,
                                key: 'cookbook_unified_save_demo',
                                schemaVersion: 2,
                                toJson: (m) => m,
                                fromJson: (j) => j,
                                migrate: (fromVersion, json) =>
                                    registry.migrate(fromVersion, json),
                              );
                          await store.save(migrated);

                          final cloudProvider = Get.find<CloudSaveProvider>();
                          await cloudProvider.upload({
                            ...migrated,
                            'level': 99,
                          });

                          var conflictOutcome = 'cookbook_sync_no_conflict'.tr;
                          await store.syncWith(
                            cloudProvider,
                            onConflict: (conflict) {
                              conflictOutcome = 'cookbook_sync_conflict'.trParams({
                                'local': '${conflict.local.value['level']}',
                                'cloud': '${conflict.cloud.value['level']}',
                              });
                              return VersionedSyncConflictResolution.preferCloud();
                            },
                          );

                          return '$conflictOutcome | final save: ${store.load()}';
                        },
                      ),
                      _tile(
                        'DisasterRecoverySaveExport — build + sign + preview',
                        () async {
                          final SaveSlotManager slots =
                              SaveSlotManager.maybe ??
                              Get.put<SaveSlotManager>(
                                SaveSlotManager(),
                                permanent: true,
                              );
                          final recovery = DisasterRecoverySaveExport(
                            storage: StorageService.to,
                            slotManager: slots,
                          );
                          final export = recovery.buildExport(
                            slotIds: slots
                                .listSlots()
                                .map((s) => s.id)
                                .toList(),
                            appVersion: kAppVersion,
                          );
                          if (export case SdkFailure(:final message)) {
                            return 'buildExport failed: $message';
                          }
                          final signed = recovery.sign(
                            export.value!,
                            'cookbook_demo_secret',
                          );
                          final preview = recovery.previewRestore(
                            signed,
                            'cookbook_demo_secret',
                          );
                          return 'export ok, restore preview valid=${preview.isSuccess}';
                        },
                      ),
                    ]),
                    _section('Economy & progression', [
                      _tile(
                        'OfflineProgressionService — claim idle earnings',
                        () async {
                          final OfflineProgressionService offline =
                              OfflineProgressionService.maybe ??
                              Get.put<OfflineProgressionService>(
                                OfflineProgressionService(),
                                permanent: true,
                              );
                          final earned = await offline.claim(0.5);
                          return 'earned ${earned.toStringAsFixed(2)} coins since last claim';
                        },
                      ),
                      _tile(
                        // FEAT-95: earns enough `coins` to cross the demo
                        // threshold, prestiges (soft-resets coins, grants
                        // `relics`), then shows `currentMultiplier` actually
                        // applied to a real `OfflineProgressionService.claim()`
                        // rate — the "integration" acceptance criterion
                        // (PrestigeService itself never touches
                        // OfflineProgressionService; the caller multiplies
                        // the rate it already owns).
                        'PrestigeService — accumulate + prestige + apply multiplier',
                        () async {
                          final EconomyWallet wallet =
                              EconomyWallet.maybe ??
                              Get.put<EconomyWallet>(
                                EconomyWallet(storage: StorageService.to),
                                permanent: true,
                              );
                          final PrestigeService prestige =
                              PrestigeService.maybe ??
                              Get.put<PrestigeService>(
                                PrestigeService(
                                  wallet: wallet,
                                  prestigeThreshold: 100,
                                ),
                                permanent: true,
                              );
                          await wallet.earn(
                            currency: 'coins',
                            amount: 100,
                            transactionId:
                                'cookbook_prestige_${DateTime.now().microsecondsSinceEpoch}',
                          );
                          if (!prestige.canPrestige()) {
                            return 'cookbook_prestige_threshold'.trParams({
                              'coins': '${wallet.balanceOf('coins')}',
                            });
                          }
                          await prestige.prestige();
                          final offline =
                              OfflineProgressionService.maybe ??
                              Get.put<OfflineProgressionService>(
                                OfflineProgressionService(),
                                permanent: true,
                              );
                          final earned = await offline.claim(
                            0.5 * prestige.currentMultiplier,
                          );
                          return 'cookbook_prestige_result'.trParams({
                            'relics': '${wallet.balanceOf('relics')}',
                            'multiplier': prestige.currentMultiplier.toStringAsFixed(2),
                            'earned': earned.toStringAsFixed(2),
                          });
                        },
                      ),
                      _tile(
                        'DailyQuestService — register + progress + claim',
                        () {
                          const questId = 'cookbook_win_1';
                          if (!_quests.isCompleted(questId)) {
                            _quests.register(questId, 1);
                            _quests.incrementProgress(questId, 1);
                          }
                          final claimed =
                              _quests.isCompleted(questId) &&
                                  !_quests.isClaimed(questId)
                              ? _quests.claim(questId)
                              : false;
                          return 'progress=${_quests.progressOf(questId)}, claimed=$claimed';
                        },
                      ),
                      _tile('PurchaseSeam — buy via your adapter', () async {
                        final seam = PurchaseSeam.maybe!;
                        final bought = await seam.buy('cookbook_demo_sku');
                        return 'bought=$bought, owns=${seam.isOwned('cookbook_demo_sku')}';
                      }),
                    ]),
                    _section('Live-ops & remote content', [
                      _tile('RemoteConfigService — init + read', () async {
                        await _remoteConfig.init();
                        final multiplier = _remoteConfig.getDouble(
                          'reward_multiplier',
                          fallback: 1.0,
                        );
                        return 'reward_multiplier=$multiplier (source: ${_remoteConfig.source.name})';
                      }),
                      _tile(
                        'RemoteContentPack — load asset + await refresh',
                        () async {
                          final content = await _seasonEventPack.load();
                          await _seasonEventPack.refreshed;
                          return 'loaded: $content';
                        },
                      ),
                      _tile(
                        // ENH-96: real verified-apply → newer-apply →
                        // explicit-rollback flow, not a static label — each
                        // tap genuinely advances `_historyPack`'s state.
                        // Shows ONLY diagnosticsSummary()'s metadata
                        // (schemaVersion/contentVersion/checksum/
                        // appliedAtMs/historyCount), never the content
                        // body, matching this feature's own privacy rule.
                        'RemoteContentPack.withHistory — verified apply + rollback',
                        () async {
                          await _historyPack.load();
                          await _historyPack.refreshed;
                          final before = _historyPack.currentContentVersion;

                          final envelope = signExport({
                            'id': 1,
                            'name': 'Winter Event v2',
                            'schemaVersion': 1,
                            'contentVersion': before + 1,
                          }, 'cookbook_demo_secret');
                          final newer =
                              RemoteContentPack<
                                Map<String, Object?>
                              >.withHistory(
                                assetPath:
                                    'assets/remote_config/season_event_defaults.json',
                                schemaVersion: 1,
                                fromJson: (json) => json,
                                bundle: widget.remoteContentBundle,
                                storage: StorageService.to,
                                cacheKey: 'cookbook_history_pack_cache_v1',
                                contentSecret: 'cookbook_demo_secret',
                                historyCapacity: 5,
                                fetchRemote: () async => envelope,
                              );
                          await newer.load();
                          await newer.refreshed;
                          final afterApply = newer.diagnosticsSummary();

                          final checksumToRestore =
                              newer.history.first.checksum;
                          final rollback = await newer.rollbackToChecksum(
                            checksumToRestore,
                          );
                          return 'applied v${afterApply['contentVersion']} '
                              '(history=${afterApply['historyCount']}) -> '
                              'rollback ${rollback.isSuccess ? 'OK' : 'FAILED'} '
                              'to v${newer.currentContentVersion}';
                        },
                      ),
                      _tile(
                        // ENH-96: real session transitions (not a static
                        // label) then exports the timeline — shows it
                        // contains an allowlisted metadata key but no
                        // PII/wall-clock/device identifier.
                        'GameSessionController.withTimeline — export outcome timeline',
                        () {
                          _timelineSession.restart();
                          _timelineSession.markReady();
                          _timelineSession.start();
                          _timelineSession.pause(GamePauseReason.user);
                          _timelineSession.resume(GamePauseReason.user);
                          _timelineSession.winWithMetadata({
                            'combo': 5,
                            'userId': 'dropped-by-blacklist',
                          });
                          final export = _timelineSession.exportTimeline();
                          return '${export.entries.length} entries, '
                              'durationMs=${export.durationMs}, '
                              'terminal=${export.terminalPhase?.name}, '
                              'metadata=${export.entries.last.metadata}';
                        },
                      ),
                      _tile('RemoteKillSwitchController — isKilled', () {
                        final killed = _killSwitch.isKilled(
                          'cookbook_demo_feature',
                        );
                        return 'cookbook_demo_feature killed=$killed';
                      }),
                      _tile('SeasonEventService — currentWindow', () {
                        final window = _seasonEvents.currentWindow(
                          'cookbook_demo_event',
                          length: const Duration(days: 7),
                          cooldown: const Duration(days: 21),
                        );
                        return 'active=${window.isActive}, ends=${window.end}';
                      }),
                    ]),
                    _section('Privacy, analytics & diagnostics', [
                      _tile(
                        'Consent-gated + sampled AnalyticsProvider stack',
                        () async {
                          final events = <String>[];
                          final sampler = PrivacyAwareAnalyticsSampler(
                            ConsentGatedAnalyticsProvider(
                              _RecordingAnalyticsProvider(events),
                            ),
                            defaultSamplingRate: 1.0,
                          );
                          ConsentStateService.maybe?.grant(
                            ConsentCategory.analytics,
                          );
                          sampler.logEvent('cookbook_demo_event', {
                            'source': 'cookbook',
                          });
                          return 'forwarded=${sampler.auditSnapshot.forwarded}, logged=$events';
                        },
                      ),
                      _tile('SdkEventSchemaRegistry — validate', () {
                        final result = _schemas.validate(
                          'cookbook_demo_event',
                          {'source': 'cookbook'},
                        );
                        return 'accepted=${result.accepted}, violations=${result.violations}';
                      }),
                      _tile('SdkHealthReport — collect', () async {
                        final report = await _health.collect();
                        return 'sections: ${(report['sections'] as Map).keys.join(', ')}';
                      }),
                      _tile('DiagnosticsExportBundle — build + sign', () async {
                        final bundle = await _diagnostics.build(
                          appVersion: kAppVersion,
                          health: _health,
                        );
                        final signed = _diagnostics.sign(
                          bundle,
                          'cookbook_demo_secret',
                        );
                        return 'built, signed=${signed.containsKey(checksumKey)}, truncated=${bundle['truncated']}';
                      }),
                    ]),
                    _section('Platform seams', [
                      _tile(
                        'CloudSaveProvider (fake adapter) — round trip',
                        () async {
                          final provider = Get.find<CloudSaveProvider>();
                          await provider.signIn();
                          await provider.upload({'demo': true});
                          final downloaded = await provider.download();
                          return 'round-tripped: $downloaded';
                        },
                      ),
                      _tile(
                        'LeaderboardSyncSeam (fake adapter) — submit + fetchTop',
                        () async {
                          await _leaderboardSync.submitScore(
                            'cookbook_weekly',
                            'CookbookPlayer',
                            777,
                          );
                          final top = await _leaderboardSync.fetchTop(
                            'cookbook_weekly',
                            limit: 3,
                          );
                          return 'top=${top.map((e) => '${e.playerLabel}:${e.score}').join(', ')}';
                        },
                      ),
                      _tile(
                        'AchievementSyncSeam (fake adapter) — merge by max',
                        () async {
                          final storage = StorageService(null);
                          try {
                            final service = AchievementService(
                              storage: storage,
                            )..register('cookbook_wins', 10);
                            service.incrementProgress('cookbook_wins', 3);
                            final seam = _FakeAchievementSyncSeam()
                              ..remote = {'cookbook_wins': 7};
                            final result = await AchievementSyncCoordinator(
                              service: service,
                              seam: seam,
                            ).sync();
                            return switch (result) {
                              SdkSuccess(:final value) =>
                                'raised=$value local=${service.progressOf('cookbook_wins')} pushed=${seam.remote}',
                              SdkFailure(:final message) => 'failed: $message',
                            };
                          } finally {
                            storage.onClose();
                          }
                        },
                      ),
                      _tile(
                        'SecureStorageAdapter (fake adapter) — round trip',
                        () async {
                          await SecureStorage.write(
                            'cookbook_demo_key',
                            'demo_value',
                          );
                          final read = await SecureStorage.read(
                            'cookbook_demo_key',
                          );
                          return 'read back: ${read.value}';
                        },
                      ),
                      _tile(
                        'PluginAdapterConformanceSuite — verify PurchaseSeam',
                        () async {
                          final report =
                              await PluginAdapterConformanceSuite.verifyPurchaseSeam(
                                PurchaseSeam.maybe!,
                                testProductId: 'cookbook_demo_sku',
                              );
                          return 'passed=${report.passed}${report.passed ? '' : ', failures=${report.failures}'}';
                        },
                      ),
                    ]),
                    _section('App/session infrastructure', [
                      _tile('AppVersionGateController — decisionFor', () async {
                        await _remoteConfig.init();
                        final decision = _versionGate.decisionFor(kAppVersion);
                        return 'decision=${decision.name}';
                      }),
                      _tile('GameTimeController — tick', () {
                        final steps = _gameTime.tick(0.016);
                        return 'tick(0.016s) -> $steps step(s), elapsed=${_gameTime.elapsed.value}';
                      }),
                      _tile(
                        // ENH-80: feeds a full windowSize (default 60) of
                        // slow (~33fps, below the default 40fps downgrade
                        // threshold) synthetic frames through the REAL
                        // service — exercises the exact hysteresis
                        // mechanism AuroraBgLayer/NeonAuraLayer check, live,
                        // through recordFrame()'s own documented testable
                        // seam (no fake SchedulerBinding needed).
                        'PerformanceTierService — feed synthetic slow frames (hysteresis)',
                        () {
                          final before = _performanceTier.tier.value;
                          for (var i = 0; i < 60; i++) {
                            _performanceTier.recordFrame(30);
                          }
                          return 'cookbook_perf_downgrade'.trParams({
                            'before': before.name,
                            'after': _performanceTier.tier.value.name,
                          });
                        },
                      ),
                      _tile('maybeRequestReview — happy-moment prompt', () async {
                        var shown = false;
                        final triggered = await maybeRequestReview(
                          recentWinStreak: 3,
                          showReview: () async => shown = true,
                          minWinStreak: 3,
                        );
                        return 'triggered=$triggered, showReview called=$shown';
                      }),
                      _tile('MemoryWatchdog — track + orphans + release', () {
                        final id = MemoryWatchdog.track(
                          WatchdogKind.subscription,
                          owner: 'CookbookScreen',
                          label: 'demoStream',
                        );
                        final orphans = MemoryWatchdog.orphans();
                        MemoryWatchdog.release(id);
                        return 'tracked id=$id, orphan count before release=${orphans.length}';
                      }),
                      _tile(
                        'AssetPreloadCoordinator — preload manifest',
                        () async {
                          final result = await _preloader.preload(const [
                            AssetManifestItem(
                              id: 'demo_asset',
                              kind: AssetKind.flutterAsset,
                              path: 'assets/audio/',
                            ),
                          ]);
                          return 'preload success=${result.isSuccess}, progress=${_preloader.progress}';
                        },
                      ),
                      _tile('RoyLifecycleCoordinator — registerHook', () {
                        RoyLifecycleCoordinator.maybe?.registerHook(
                          'cookbook_demo_hook',
                          (event) async =>
                              debugPrint('cookbook demo hook fired: $event'),
                        );
                        return 'hook registered (fires next background/resume)';
                      }),
                      _tile(
                        // IDEA-71: RoyCasualKitContractTestKit/
                        // RoyCasualKitTestFixture previously had no in-app
                        // demo — only device integration-test usage. Runs
                        // the SAME deterministic, vendor-neutral fixture a
                        // consumer's own test suite would use, so it's
                        // visible here too, not just inside a test file.
                        'RoyCasualKitContractTestKit — verifyBootstrap (consumer contract)',
                        () async {
                          final fixture = RoyCasualKitTestFixture();
                          try {
                            final report =
                                await RoyCasualKitContractTestKit.verifyBootstrap(
                                  initialize: () => RoyCasualKit.initialize(
                                    config: fixture.config,
                                  ),
                                  expectedModules: fixture.modules,
                                );
                            return 'passed=${report.passed}'
                                '${report.passed ? '' : ', failures=${report.failures}'}';
                          } finally {
                            // The kit keeps an already-registered service, so
                            // the fixture's own is normally unregistered.
                            if (!identical(
                              StorageService.maybe,
                              fixture.storage,
                            )) {
                              fixture.storage.onClose();
                            }
                          }
                        },
                      ),
                    ]),
                    // ENH-91: these 4 services (BatterySaverCoordinator,
                    // EconomyCertificate, ReproductionCapsule,
                    // ShadowActivationController) had no demo anywhere —
                    // only unit-test coverage since they shipped.
                    _section('Live-ops guardrails & anti-cheat', [
                      _tile('BatterySaverCoordinator — force PerformanceTier '
                          'low on low battery, release on recovery', () async {
                        var batteryLevel = 10;
                        final coordinator = BatterySaverCoordinator(
                          performanceTier: _performanceTier,
                          batteryLevelProvider: () async => batteryLevel,
                        );
                        await coordinator.check();
                        final afterLow = _performanceTier.tier.value;
                        batteryLevel = 80;
                        await coordinator.check();
                        final afterRecover = _performanceTier.tier.value;
                        return 'battery 10% -> tier=${afterLow.name}; '
                            'battery 80% -> tier=${afterRecover.name}, '
                            'isForcingLow=${coordinator.isForcingLow}';
                      }),
                      _tile('EconomyCertificate — issue + verify a signed '
                          'economy snapshot', () async {
                        final EconomyWallet wallet =
                            EconomyWallet.maybe ??
                            Get.put<EconomyWallet>(
                              EconomyWallet(storage: StorageService.to),
                              permanent: true,
                            );
                        await wallet.earn(
                          currency: 'coins',
                          amount: 50,
                          transactionId:
                              'cookbook_cert_${DateTime.now().microsecondsSinceEpoch}',
                        );
                        const secret = 'cookbook-demo-secret';
                        final certificate = EconomyCertificate.issue(
                          wallet: wallet,
                          secret: secret,
                        );
                        final verification = EconomyCertificate.verify(
                          certificate,
                          secret,
                        );
                        return 'issued + verified -> '
                            'status=${verification.status.name}, '
                            'coins=${verification.balances?['coins']}';
                      }),
                      _tile('ReproductionCapsule — capture a session, replay '
                          'it, verify it matches', () async {
                        const secret = 'cookbook-demo-secret';
                        final rng = SeededRandomService(1234);
                        final recorder = ReplayRecorder()..start(seed: 1234);
                        for (var i = 0; i < 3; i++) {
                          final outcome = rng
                              .stream('cookbook_demo')
                              .nextInt(6);
                          recorder.record('spin', {
                            'segments': 6,
                            'expectedOutcome': outcome,
                          });
                        }
                        final captured = ReproductionCapsule.capture(
                          recorder: recorder,
                          rng: rng,
                          appVersion: '1.0.0-cookbook-demo',
                          secret: secret,
                        );
                        final result = ReproductionCapsule.replay(
                          captured,
                          secret,
                          (event, replayRng) => replayRng
                              .stream('cookbook_demo')
                              .nextInt(event.payload['segments']! as int),
                        );
                        return 'replay matches=${result.matches} '
                            '(rngMismatches=${result.rngMismatches?.length})';
                      }),
                      _tile('SeededChallengeService — daily deterministic run '
                          '+ replay + local score', () async {
                        final challenge = SeededChallengeService(
                          challengeId: 'cookbook_daily_rolls',
                          period: ChallengePeriod.daily,
                        );
                        final recorder = ReplayRecorder();
                        final rng = challenge.startRun(recorder: recorder);
                        var score = 0;
                        for (var i = 0; i < 3; i++) {
                          final roll = rng.stream('gameplay').nextInt(100);
                          score += roll;
                          recorder.record('roll', {'expectedOutcome': roll});
                        }
                        final capsule = challenge.endRun(
                          recorder,
                          appVersion: 'cookbook-demo',
                        );
                        final replay = challenge.replay(
                          capsule,
                          (event, replayRng) =>
                              replayRng.stream('gameplay').nextInt(100),
                        );
                        challenge.submitScore('Cookbook player', score);
                        final top = challenge.topScores(1);
                        return 'period=${challenge.periodKey}, '
                            'seed=${challenge.currentSeed}, '
                            'replay matches=${replay.matches}, '
                            'local top=${top.isEmpty ? "none" : top.first.score}';
                      }),
                      _tile('ShadowActivationController — guardrail '
                          'auto-rollback on violation', () {
                        final controller = ShadowActivationController(
                          killSwitch: _killSwitch,
                        );
                        controller.registerGuardrail(
                          'cookbook_shadow_feature',
                          const GuardrailDefinition(
                            metricName: 'error_rate',
                            max: 0.05,
                          ),
                        );
                        final before = _killSwitch.isKilled(
                          'cookbook_shadow_feature',
                        );
                        controller.reportMetric(
                          'cookbook_shadow_feature',
                          'error_rate',
                          0.5,
                        );
                        final after = _killSwitch.isKilled(
                          'cookbook_shadow_feature',
                        );
                        return 'error_rate=0.5 > max 0.05 -> '
                            'killed: $before -> $after';
                      }),
                    ]),
                    _section('i18n, audio, haptics, theme', [
                      _tile(
                        'HapticChoreographer — play a prebuilt pattern',
                        () {
                          _haptics.play(HapticPattern.combo);
                          return 'played HapticPattern.combo';
                        },
                      ),
                      _tile(
                        // ENH-90: comboSyncHapticPattern (IDEA-67) had no
                        // demo anywhere — only unit-test coverage since it
                        // shipped.
                        'comboSyncHapticPattern — build + play a 5-step '
                        'combo-synced pattern',
                        () {
                          final pattern = comboSyncHapticPattern(
                            steps: 5,
                            stepInterval: const Duration(milliseconds: 120),
                          );
                          _haptics.play(pattern);
                          return 'played ${pattern.pulses.length} pulses, '
                              '${pattern.pulses.map((p) => p.level.name).join(' -> ')}';
                        },
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> tiles) {
    return Padding(
      padding: const EdgeInsets.only(bottom: NeonTheme.s16),
      child: PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: NeonTheme.ink,
              ),
            ),
            const SizedBox(height: NeonTheme.s8),
            ...tiles,
          ],
        ),
      ),
    );
  }

  Widget _tile(String label, FutureOr<String> Function() action) {
    return Padding(
      padding: const EdgeInsets.only(bottom: NeonTheme.s8),
      child: CommonButton(
        label: label,
        variant: CommonButtonVariant.secondary,
        onTap: () => _run(label, action),
      ),
    );
  }
}

/// Records every event name it's asked to log — used to prove the
/// consent-gate + sampler stack actually forwards to the inner provider,
/// without pulling in a real analytics vendor.
class _RecordingAnalyticsProvider implements AnalyticsProvider {
  _RecordingAnalyticsProvider(this._events);
  final List<String> _events;

  @override
  void logEvent(String name, [Map<String, Object?>? params]) {
    _events.add(name);
  }
}

/// Minimal in-memory reference [LeaderboardSyncSeam] — keeps 1 board's
/// scores in a map, for the demo below. FEAT-87.
class _FakeLeaderboardSyncSeam implements LeaderboardSyncSeam {
  final _boards = <String, List<ScoreEntry>>{};

  @override
  Future<void> submitScore(String boardId, int score) async {
    (_boards[boardId] ??= []).add(
      ScoreEntry(playerLabel: 'remote_player', score: score),
    );
  }

  @override
  Future<List<ScoreEntry>> fetchTop(String boardId, {int limit = 10}) async =>
      _boards[boardId]?.take(limit).toList() ?? const [];

  @override
  Future<List<ScoreEntry>> fetchAroundPlayer(
    String boardId, {
    int radius = 2,
  }) async => _boards[boardId] ?? const [];
}

class _FakeAchievementSyncSeam implements AchievementSyncSeam {
  Map<String, int>? remote;

  @override
  Future<Map<String, int>?> pullProgress() async => remote;

  @override
  Future<void> pushProgress(Map<String, int> progress) async {
    final merged = Map<String, int>.of(remote ?? {});
    for (final entry in progress.entries) {
      if (entry.value > (merged[entry.key] ?? 0)) merged[entry.key] = entry.value;
    }
    remote = merged;
  }
}
