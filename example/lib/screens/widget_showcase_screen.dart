import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:roy_casual_kit/core/achievement_service.dart';
import 'package:roy_casual_kit/core/analytics_provider.dart';
import 'package:roy_casual_kit/core/app_info.dart';
import 'package:roy_casual_kit/core/app_session_tracker.dart';
import 'package:roy_casual_kit/core/app_version_gate.dart';
import 'package:roy_casual_kit/core/asset_preload_coordinator.dart';
import 'package:roy_casual_kit/core/audio_manager.dart';
import 'package:roy_casual_kit/core/game_session_controller.dart';
import 'package:roy_casual_kit/core/economy_wallet.dart';
import 'package:roy_casual_kit/core/player_progression_service.dart';
import 'package:roy_casual_kit/core/inventory_service.dart';
import 'package:roy_casual_kit/core/juicy_feedback.dart';
import 'package:roy_casual_kit/core/lifecycle_coordinator.dart';
import 'package:roy_casual_kit/core/offline_outbox_service.dart';
import 'package:roy_casual_kit/core/reminder_service.dart';
import 'package:roy_casual_kit/core/remote_config_service.dart';
import 'package:roy_casual_kit/core/connectivity_coordinator.dart';
import 'package:roy_casual_kit/core/consent_gated_analytics_provider.dart';
import 'package:roy_casual_kit/core/consent_state_service.dart';
import 'package:roy_casual_kit/core/daily_login_service.dart';
import 'package:roy_casual_kit/core/deep_link_command_router.dart';
import 'package:roy_casual_kit/core/energy_service.dart';
import 'package:roy_casual_kit/core/experiment_bucketing_service.dart';
import 'package:roy_casual_kit/core/haptic_choreographer.dart';
import 'package:roy_casual_kit/core/haptics.dart';
import 'package:roy_casual_kit/core/local_scoreboard_service.dart';
import 'package:roy_casual_kit/core/onboarding_coordinator_service.dart';
import 'package:roy_casual_kit/core/persistent_cooldown_service.dart';
import 'package:roy_casual_kit/core/platform_capability_registry.dart';
import 'package:roy_casual_kit/core/privacy_aware_analytics_queue.dart';
import 'package:roy_casual_kit/core/purchase_ledger_service.dart';
import 'package:roy_casual_kit/core/save_slot_manager.dart';
import 'package:roy_casual_kit/core/replay_recorder.dart';
import 'package:roy_casual_kit/core/sdk_event_schema_registry.dart';
import 'package:roy_casual_kit/core/utils/format.dart';
import 'package:roy_casual_kit/core/utils/seeded_random.dart';
import 'package:roy_casual_kit/core/utils/smart_reminder_scheduling.dart';
import 'package:roy_casual_kit/core/neon_theme.dart';
import 'package:roy_casual_kit/core/share_helper.dart';
import 'package:roy_casual_kit/core/reward_transaction_pipeline.dart';
import 'package:roy_casual_kit/core/storage_service.dart';
import 'package:roy_casual_kit/core/utils/retry_policy.dart';
import 'package:roy_casual_kit/core/utils/sdk_result.dart';
import 'package:roy_casual_kit/core/utils/throttle.dart';
import 'package:roy_casual_kit/presentation/widgets/common/common_widgets.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_app_bar.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_bg.dart';
import 'package:roy_casual_kit/presentation/widgets/neon_dialog.dart';

import '../game/match3_boosters.dart';

/// Living demo of every widget in `lib/presentation/widgets/common/` — the
/// reference a future developer reads to see how each one is meant to be
/// used. Each section is a minimal, realistic call, not a stress test.
///
/// Dogfoods the kit's own [SectionHeader] (one per category) and [PanelCard]
/// (one per example) to lay itself out.
class WidgetShowcaseScreen extends StatefulWidget {
  const WidgetShowcaseScreen({super.key});

  @override
  State<WidgetShowcaseScreen> createState() => _WidgetShowcaseScreenState();
}

class _WidgetShowcaseScreenState extends State<WidgetShowcaseScreen> {
  // FEAT-45: sample gameplay migrated off unseeded dart:math Random() — a
  // fresh root seed per app session, 2 independent namespaced streams so
  // spinning the wheel never shifts the leaderboard demo's own sequence
  // (or vice versa).
  final _rng = SeededRandomService(DateTime.now().millisecondsSinceEpoch);

  bool _toggleOn = false;
  bool _settingsSound = true;
  double _settingsVolume = 0.5;
  String _settingsLanguage = 'en';
  int _settingsResetCount = 0;
  int _checkoutStep = 1;
  int _dialogueLine = 0;
  final GlobalKey _coachTarget = GlobalKey();
  int _coachTargetTaps = 0;
  int _feedbackFailures = 1;
  String _feedbackLast = 'nothing sent yet';
  String _dialogueChoice = 'none yet';
  int _quantity = 3;
  final SwipeCardController _gemCards = SwipeCardController();
  String _gemResult = 'No gem decided yet';
  double _statHp = 80;
  String? _dropdownCountry;
  int _navIndex = 0;
  String _lastSwipe = 'none yet';
  int _tabIndex = 0;
  int _coins = 100;
  int _mailBadgeCount = 12;
  final GlobalKey _coinCounterKey = GlobalKey();
  final GlobalKey _victoryCardKey = GlobalKey();
  int _plainTapCount = 0;
  int _throttledTapCount = 0;
  late final _throttledIncrement = throttled(
    () => setState(() => _throttledTapCount++),
  );
  int _starsEarned = 1;
  int _starChestAccumulated = 15;
  int _starChestOpenedCount = 0;
  String _starChestFeedback = 'none';
  double _progress = 0.4;
  int _strawberryGoalProgress = 8;
  int _iceGoalProgress = 3;
  bool _showLoadingOverlay = false;
  // IDEA-53: demos CommonButton's loading state via a fake 1.5s async
  // action — the same shape a real "Buy"/save/cloud-sync button would use.
  bool _commonButtonLoading = false;

  // FEAT-51: demo counter — bumped once per successful hold-to-confirm,
  // proving onConfirm actually fired (not just that the widget renders).
  int _holdToConfirmCount = 0;

  Future<void> _simulateAsyncButton() async {
    setState(() => _commonButtonLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) setState(() => _commonButtonLoading = false);
  }

  // BackupRestorePanel demo: no real file/QR picker wired here — this just
  // simulates "export, then restore that same backup" round-tripping
  // through the panel's onExport/onImport seam.
  String? _lastBackup;

  // IDEA-41: HapticChoreographer demo — `_haptics` logs each pulse it
  // actually fires (not just "played") to `_hapticLog`, on-screen proof of
  // the pulse order/timing this task's device smoke test asserts.
  late final _haptics = HapticChoreographer(
    fire: (level) {
      fireHaptic(level);
      setState(() {
        final prefix = (_hapticLog?.isEmpty ?? true) ? '' : '${_hapticLog!} → ';
        _hapticLog = '$prefix${level.name}';
      });
    },
  );
  String? _hapticLog;

  void _playHaptic(HapticPattern pattern) {
    setState(() => _hapticLog = '');
    _haptics.play(pattern);
  }

  bool _rewardPopupOpen = false;
  bool _confettiActive = false;
  int _confettiTrigger = 0;
  final PageController _dotsPageController = PageController();
  int _dotsPageIndex = 0;
  late DateTime _countdownTarget = DateTime.now().add(
    const Duration(seconds: 15),
  );
  final _candyTextFieldController = TextEditingController();
  double _candySliderValue = 0.5;
  bool _cardFlipped = false;
  final List<int> _victoryStarsPopped = [];
  int _victoryStarBurstRevision = 0;
  final _pooledBurstKey = GlobalKey<PooledParticleBurstState>();
  int _particleBurstsCompleted = 0;

  // FEAT-11: SpotlightOverlay demo — highlights the "Primary" CommonButton
  // from the Buttons & Interactive section above.
  final _spotlightTargetKey = GlobalKey();
  bool _spotlightActive = false;

  void _startTutorial() => setState(() => _spotlightActive = true);
  void _endTutorial() => setState(() => _spotlightActive = false);

  // IDEA-14: TutorialSequence demo — chains 2 existing spotlight targets
  // (the same Primary button as above, then the CurrencyCounter) into one
  // guided sequence instead of a single one-off SpotlightOverlay.
  final _tutorialSequenceController = TutorialSequenceController();

  void _startTutorialSequence() {
    _tutorialSequenceController.start([
      TutorialStep(
        targetKey: _spotlightTargetKey,
        title: 'Step 1 of 2',
        message: 'This is the Primary button — the main action on any screen.',
        color: NeonTheme.cyan,
      ),
      TutorialStep(
        targetKey: _coinCounterKey,
        title: 'Step 2 of 2',
        message: 'Your coin balance lives here — it updates live as you earn.',
        color: NeonTheme.gold,
      ),
    ]);
  }

  // IDEA-35: same 2-step tour, but authored as JSON instead of hardcoded
  // TutorialStep objects — this is what a designer editing
  // RemoteConfigService's `onboarding_flow_v1` string would produce.
  static const _jsonTutorialFlow = '''
  [
    {"id": "primary_button", "targetKey": "primary", "title": "Step 1 of 2",
     "message": "This is the Primary button (JSON-authored step)."},
    {"id": "coin_counter", "targetKey": "coins", "title": "Step 2 of 2",
     "message": "Your coin balance (JSON-authored step)."}
  ]
  ''';

  void _startTutorialSequenceFromJson() {
    _tutorialSequenceController.start(
      TutorialStep.listFromJson(
        _jsonTutorialFlow,
        keyRegistry: {'primary': _spotlightTargetKey, 'coins': _coinCounterKey},
      ),
    );
  }

  // IDEA-54: runs whichever flow OnboardingCoordinatorService says is next
  // (by priority: 'widget_kit_intro' first, then 'shop_tip') through the
  // ACTUAL TutorialSequence widget above — the coordinator itself never
  // touches TutorialSequenceController; this is the "caller" that does.
  // Marks the flow seen once TutorialSequenceController reports it's no
  // longer active, so a 2nd tap always advances to the next flow (or
  // shows nothing once both are seen) instead of repeating the same one.
  late final OnboardingCoordinatorService _onboarding;

  void _runNextOnboardingFlow() {
    final flowId = _onboarding.nextEligibleFlow();
    if (flowId == null) return;

    void onSequenceChanged() {
      if (!_tutorialSequenceController.isActive) {
        _tutorialSequenceController.removeListener(onSequenceChanged);
        _onboarding.markFlowSeen(flowId);
        if (mounted) setState(() {});
      }
    }

    _tutorialSequenceController.addListener(onSequenceChanged);
    if (flowId == 'widget_kit_intro') {
      _startTutorialSequence();
    } else {
      _startTutorialSequenceFromJson();
    }
  }

  // IDEA-56: demo state for SaveSlotManager — a per-slot "demo score" int
  // stored via `_saveSlots.keyFor(slotId, 'demo_score')`, proving 2 slots
  // never share data (each key is namespaced to its own slot id).
  late final SaveSlotManager _saveSlots;

  // IDEA-57: demo experiment key — the assigned variant is stable per
  // device (derived from `_experiments.anonymousId`), so this demo never
  // needs a "re-roll" control to prove the point.
  static const _demoExperimentKey = 'cta_color_test';
  static const _demoExperimentVariants = ['control', 'blue', 'gold'];
  late final ExperimentBucketingService _experiments;

  int _demoScoreFor(String slotId) =>
      StorageService.to.getInt(_saveSlots.keyFor(slotId, 'demo_score'));

  void _createSaveSlot() {
    final slot = _saveSlots.createSlot(
      'Player ${_saveSlots.listSlots().length + 1}',
    );
    unawaited(_saveSlots.setActiveSlot(slot.id));
    setState(() {});
  }

  void _setActiveSaveSlot(String id) {
    unawaited(_saveSlots.setActiveSlot(id));
    setState(() {});
  }

  void _addDemoScoreToActiveSlot() {
    final activeId = _saveSlots.activeSlotId;
    if (activeId == null) return;
    final key = _saveSlots.keyFor(activeId, 'demo_score');
    unawaited(
      StorageService.to.setInt(key, StorageService.to.getInt(key) + 10),
    );
    setState(() {});
  }

  Future<void> _deleteSaveSlot(String id, String displayName) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete "$displayName"?',
      message:
          'This removes the slot and all of its data. This cannot be undone.',
      color: NeonTheme.red,
    );
    if (!confirmed) return;
    await _saveSlots.deleteSlot(id);
    if (mounted) setState(() {});
  }

  // FEAT-143: Demo state riêng cho SaveSlotPicker để không va chạm tên
  // 'Player 1'/'Player 2' với SaveSlotManager (IDEA-56) phía trên.
  final List<SaveSlotMeta> _pickerSlots = [
    const SaveSlotMeta(
      id: 'picker_slot_warrior',
      displayName: 'Warrior Arthur',
      createdAtMs: 1700000000000,
      lastPlayedAtMs: 1700005000000,
    ),
    const SaveSlotMeta(
      id: 'picker_slot_mage',
      displayName: 'Mage Merlin',
      createdAtMs: 1700000000000,
      lastPlayedAtMs: 1700002000000,
    ),
  ];
  String? _pickerActiveSlotId = 'picker_slot_warrior';

  CloudSaveStatus _recoveryCloudStatus = CloudSaveStatus.ready;
  bool _recoveryCloudBusy = false;
  bool _recoveryCheckpointAvailable = true;
  SaveConflictChoice? _recoveryChoice;

  ContentPackStatus _deliveryPackStatus = ContentPackStatus.ready;
  int _deliveryPackVersion = 3;
  ScenePreloadStatus _deliverySceneStatus = ScenePreloadStatus.idle;
  bool _deliverySceneBusy = false;
  double _deliverySceneProgress = 0;
  String _contentCurrentRevision = 'content-rev-8';
  String? _contentRollbackResult;

  List<ContentRevisionSummary> get _contentRevisionSummaries => [
    ContentRevisionSummary(
      revision: 'content-rev-7',
      version: 7,
      appliedAtText: 'Yesterday, 16:05',
      label: 'Summer event',
    ),
    ContentRevisionSummary(
      revision: 'content-rev-8',
      version: 8,
      appliedAtText: 'Today, 10:30',
      label: 'Autumn event',
    ),
  ];

  RewardPlan? _w31Plan;
  RewardPlanPreviewStatus _w31PlanStatus = RewardPlanPreviewStatus.stale;
  int _w31PlanConfirms = 0;
  int _w31PlanRefreshes = 0;
  int _w31Resumes = 0;
  bool _w31ReplayChecked = false;
  static const _w32Flows = [
    (id: 'welcome', label: 'Welcome tour', priority: 10),
    (id: 'shop_tip', label: 'Shop tip', priority: 5),
  ];
  final Set<String> _w32Seen = {};
  String? _w32Override;

  String? get _w32NextFlowId {
    for (final flow in _w32Flows) {
      if (!_w32Seen.contains(flow.id)) return flow.id;
    }
    return null;
  }

  RemoteConfigHealthSource _w29ConfigSource =
      RemoteConfigHealthSource.remoteMerged;
  bool _w29ReminderEnabled = true;
  String? _w29ReminderInterval = 'daily';
  ConnectivityCardState _w29Connectivity = ConnectivityCardState.degraded;
  int _w29Refreshes = 0;
  int _w29ReminderChanges = 0;
  int _w29Retries = 0;
  int _w28Flushes = 0;
  int _w28Restores = 0;
  bool _w28Consent = true;
  int _w27AnnouncementPreviews = 0;
  int _w27WatchdogRefreshes = 0;
  int _w26CertificateVerifications = 0;
  bool _w25ShopKilled = false;
  bool _w25LocalKilled = true;
  ConsentStatus _w24Analytics = ConsentStatus.unknown;
  ConsentStatus _w24Personalization = ConsentStatus.granted;
  SyncStatus _w24SyncStatus = SyncStatus.failed;
  int _w24SyncAttempts = 0;
  bool _w24BatterySaver = false;
  int _w23Coins = 400;
  int _w23Prestiges = 0;
  int _w23Exports = 0;
  int _w23Erasures = 0;
  int _w23CooldownUses = 0;
  Duration _w23Cooldown = Duration.zero;

  Future<void> _restoreContentRevision(String revision) async {
    if (!_contentRevisionSummaries.any((entry) => entry.revision == revision)) {
      throw StateError('Revision is no longer available');
    }
    if (!mounted) return;
    setState(() {
      _contentCurrentRevision = revision;
      _contentRollbackResult =
          'Active version: ${_contentRevisionSummaries.firstWhere((entry) => entry.revision == revision).version}';
    });
  }

  Future<void> _simulateCloudSync() async {
    setState(() => _recoveryCloudBusy = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() {
      _recoveryCloudBusy = false;
      _recoveryCloudStatus = CloudSaveStatus.synced;
    });
  }

  Future<void> _resolveRecoveryConflict(
    SaveConflictChoice choice,
    String localRevision,
    String cloudRevision,
  ) async {
    if (localRevision != 'local-demo-r1' || cloudRevision != 'cloud-demo-r1') {
      throw StateError('Demo revision changed');
    }
    if (!mounted) return;
    setState(() => _recoveryChoice = choice);
  }

  Future<void> _startNewRecoveryGame(String revision) async {
    if (revision != 'checkpoint-demo-r1') {
      throw StateError('Demo revision changed');
    }
    setState(() => _recoveryCheckpointAvailable = false);
  }

  Future<void> _refreshDeliveryPack() async {
    setState(() => _deliveryPackStatus = ContentPackStatus.refreshing);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    setState(() {
      _deliveryPackVersion++;
      _deliveryPackStatus = ContentPackStatus.ready;
    });
  }

  Future<void> _startDeliveryPreload() async {
    setState(() {
      _deliverySceneBusy = true;
      _deliverySceneStatus = ScenePreloadStatus.loading;
      _deliverySceneProgress = 0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() => _deliverySceneProgress = 0.5);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    setState(() {
      _deliverySceneProgress = 1;
      _deliverySceneBusy = false;
      _deliverySceneStatus = ScenePreloadStatus.ready;
    });
  }

  Future<void> _retryDeliveryPreload() async {
    await _startDeliveryPreload();
  }

  void _cancelDeliveryPreload() {
    setState(() {
      _deliverySceneBusy = false;
      _deliverySceneStatus = ScenePreloadStatus.cancelled;
    });
  }

  Future<void> _drainOutbox() async {
    if (_outboxBusy) return;
    setState(() => _outboxBusy = true);
    try {
      await _outbox.drain();
    } finally {
      if (mounted) setState(() => _outboxBusy = false);
    }
  }

  Future<void> _resolveOutboxConflict(
    String reference,
    OutboxConflictResolution resolution,
  ) async {
    final key = _outboxConflictKeys[reference];
    if (key == null) throw StateError('Outbox item is no longer available');
    final result = await _outbox.resolveManualDurably(
      idempotencyKey: key,
      resolution: switch (resolution) {
        OutboxConflictResolution.keepLocal => ManualResolution.keepLocal,
        OutboxConflictResolution.acceptRemote => ManualResolution.acceptRemote,
      },
    );
    if (!mounted) return;
    if (result is SdkFailure<void>) {
      ToastBanner.show(
        context,
        message: 'Could not save conflict choice',
        color: NeonTheme.red,
      );
      return;
    }
    await Future<void>.delayed(Duration.zero);
    if (mounted) setState(() {});
  }

  void _onPickerSelect(String id) {
    setState(() => _pickerActiveSlotId = id);
  }

  void _onPickerCreate() {
    final count = _pickerSlots.length + 1;
    final id = 'picker_slot_$count';
    setState(() {
      _pickerSlots.add(
        SaveSlotMeta(
          id: id,
          displayName: 'Hero $count',
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
          lastPlayedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      _pickerActiveSlotId = id;
    });
  }

  void _onPickerDelete(String id) {
    setState(() {
      _pickerSlots.removeWhere((s) => s.id == id);
      if (_pickerActiveSlotId == id) {
        _pickerActiveSlotId = _pickerSlots.isNotEmpty
            ? _pickerSlots.first.id
            : null;
      }
    });
  }

  // IDEA-08: Game Feel demo state — SquashStretch tap count, a
  // ScreenShakeController the caller owns/disposes, and a cycling combo
  // heat value.
  int _squashTapCount = 0;
  final _screenShakeController = ScreenShakeController();
  double _comboHeat = 0.0;

  void _bumpSquashTapCount() => setState(() => _squashTapCount++);

  // IDEA-43: AchievementService.onUnlock demo — 3 taps unlocks
  // 'widget_kit_explorer', which AchievementUnlockListener (wrapping this
  // whole screen, see build()) turns into a ToastBanner automatically.
  int _achievementTaps = 0;

  void _bumpAchievementProgress() {
    if (_achievements.isCompleted('widget_kit_explorer')) return;
    _achievements.incrementProgress('widget_kit_explorer', 1);
    setState(() => _achievementTaps++);
  }

  // ENH-87: ReviewPromptTrigger demo — "Giả lập thắng level" bumps a local
  // win-streak counter and pushes it onto the stream the widget listens
  // on, same "consumer fires its own happy-moment event" shape the real
  // widget doc comment describes (this screen has no real level-win event
  // to hook, so it fakes one with a button).
  int _reviewWinStreak = 0;
  int _reviewPromptShown = 0;
  final _reviewWinStreakController = StreamController<int>.broadcast();

  void _simulateLevelWin() {
    setState(() => _reviewWinStreak++);
    _reviewWinStreakController.add(_reviewWinStreak);
  }

  // IDEA-44: QuestBoardPanel demo — a fixed 2-quest list this screen owns
  // locally (no DailyQuestService wiring here; the panel is deliberately
  // decoupled from any specific service, see the widget's own doc comment).
  // `label` holds a translation KEY, resolved with `.tr` at render time (see
  // `_localizedQuest`) so a locale change never leaves a stale label.
  var _questWinMatches = const QuestViewModel(
    id: 'win_3',
    label: 'showcase_quest_win_label',
    progress: 2,
    target: 3,
    claimed: false,
  );
  var _questUseBooster = const QuestViewModel(
    id: 'use_booster',
    label: 'showcase_quest_booster_label',
    progress: 1,
    target: 1,
    claimed: false,
  );

  QuestViewModel _localizedQuest(QuestViewModel q) => QuestViewModel(
    id: q.id,
    label: q.label.tr,
    progress: q.progress,
    target: q.target,
    claimed: q.claimed,
  );

  void _bumpQuestProgress() {
    setState(() {
      if (_questWinMatches.progress < _questWinMatches.target) {
        _questWinMatches = QuestViewModel(
          id: _questWinMatches.id,
          label: _questWinMatches.label,
          progress: _questWinMatches.progress + 1,
          target: _questWinMatches.target,
          claimed: _questWinMatches.claimed,
        );
      }
    });
  }

  // IDEA-45: audio ducking demo — mirrors AudioManager.duckCount on
  // screen (real device smoke-test evidence: a debug-print based check
  // turned out unobservable via logcat on this device/build, see the
  // task's own Quyết định for why this on-screen indicator is used
  // instead).
  int _duckDemoCount = 0;

  Future<void> _playDuckDemo() async {
    final manager = AudioManager.maybe;
    if (manager == null) return;
    final future = manager.playSfx('audio/demo_sfx.mp3', duck: true);
    setState(() => _duckDemoCount = manager.duckCount);
    await future;
    if (mounted) setState(() => _duckDemoCount = manager.duckCount);
  }

  void _claimQuest(String questId) {
    setState(() {
      if (questId == _questWinMatches.id) {
        _questWinMatches = QuestViewModel(
          id: _questWinMatches.id,
          label: _questWinMatches.label,
          progress: _questWinMatches.progress,
          target: _questWinMatches.target,
          claimed: true,
        );
      } else if (questId == _questUseBooster.id) {
        _questUseBooster = QuestViewModel(
          id: _questUseBooster.id,
          label: _questUseBooster.label,
          progress: _questUseBooster.progress,
          target: _questUseBooster.target,
          claimed: true,
        );
      }
    });
  }

  void _cycleComboHeat() => setState(
    () => _comboHeat = (_comboHeat + 0.25) > 1 ? 0 : _comboHeat + 0.25,
  );

  @override
  void initState() {
    super.initState();
    if (StorageService.maybe == null) {
      Get.put(StorageService(null), permanent: true);
    }
    _dailyLogin =
        DailyLoginService.maybe ??
        Get.put(DailyLoginService(), permanent: true);
    _energy = EnergyService.maybe ?? Get.put(EnergyService(), permanent: true);
    _cooldown =
        PersistentCooldownService.maybe ??
        Get.put(PersistentCooldownService(), permanent: true);
    _consent =
        ConsentStateService.maybe ??
        Get.put(ConsentStateService(policyVersion: 1), permanent: true);
    _gatedAnalytics = ConsentGatedAnalyticsProvider(
      _DemoAnalyticsProvider(() => setState(() => _demoAnalyticsEventCount++)),
    );
    final analyticsRegistry = SdkEventSchemaRegistry()
      ..register(
        EventSchema(
          name: 'demo_level_start',
          version: 1,
          params: {
            'level': const EventParamSchema(
              type: EventParamType.int,
              required: true,
            ),
            'email': const EventParamSchema(
              type: EventParamType.string,
              pii: true,
            ),
          },
        ),
      );
    _analyticsDemoStorage = _DemoAnalyticsStorage();
    _analyticsQueue = PrivacyAwareAnalyticsQueue(
      storage: _analyticsDemoStorage,
      consent: _consent,
      registry: analyticsRegistry,
      storageKey: 'widget_showcase_analytics_queue_demo',
      uploader: (batch) async {
        if (_analyticsUploadFails) throw StateError('demo offline');
        if (_failNextAnalyticsAckPersistence) {
          _analyticsDemoStorage.failNextRemoval = true;
          _failNextAnalyticsAckPersistence = false;
        }
      },
      retryPolicy: const RetryPolicy(maxAttempts: 1, baseDelay: Duration.zero),
    );
    // BUG-62: this demo's `probe`/`signal` are bound to THIS State instance
    // (`_demoProbeSucceeds`, and the toggle buttons write straight to
    // `_connectivitySignal`) — reusing a `permanent: true` coordinator
    // across screen reopens (via `.maybe ??`) left both wired to whatever
    // State instance happened to create it FIRST: the probe closure kept
    // reading a stale/unmounted State's field forever, and every
    // subsequent State's own `_connectivitySignal` was a fresh, never-
    // actually-listened-to orphan (the coordinator only ever subscribes to
    // the ONE signal it was constructed with). Always create a fresh one
    // tied to this State's own lifecycle instead — disposed in `dispose()`
    // below — so a reopened screen never shares a stale coordinator.
    if (Get.isRegistered<ConnectivityCoordinator>()) {
      Get.delete<ConnectivityCoordinator>(force: true);
    }
    _connectivitySignal = FakeConnectivitySignal();
    _connectivity = Get.put(
      ConnectivityCoordinator(
        signal: _connectivitySignal,
        probe: () async => _demoProbeSucceeds,
        debounceWindow: const Duration(milliseconds: 100),
        probeInterval: const Duration(seconds: 5),
      ),
      permanent: true,
    );
    _deepLinks =
        DeepLinkCommandRouter.maybe ??
              Get.put(
                DeepLinkCommandRouter(
                  routes: const [
                    DeepLinkRoute(
                      commandType: 'level',
                      scheme: 'roycasualkit',
                      host: 'open',
                      pathSegments: ['level', ':id'],
                    ),
                    DeepLinkRoute(
                      commandType: 'shop',
                      scheme: 'roycasualkit',
                      host: 'open',
                      pathSegments: ['shop'],
                    ),
                  ],
                ),
                permanent: true,
              )
          ..markReady();
    _deepLinks.registerHandler('level', _onLevelDeepLink);
    _deepLinks.registerHandler('shop', _onShopDeepLink);
    _versionGateRemoteConfig = RemoteConfigService(
      assetPath: 'assets/nonexistent_app_version_gate.json',
      fetchRemote: () async {
        switch (_versionGateScenario) {
          case 'soft':
            return {'appVersionRecommended': '9999.0.0'};
          case 'force':
            return {'appVersionMinimum': '9999.0.0'};
          case 'maintenance':
            return {
              'appVersionMaintenanceActive': true,
              'appVersionMaintenanceMessage': 'showcase_maintenance_msg'.tr,
            };
          default:
            return {};
        }
      },
    );
    _versionGate = AppVersionGateController(
      remoteConfig: _versionGateRemoteConfig,
    );
    _sessionTracker =
        AppSessionTracker.maybe ??
        Get.put(AppSessionTracker(), permanent: true);
    _platformCapabilities =
        PlatformCapabilityRegistry.maybe ??
        Get.put(PlatformCapabilityRegistry(), permanent: true);
    _assetPreload = AssetPreloadCoordinator(loader: _assetDemoLoader);
    _assetSession = Get.put<GameSessionController>(
      GameSessionController.withHookName(
        lifecycle: RoyLifecycleCoordinator.maybe,
        hookName: _assetSessionTag,
      ),
      tag: _assetSessionTag,
    );
    _sceneTransition = SceneTransitionController(
      coverDuration: const Duration(milliseconds: 260),
      revealDuration: const Duration(milliseconds: 220),
    );
    _progressionWallet =
        EconomyWallet.maybe ??
        Get.put(EconomyWallet(storage: StorageService.to), permanent: true);
    // FEAT-96: constructed BEFORE _progressionPipeline (moved up from its
    // old spot below) so the pipeline's own `inventory` param can be wired
    // at construction time, enabling the "Preview & claim" demo's combined
    // currency+item plan below.
    _inventory =
        InventoryService.maybe ??
        Get.put(
          InventoryService(
            storage: StorageService.to,
            itemCatalog: exampleInventoryCatalog,
            capacity: 4,
          ),
          permanent: true,
        );
    _progressionPipeline =
        RewardTransactionPipeline.maybe ??
        Get.put(
          RewardTransactionPipeline.withInventory(
            wallet: _progressionWallet,
            inventory: _inventory,
          ),
          permanent: true,
        );
    _progression =
        PlayerProgressionService.maybe ??
        Get.put(
          PlayerProgressionService(
            storage: StorageService.to,
            levelCurve: _progressionCurve,
            pipeline: _progressionPipeline,
          ),
          permanent: true,
        );
    // BUG-63: same pattern as BUG-62's ConnectivityCoordinator just above —
    // `uploader: _outboxUploader` closes over THIS State instance, and
    // `connectivity: _connectivity` is now a fresh-per-instance coordinator
    // (BUG-62) that gets disposed in `dispose()` below. Reusing an old
    // OfflineOutboxService via `.maybe` would leave it calling a disposed
    // State's uploader method forever, AND (since BUG-62's fix) listening
    // to a `ConnectivityCoordinator` whose stream was already closed on the
    // previous screen close — silently never reacting to connectivity
    // changes again. Always create fresh, tied to this State's lifecycle.
    if (Get.isRegistered<OfflineOutboxService>()) {
      Get.delete<OfflineOutboxService>(force: true);
    }
    _outbox = Get.put(
      OfflineOutboxService(
        storage: StorageService.to,
        uploader: _outboxUploader,
        connectivity: _connectivity,
        conflictPolicy: ConflictPolicy.manual,
      ),
      permanent: true,
    );
    // IDEA-43: demo achievement — 3 taps to unlock, so AchievementUnlockToast
    // (via AchievementUnlockListener wrapping this screen below) has
    // something to show without waiting on real game progress.
    _achievements =
        AchievementService.maybe ??
        Get.put(AchievementService(), permanent: true);
    _achievements.register('widget_kit_explorer', 3);
    // IDEA-46: demo scoreboard — seed 2 rivals only on the very first boot
    // (an empty board) so relaunching the app doesn't keep re-adding
    // duplicate Alice/Charlie rows on top of whatever "You" has submitted
    // since.
    _scoreboard =
        LocalScoreboardService.maybe ??
        Get.put(LocalScoreboardService(), permanent: true);
    if (_scoreboard.topN(1).isEmpty) {
      _scoreboard.submitScore('Alice', 12340);
      _scoreboard.submitScore('Charlie', 8120);
    }
    _purchases =
        PurchaseLedgerService.maybe ??
        Get.put(PurchaseLedgerService(), permanent: true);
    // IDEA-54: 2 sample flows — 'widget_kit_intro' (the existing 2-step
    // TutorialSequence demo above) outranks 'shop_tip' (the JSON-authored
    // one), so the FIRST call to _runNextOnboardingFlow always starts the
    // intro, never the shop tip, until the intro is marked seen.
    _onboarding =
        OnboardingCoordinatorService.maybe ??
        Get.put(OnboardingCoordinatorService(), permanent: true);
    _onboarding.registerFlow('widget_kit_intro', priority: 10);
    _onboarding.registerFlow('shop_tip', priority: 0);
    _saveSlots =
        SaveSlotManager.maybe ?? Get.put(SaveSlotManager(), permanent: true);
    _experiments =
        ExperimentBucketingService.maybe ??
        Get.put(ExperimentBucketingService(), permanent: true);
  }

  // BUG-61: named methods (not inline closures) so dispose() can pass the
  // exact same function reference to unregisterHandler — DeepLinkCommandRouter
  // is a permanent singleton that outlives this screen, so a handler left
  // registered here would keep calling setState on this State forever after
  // it unmounts.
  void _onLevelDeepLink(DeepLinkCommand command) {
    if (!mounted) return;
    setState(
      () => _deepLinkLog = 'showcase_dl_level'.trParams({
        'id': '${command.params['id']}',
      }),
    );
  }

  void _onShopDeepLink(DeepLinkCommand command) {
    if (!mounted) return;
    setState(() => _deepLinkLog = 'showcase_dl_shop'.tr);
  }

  @override
  void dispose() {
    _deepLinks.unregisterHandler('level', _onLevelDeepLink);
    _deepLinks.unregisterHandler('shop', _onShopDeepLink);
    _dotsPageController.dispose();
    _screenShakeController.dispose();
    _reviewWinStreakController.close();
    _tutorialSequenceController.dispose();
    _analyticsQueue.dispose();
    _analyticsDemoStorage.onClose();
    _wheelController.dispose();
    _multiplierWheelController.dispose();
    _candyTextFieldController.dispose();
    _candySearchController.dispose();
    _deepLinkController.dispose();
    _haptics.cancel();
    Get.delete<GameSessionController>(tag: _assetSessionTag, force: true);
    _sceneTransition.dispose();
    _levelUpController.dispose();
    // BUG-63: delete our own fresh-per-instance outbox (see the matching
    // comment in initState) BEFORE the coordinator it subscribes to below,
    // so its own onClose() cancels that subscription while the coordinator
    // it's listening to is still alive.
    if (Get.isRegistered<OfflineOutboxService>()) {
      Get.delete<OfflineOutboxService>(force: true);
    }
    // BUG-62: delete our own fresh-per-instance coordinator/signal (see the
    // matching comment in initState) rather than leaving it registered for
    // a future State instance to inherit stale. The coordinator's own
    // onClose() cancels ITS subscription to the signal, but the signal
    // (caller-owned) is ours to close.
    if (Get.isRegistered<ConnectivityCoordinator>()) {
      Get.delete<ConnectivityCoordinator>(force: true);
    }
    _connectivitySignal.dispose();
    super.dispose();
  }

  Future<SdkResult<void>> _sceneDemoLoad(
    void Function(double) onProgress,
  ) async {
    onProgress(0.4);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (_sceneDemoForceFail) {
      return SdkFailure(
        kind: SdkErrorKind.network,
        message: 'showcase_scene_load_failed'.tr,
      );
    }
    onProgress(1.0);
    return const SdkSuccess(null);
  }

  // FEAT-47: manifest demo — 'atlas' phải load trước 'player_sprite'
  // (dependency), 'bg_music' là optional nên fail của nó không chặn scene.
  List<AssetManifestItem> get _assetDemoManifest => const [
    AssetManifestItem(
      id: 'atlas',
      kind: AssetKind.image,
      path: 'atlas.png',
      weight: 2,
    ),
    AssetManifestItem(
      id: 'player_sprite',
      kind: AssetKind.image,
      path: 'player_sprite.png',
      dependsOn: ['atlas'],
      weight: 2,
    ),
    AssetManifestItem(
      id: 'bg_music',
      kind: AssetKind.audio,
      path: 'bg_music.mp3',
      required: false,
      weight: 1,
    ),
  ];

  // Không có asset thật để load trong RoyGame template (xem roy_game.dart) —
  // loader giả lập độ trễ + 2 kịch bản lỗi chọn qua nút bấm demo, để chứng
  // minh hành vi required-fail-chặn-scene vs optional-fail-không-chặn.
  Future<void> _assetDemoLoader(AssetManifestItem item) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (item.id == 'bg_music' && _assetDemoScenario == 'optionalFail') {
      throw Exception('demo: bg_music lỗi (optional, không chặn scene)');
    }
    if (item.id == 'atlas' && _assetDemoScenario == 'requiredFail') {
      throw Exception('demo: atlas lỗi (required, chặn scene)');
    }
  }

  Future<void> _grantProgressionXp(BuildContext context, int amount) async {
    // FEAT-54: collect every LevelUpEvent PlayerProgressionService.grantXp
    // fires (one per level crossed, in order) into a local buffer — the
    // demo's own responsibility, not LevelUpOverlayController's. The
    // overlay only ever receives already-crossed LevelUpEvents.
    final crossed = <LevelUpEvent>[];
    final sub = _progression.onLevelUp.listen((event) {
      if (event != null) crossed.add(event);
    });
    await _progression.grantXp(
      amount: amount,
      transactionId: 'demo_grant_${DateTime.now().microsecondsSinceEpoch}',
    );
    await sub.cancel();
    if (crossed.isNotEmpty) {
      unawaited(
        _levelUpController.show([
          for (final event in crossed) LevelUpCelebration(event: event),
        ]),
      );
    }
  }

  // FEAT-67: uploader giả lập — item có payload['forceConflict']==true luôn
  // báo conflict (mô phỏng server có giá trị khác), còn lại ack thành công.
  Future<SyncOutcome> _outboxUploader(
    Map<String, Object?> payload,
    String idempotencyKey,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (payload['forceConflict'] == true) {
      return SyncConflict({
        'score': 999,
        'reason': 'showcase_conflict_reason'.tr,
      });
    }
    return const SyncAck();
  }

  Future<void> _refreshWave31Plan() async {
    _w31Plan = null;
    final result = _progressionPipeline.preview(
      source: RewardSource.other,
      transactionId: 'wave31_${DateTime.now().microsecondsSinceEpoch}',
      currencyLines: const [RewardLine(currency: 'gem', amount: 50)],
    );
    if (!mounted) return;
    setState(() {
      _w31PlanRefreshes++;
      if (result is SdkSuccess<RewardPlan>) {
        _w31Plan = result.value;
        _w31PlanStatus = RewardPlanPreviewStatus.ready;
      } else {
        _w31PlanStatus = RewardPlanPreviewStatus.failed;
      }
    });
  }

  Future<void> _executeWave31Plan() async {
    final plan = _w31Plan;
    if (plan == null) return;
    setState(() => _w31PlanStatus = RewardPlanPreviewStatus.executing);
    final result = await _progressionPipeline.executePlan(plan);
    if (!mounted) return;
    setState(() {
      _w31PlanConfirms++;
      _w31Plan = null;
      _w31PlanStatus = switch (result) {
        SdkSuccess<RewardTransactionRecord>(:final value)
            when value.status == RewardTransactionStatus.committed =>
          RewardPlanPreviewStatus.applied,
        SdkFailure<RewardTransactionRecord>(kind: SdkErrorKind.conflict) =>
          RewardPlanPreviewStatus.stale,
        _ => RewardPlanPreviewStatus.failed,
      };
    });
  }

  Future<void> _inventoryGrant(String itemId, int quantity) async {
    final result = await _inventory.grant(
      lines: [InventoryLine(itemId: itemId, quantity: quantity)],
      transactionId: 'demo_grant_${DateTime.now().microsecondsSinceEpoch}',
    );
    if (!mounted) return;
    setState(() {
      _inventoryStatus = result is SdkFailure<InventorySnapshot>
          ? 'Grant fail: ${result.message}'
          : 'Granted $quantity x $itemId';
    });
  }

  /// FEAT-96: preview a combined currency+item reward, show it in a confirm
  /// dialog, then execute the SAME plan only if the user confirms — the
  /// "show what you'll receive before committing" flow the preview API was
  /// built for.
  Future<void> _previewAndClaimReward(BuildContext context) async {
    final preview = _progressionPipeline.preview(
      source: RewardSource.other,
      transactionId: 'plan_${DateTime.now().microsecondsSinceEpoch}',
      currencyLines: const [RewardLine(currency: 'gem', amount: 15)],
      itemLines: const [InventoryLine(itemId: 'potion', quantity: 1)],
    );
    if (preview is SdkFailure<RewardPlan>) {
      if (!mounted) return;
      setState(() => _rewardPlanStatus = 'Preview fail: ${preview.message}');
      return;
    }
    final plan = (preview as SdkSuccess<RewardPlan>).value;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Claim reward?',
      message: 'You will receive +15 gem and +1 potion.',
      confirmLabel: 'Claim reward now',
      cancelLabel: 'Not now',
    );
    if (!confirmed) return;

    final result = await _progressionPipeline.executePlan(plan);
    if (!mounted) return;
    setState(() {
      _rewardPlanStatus = result is SdkFailure<RewardTransactionRecord>
          ? 'Claim fail: ${result.message}'
          : 'Claimed +15 gem, +1 potion';
    });
  }

  Future<void> _inventoryConsume(String itemId, int quantity) async {
    final result = await _inventory.consume(
      lines: [InventoryLine(itemId: itemId, quantity: quantity)],
      transactionId: 'demo_consume_${DateTime.now().microsecondsSinceEpoch}',
    );
    if (!mounted) return;
    setState(() {
      _inventoryStatus = result is SdkFailure<InventorySnapshot>
          ? 'Consume fail: ${result.message}'
          : 'Consumed $quantity x $itemId';
    });
  }

  Future<void> _runAssetDemoPreload(String scenario) async {
    setState(() {
      _assetDemoScenario = scenario;
      _assetDemoStatus = 'showcase_preload_loading'.tr;
    });
    final result = await _assetPreload.preload(_assetDemoManifest);
    if (!mounted) return;
    setState(() {
      if (result is SdkSuccess<void>) {
        _assetSession.markReady();
        _assetSession.start();
        _assetDemoStatus = 'showcase_preload_ok'.tr;
      } else if (result is SdkFailure<void>) {
        _assetDemoStatus = 'Preload fail: ${result.message}';
      }
    });
  }

  // Sample world map: 3 completed (with stars), 1 unlocked, 4 locked —
  // LevelSelectGrid itself holds no progress state, this is what a real
  // save/progress system would hand in.
  final List<LevelState> _levelStates = const [
    LevelState.completed,
    LevelState.completed,
    LevelState.completed,
    LevelState.unlocked,
    LevelState.locked,
    LevelState.locked,
    LevelState.locked,
    LevelState.locked,
  ];
  final Map<int, int> _levelStars = const {1: 3, 2: 2, 3: 1};

  // FEAT-55: RewardChoicePanel demo — panel itself never grants anything,
  // this is where the "grant nằm trong RewardTransactionPipeline" callback
  // would actually call it in a real game; here just a toast.
  final List<RewardChoiceOption> _rewardChoices = const [
    RewardChoiceOption(
      id: 'coin_pack',
      label: 'Coin pack',
      icon: Icons.monetization_on,
      lines: [RewardLine(currency: 'coin', amount: 100)],
    ),
    RewardChoiceOption(
      id: 'gem_pack',
      label: 'Gem pack',
      icon: Icons.diamond,
      lines: [RewardLine(currency: 'gem', amount: 10)],
    ),
    RewardChoiceOption(
      id: 'skin',
      label: 'Exclusive skin',
      icon: Icons.palette,
      locked: true,
      lockedReason: 'Reach level 10',
    ),
  ];

  bool _networkConnected = true;
  bool _showShimmer = true;

  // DailyLoginCalendarWidget / EnergyBar demos wire to a real service
  // instance — self-registered here (permanent: true, like main.dart's own
  // singletons) if a host app hasn't already put one, so this section works
  // standalone in a widget test too. `StorageService(null)` is the same
  // safe in-memory fallback `storage_service.dart` already uses when
  // `SharedPreferences.getInstance()` fails at boot.
  late final DailyLoginService _dailyLogin;
  late final EnergyService _energy;
  late final PersistentCooldownService _cooldown;
  late final ConsentStateService _consent;
  late final FakeConnectivitySignal _connectivitySignal;
  late final ConnectivityCoordinator _connectivity;
  bool _demoProbeSucceeds = true;
  int _demoQueueRanCount = 0;
  late final ConsentGatedAnalyticsProvider _gatedAnalytics;
  int _demoAnalyticsEventCount = 0;
  late final _DemoAnalyticsStorage _analyticsDemoStorage;
  late final PrivacyAwareAnalyticsQueue _analyticsQueue;
  int _analyticsUploadedCount = 0;
  String? _analyticsFlushStatus;
  bool _analyticsUploadFails = true;
  bool _failNextAnalyticsAckPersistence = false;
  late final DeepLinkCommandRouter _deepLinks;
  final _deepLinkController = TextEditingController(
    text: 'roycasualkit://open/level/5',
  );
  String? _deepLinkLog;
  String get _effectiveDeepLinkLog => _deepLinkLog ?? 'showcase_dl_initial'.tr;
  late RemoteConfigService _versionGateRemoteConfig;
  late AppVersionGateController _versionGate;
  String _versionGateScenario = 'ok';
  late final AppSessionTracker _sessionTracker;
  late final PlatformCapabilityRegistry _platformCapabilities;
  // FEAT-47: coordinator instance riêng cho demo, KHÔNG dùng chung với
  // GameDemoScreen's real Flame session — kịch bản lỗi ở đây cố tình giả
  // lập (không có asset thật để load trong template RoyGame), nên tách
  // biệt để không ảnh hưởng session thật của game demo.
  late final AssetPreloadCoordinator _assetPreload;
  static const _assetSessionTag = 'widget-showcase-asset-session';
  late final GameSessionController _assetSession;
  String _assetDemoScenario = 'ok';
  String? _assetDemoStatus;
  String get _effectiveAssetDemoStatus =>
      _assetDemoStatus ?? 'showcase_preload_initial'.tr;
  // FEAT-58: instance riêng, KHÔNG dùng chung _assetPreload/_assetSession ở
  // trên — 2 demo minh hoạ 2 khía cạnh khác nhau (preload thuần vs
  // transition state machine), dùng chung sẽ làm rối UX của cả 2.
  late final SceneTransitionController _sceneTransition;
  SceneWipeShape _sceneWipeShape = SceneWipeShape.iris;
  int _sceneRevision = 1;
  bool _sceneDemoForceFail = false;
  // FEAT-43: curve riêng cho demo — max level 3, level 3 mở khoá 50 gem qua
  // RewardTransactionPipeline thật (không giả lập).
  static const _progressionCurve = [
    LevelDefinition(level: 1, xpToNext: 100),
    LevelDefinition(level: 2, xpToNext: 200),
    LevelDefinition(
      level: 3,
      xpToNext: 0,
      unlockRewardLines: [RewardLine(currency: 'gem', amount: 50)],
    ),
  ];
  late final EconomyWallet _progressionWallet;
  late final RewardTransactionPipeline _progressionPipeline;
  late final PlayerProgressionService _progression;
  // FEAT-54: presents whatever LevelUpEvents _grantProgressionXp collected
  // from _progression.onLevelUp during its grantXp call — the overlay
  // never calls grantXp/pipeline.grant itself.
  final _levelUpController = LevelUpOverlayController();
  late final InventoryService _inventory;
  String _inventoryStatus = '';
  String _rewardPlanStatus = '';
  // FEAT-56: InventoryGrid demo's own selection — the grid never tracks
  // this itself (see class doc), a caller re-passes it after onSlotTap.
  int? _selectedInventorySlotId;
  late final OfflineOutboxService _outbox;
  int _outboxCounter = 0;
  bool _outboxBusy = false;
  final Map<String, String> _outboxConflictKeys = {};
  final Map<String, String> _outboxConflictRefs = {};
  int _outboxConflictRefCounter = 0;
  late final AchievementService _achievements;
  late final LocalScoreboardService _scoreboard;
  // IDEA-48: toggles the demo between topN(3) (always the leaders) and
  // entriesAround('You', radius: 1) (the classic "you're #N" window) — the
  // 2 API are genuinely different results once 'You' isn't in the top 3.
  bool _showRankAround = false;
  int _battlePassProgress = 500;
  int _piggyBankAmount = 250;
  bool _scratchPrizeRevealed = false;
  bool _faqExpanded = false;
  int _staggeredGridTaps = 0;
  String _lastRadialAction = 'none';
  String _lastSwipeAction = 'none';
  String _avatarGroupStatus = 'none';
  final _emojiBurstKey = GlobalKey<FloatingEmojiBurstState>();
  int _streakRepairCount = 0;
  int _flashSaleBuys = 0;
  int _offlineCollectedCoins = 0;
  int _offlineDoubleRequests = 0;
  int _prestigeConfirms = 0;
  int _prestigeCancels = 0;
  int _demoShieldCount = 1;
  int _demoProtectedStreak = 12;
  int _demoShieldRepairs = 0;
  int _demoShieldDismissals = 0;
  int _demoVipTier = 1;
  int _demoVipPoints = 400;
  int _demoVipPerkTaps = 0;
  bool _demoInboxRead = false;
  bool _demoInboxClaimed = false;
  int _demoInboxClaimTaps = 0;
  int _demoRankPromotions = 0;
  int _demoRankShares = 0;
  int _demoOpenedOfferCount = 0;
  int _demoOpenedEventCount = 0;
  int _demoTrackXp = 150;
  bool _demoPremiumTrack = false;
  final Set<String> _demoClaimedTrackIds = {};
  int _demoTrackClaimCount = 0;
  int _demoComebackClaims = 0;
  int _demoCollectionItemTaps = 0;
  int _demoGuildTotal = 300;
  int _demoGuildPersonal = 125;
  int _demoGuildClaims = 0;
  int _demoLeaderboardRefreshes = 0;
  int _demoFriendInvites = 1;
  int _demoFriendInviteClaims = 0;
  int _demoFriendInviteCopies = 0;
  int _demoCraftCount = 0;
  int _demoCraftedShields = 0;
  int _demoUpgradeLevel = 3;
  int _demoUpgradeCount = 0;
  int _demoAchievementClaimCount = 0;
  int _demoCharacterTaps = 0;
  String _demoSelectedCharacter = 'knight';
  CharacterCollectionFilter _demoCharacterFilter =
      CharacterCollectionFilter.all;
  int _demoTeamMemberTaps = 0;
  String _demoLastPromotedMember = 'none';
  String _demoLastKickedMember = 'none';
  FriendRequestAction? _demoFriendBusy;
  String _demoFriendResult = 'none';

  Future<void> _demoRespondToFriend(FriendRequestAction action) async {
    if (_demoFriendBusy != null) return;
    setState(() => _demoFriendBusy = action);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() {
      _demoFriendBusy = null;
      _demoFriendResult = action.name;
    });
  }

  int _demoBadgeSlotTaps = 0;
  HapticChoreographer? _demoHapticChoreographer;
  bool _demoHapticBusy = false;
  String? _demoHapticSelected = 'soft';
  int _demoA11yCloseCount = 0;
  int _demoContrastEdits = 0;
  int _demoDiagnosticsShares = 0;
  String? _demoTitleId = 'explorer';
  String _demoLockedTitleHint = 'none';
  int _demoProfileWins = 42;
  int _demoProfileEditCount = 0;
  bool _demoProfileOpen = false;
  String _demoFrameId = 'classic';
  String _demoFrameLockedHint = 'none';
  int _demoChipWins = 3;
  bool _demoChipOpen = false;
  int _demoStreak = 8;
  final Set<int> _demoStreakClaimed = <int>{};
  bool _demoLevelInfoOpen = false;
  int _demoXp = 40;
  bool _demoQuestBoardOpen = false;
  final int _demoQuestCompleted = 2;
  int _demoQuestClaimable = 2;
  bool _demoClanChatOpen = false;
  int _demoClanUnread = 3;
  int _demoGiftLivesSentCount = 0;
  GiftLivesRequestState _demoGiftLivesState = GiftLivesRequestState.pending;
  final List<TeamMemberItem> _demoTeamMembers = [
    const TeamMemberItem(
      id: 'ana',
      name: 'Ana',
      role: TeamRole.leader,
      trophies: 4200,
      isOnline: true,
    ),
    const TeamMemberItem(
      id: 'bao',
      name: 'Bao Nguyen',
      role: TeamRole.elder,
      trophies: 1800,
      lastSeenText: '5m ago',
    ),
    const TeamMemberItem(
      id: 'cy',
      name: 'Cy',
      role: TeamRole.member,
      trophies: 300,
      isSelf: true,
    ),
  ];
  String _demoLastOpenedAchievement = 'none';
  String _demoLastLeaderboardPlayer = 'none';
  int _demoComebackViews = 0;
  bool _demoComebackExpired = false;
  final DateTime _demoInboxExpiresAt = DateTime.now().add(
    const Duration(minutes: 15),
  );
  static const _demoVipThresholds = [500, 1000, 2000];
  ChestTier _chestTier = ChestTier.wood;

  int? get _demoVipNextPoints => _demoVipTier - 1 < _demoVipThresholds.length
      ? _demoVipThresholds[_demoVipTier - 1]
      : null;

  void _addDemoVipPoints() {
    setState(() {
      _demoVipPoints += 250;
      final next = _demoVipNextPoints;
      if (next != null && _demoVipPoints >= next) {
        _demoVipTier++;
      }
    });
  }

  void _useDemoStreakShield() {
    if (_demoShieldCount <= 0) return;
    setState(() {
      _demoShieldCount--;
      _demoProtectedStreak++;
    });
  }

  bool _chestOpened = false;
  final GlobalKey _hintTargetKey = GlobalKey();
  bool _hintVisible = true;
  TapHintGesture _hintGesture = TapHintGesture.tap;
  int _hintTargetTaps = 0;
  int _boosterHammerCount = 2;
  int _boosterBombCount = 0;
  String _lastBoosterAction = 'none';
  int _lastSelectedPathLevel = 0;
  int _tieredLeaderboardScore = 15420;
  bool _tieredLeaderboardRankShifted = false;
  int _milestoneClaims = 0;
  int _winStreak = 0;
  int _winStreakInfoTaps = 0;
  String get _winStreakMultiplier => _winStreak >= 5
      ? 'x3'
      : _winStreak >= 3
      ? 'x2'
      : _winStreak > 0
      ? 'x1.5'
      : 'x1';
  int _moveHintCount = 3;
  int _moveHintShown = 0;
  int _moveHintRefillCount = 0;
  String _moveHintFeedback = 'none';
  int _weeklyChallengeProgress = 20;
  final Set<int> _weeklyChallengeClaimed = {};
  int _weeklyChallengeClaims = 0;
  int? _multiplierWheelWon;
  final _multiplierWheelController = CoinMultiplierWheelController();
  int _seasonEventTaps = 0;
  double _seasonEventProgress = 0.45;
  bool _seasonEventEnded = false;
  late final DateTime _seasonEventEndsAt = DateTime.now().add(
    const Duration(days: 2, hours: 14),
  );
  int _comboMultiplier = 1;
  double _comboProgress = 0.0;
  bool _flashSaleExpired = false;
  late final DateTime _flashSaleEndsAt = DateTime.now().add(
    const Duration(hours: 1, minutes: 29, seconds: 59),
  );
  String _candyRadioMode = 'Classic';
  bool _candyCheckboxEnabled = false;
  final _candySearchController = TextEditingController();
  String? _debouncedSearch;
  Set<String> _selectedFilters = const {};
  bool _piggyBankUnlocked = false;
  bool _chestRewardRevealed = false;
  bool _battlePassVipEnabled = false;
  final Set<String> _battlePassClaimedFree = {};
  final Set<String> _battlePassClaimedVip = {};

  // FEAT-52: toggles AdaptiveGameHud's debugShowBounds demo control.
  bool _hudDebugBounds = false;

  void _submitRandomScore() {
    final score = 1000 + _rng.stream('leaderboard_demo').nextInt(15000);
    ReplayRecorder.maybe?.record('leaderboard_submit', {
      'expectedOutcome': score,
    });
    setState(() => _scoreboard.submitScore('You', score));
  }

  List<BattlePassMilestone> get _battlePassMilestones => [
    for (var i = 1; i <= 30; i++)
      BattlePassMilestone(
        id: 'tier_$i',
        requiredProgress: i * 100,
        freeRewards: [RewardLine(currency: 'coin', amount: 50 * i)],
        vipRewards: [RewardLine(currency: 'gem', amount: 2 * i)],
      ),
  ];

  Future<void> _claimBattlePassMilestone(
    String id,
    BattlePassTrack track,
  ) async {
    final milestone = _battlePassMilestones.firstWhere((item) => item.id == id);
    final result = await _progressionPipeline.grant(
      source: RewardSource.other,
      transactionId: 'battle_pass:$id:${track.name}',
      lines: track == BattlePassTrack.free
          ? milestone.freeRewards
          : milestone.vipRewards,
    );
    if (!mounted || result is! SdkSuccess<RewardTransactionRecord>) return;
    setState(() {
      (track == BattlePassTrack.free
              ? _battlePassClaimedFree
              : _battlePassClaimedVip)
          .add(id);
    });
  }

  void _claimDailyLogin() => setState(() => _dailyLogin.claimToday());

  void _consumeEnergy() => setState(() => _energy.consumeEnergy());

  int _livesRefillTaps = 0;

  // EnergyService has no "refill" API by design — what a refill means (shop,
  // ad, friend request) is the caller's call. The demo just counts the tap
  // and grants a short infinite-lives window so the HUD visibly reacts.
  Future<void> _refillLives() async {
    await _energy.grantInfiniteLives(const Duration(seconds: 20));
    if (!mounted) return;
    setState(() => _livesRefillTaps++);
  }

  // ENH-90: rescheduleEnergyReminder/rescheduleStreakReminder (IDEA-62)
  // had no demo anywhere in example/ — only unit-test coverage (a mocked
  // platform channel) since they shipped. `.maybe ?? Get.put(...)` — same
  // lazy self-registration convention as _energy/_dailyLogin above — so
  // this section works standalone in a widget test too, not just under
  // main.dart's real bootstrap (which already registers ReminderService
  // via the `reminders` module).
  late final ReminderService _reminder =
      ReminderService.maybe ?? Get.put(ReminderService(), permanent: true);
  String? _energyReminderStatus;
  String? _streakReminderStatus;

  Future<void> _rescheduleEnergyReminder() async {
    await rescheduleEnergyReminder(energy: _energy, reminder: _reminder);
    final delay = energyFullReminderDelay(_energy);
    if (!mounted) return;
    setState(() {
      _energyReminderStatus = delay == null
          ? 'showcase_reminder_cancelled_full'.tr
          : 'showcase_reminder_set_minutes'.trParams({
              'minutes': '${delay.inMinutes}',
              'seconds': '${delay.inSeconds}',
            });
    });
  }

  Future<void> _rescheduleStreakReminder() async {
    await rescheduleStreakReminder(
      dailyLogin: _dailyLogin,
      reminder: _reminder,
    );
    final canClaim = _dailyLogin.canClaimToday();
    if (!mounted) return;
    setState(() {
      _streakReminderStatus = !canClaim
          ? 'showcase_reminder_cancelled_claimed'.tr
          : 'showcase_reminder_set_hours'.trParams({
              'hours': '${streakExpiringReminderDelay(_dailyLogin).inHours}',
            });
    });
  }

  // IDEA-13: WheelSpinner demo — the wheel never picks its own result, so
  // the demo's own RNG decides which index to spin to.
  static final _wheelSegments = [
    WheelSegment(label: '10', color: NeonTheme.cyan),
    WheelSegment(label: '50', color: NeonTheme.magenta),
    WheelSegment(label: '100', color: NeonTheme.lime),
    WheelSegment(label: 'Jackpot', color: NeonTheme.gold),
    WheelSegment(label: '20', color: NeonTheme.purple),
    WheelSegment(label: '5', color: NeonTheme.red),
  ];
  final _wheelController = WheelSpinnerController();
  // Each press mounts a ConsentBanner under a fresh flowId so the demo can be
  // repeated (a flow id is only shown once per install).
  int _consentBannerDemoRuns = 0;
  int _wheelTicks = 0;

  void _spinWheel() {
    final segment = _rng.stream('wheel_spin').nextInt(_wheelSegments.length);
    // IDEA-42: recorded (no-op if ReplayRecorder.start() was never called)
    // so a QA session capturing this demo can later replay the exact same
    // spins via `replayCapsule` — 'expectedOutcome' is that helper's own
    // divergence-check convention.
    ReplayRecorder.maybe?.record('wheel_spin', {'expectedOutcome': segment});
    _wheelController.spin(segment);
  }

  void _bumpCoins() => setState(() => _coins += 25);

  // FEAT-12: fly 5 coins from the button toward the CurrencyCounter's
  // GlobalKey, bumping the displayed value by 5 (25 ~/ 5) per arrival so
  // the running total lands on +25 once the last coin lands.
  void _flyCoins() {
    const totalAmount = 25;
    const coinCount = 5;
    final size = MediaQuery.of(context).size;
    CoinFlyOverlay.show(
      context,
      from: Offset(size.width / 2, size.height - 80),
      targetKey: _coinCounterKey,
      coinCount: coinCount,
      onArrive: () {
        if (mounted) setState(() => _coins += totalAmount ~/ coinCount);
      },
    );
  }

  // FEAT-21: fire several in quick succession — the "spam" test the task
  // asks for. Each self-cleans via FloatingComboText.show, no state to
  // track here.
  void _spamComboText() {
    for (var i = 0; i < 5; i++) {
      Future.delayed(Duration(milliseconds: i * 90), () {
        if (!mounted) return;
        FloatingComboText.show(
          context,
          text: '+${(i + 1) * 10}',
          color: NeonTheme.gold,
        );
      });
    }
  }

  void _cycleStars() => setState(() => _starsEarned = (_starsEarned + 1) % 4);

  void _bumpProgress() =>
      setState(() => _progress = (_progress + 0.2) > 1 ? 0 : _progress + 0.2);

  void _bumpLevelGoal() => setState(() {
    if (_strawberryGoalProgress < 15) {
      _strawberryGoalProgress++;
    } else if (_iceGoalProgress < 8) {
      _iceGoalProgress++;
    } else {
      _strawberryGoalProgress = 0;
      _iceGoalProgress = 0;
    }
  });

  List<GoalItem> get _levelGoalItems => [
    GoalItem(
      id: 'strawberries',
      label: 'Strawberries',
      icon: const Icon(Icons.favorite_rounded, color: Color(0xFFE53935)),
      target: 15,
      current: _strawberryGoalProgress,
    ),
    GoalItem(
      id: 'ice',
      label: 'Ice Blocks',
      icon: const Icon(Icons.ac_unit_rounded, color: Color(0xFF29B6F6)),
      target: 8,
      current: _iceGoalProgress,
    ),
  ];

  List<BoosterSlot> get _showcaseBoosterSlots => [
    BoosterSlot(
      id: 'hammer',
      label: 'Hammer',
      iconData: Icons.build_rounded,
      count: _boosterHammerCount,
    ),
    BoosterSlot(
      id: 'bomb',
      label: 'Bomb',
      iconData: Icons.sports_volleyball_rounded,
      count: _boosterBombCount,
    ),
    BoosterSlot(
      id: 'shuffle',
      label: 'Shuffle',
      iconData: Icons.shuffle_rounded,
      count: 1,
      cooldown: const Duration(seconds: 45),
    ),
    BoosterSlot(
      id: 'laser',
      label: 'Laser',
      iconData: Icons.highlight_rounded,
      isLocked: true,
    ),
  ];

  void _flashLoadingOverlay() {
    setState(() => _showLoadingOverlay = true);
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _showLoadingOverlay = false);
    });
  }

  Future<void> _runConfirmDialog() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete save?',
      message: 'This cannot be undone.',
      confirmLabel: 'ok'.tr,
      cancelLabel: 'cancel'.tr,
      color: NeonTheme.red,
      icon: Icons.delete_outline_rounded,
    );
    if (!mounted) return;
    ToastBanner.show(
      context,
      message: confirmed ? 'Confirmed' : 'Cancelled',
      color: confirmed ? NeonTheme.lime : NeonTheme.muted,
    );
  }

  Future<void> _runBottomSheet() {
    return showCommonBottomSheet<void>(
      context,
      color: NeonTheme.cyan,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SectionHeader(title: 'Quick actions'),
          const SizedBox(height: NeonTheme.s16),
          CommonListTile(
            title: 'Restart level',
            leading: Icon(Icons.replay_rounded, color: NeonTheme.cyan),
            onTap: Get.back,
          ),
          const SizedBox(height: NeonTheme.s8),
          CommonListTile(
            title: 'Share score',
            leading: Icon(Icons.share_rounded, color: NeonTheme.magenta),
            onTap: Get.back,
          ),
        ],
      ),
    );
  }

  // IDEA-06: proves the VictoryCardTemplate -> RepaintBoundary ->
  // shareScoreCard wiring described in that widget's doc comment actually
  // works end-to-end, not just that the card renders.
  Future<void> _shareVictoryCard() {
    return shareScoreCard(
      boundaryKey: _victoryCardKey,
      levelText: 'Level 50 Complete!',
      sharePositionContext: context,
    );
  }

  void _showBoughtToast() {
    ToastBanner.show(context, message: 'Purchased!', color: NeonTheme.lime);
  }

  // IDEA-47: ShopItemCard demo — simulates "IAP already verified by the
  // store/server" (no real in_app_purchase backend here) then calls
  // straight into PurchaseLedgerService, same as a real PurchaseSeam
  // adapter would after a real receipt check.
  late final PurchaseLedgerService _purchases;

  static const _removeAdsSku = 'remove_ads';
  static const _gemsSku = 'gems';

  void _buyGems(int amount) {
    setState(() => _purchases.grantConsumable(_gemsSku, amount));
    _showBoughtToast();
  }

  void _buyRemoveAds() {
    setState(() => _purchases.grantPermanent(_removeAdsSku));
    _showBoughtToast();
  }

  void _openRewardPopup() => setState(() => _rewardPopupOpen = true);

  void _closeRewardPopup() => setState(() => _rewardPopupOpen = false);

  void _fireConfetti() {
    setState(() {
      _confettiTrigger++;
      _confettiActive = true;
    });
  }

  Future<void> _previewHapticPattern(HapticPattern pattern) async {
    if (_demoHapticBusy) return;
    final choreographer = _demoHapticChoreographer ??= HapticChoreographer();
    setState(() => _demoHapticBusy = true);
    choreographer.play(pattern);
    final delay = pattern.pulses.fold<Duration>(
      Duration.zero,
      (sum, pulse) => sum + pulse.delayAfter,
    );
    await Future<void>.delayed(delay + const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _demoHapticBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    // IDEA-43: any achievement unlock anywhere on this screen (see the
    // "Achievements" demo card below) shows a ToastBanner via
    // AchievementUnlockListener — reuses the existing toast, no new overlay
    // plumbing.
    // FEAT-54: wraps the whole screen, same "overlay everything" pattern
    // as PauseOverlay/NeonDialog.overlay — works over any content
    // (including, in a real game, a full-screen Flame GameWidget).
    return LevelUpOverlay(
      controller: _levelUpController,
      onSkipTap: _levelUpController.skip,
      child: AchievementUnlockListener(
        child: ReviewPromptTrigger(
          winStreakEvents: _reviewWinStreakController.stream,
          minWinStreak: 3,
          // Demo-only fake "show the native prompt" call (this package
          // stays neutral of the concrete `in_app_review` package/SDK —
          // see `in_app_review_helper.dart`'s own doc comment) — a real
          // consumer app passes `() => InAppReview.instance.requestReview()`.
          showReview: () async {
            if (mounted) setState(() => _reviewPromptShown++);
          },
          child: Scaffold(
            body: Stack(
              children: [
                NeonBg(
                  child: SafeArea(
                    child: Column(
                      children: [
                        NeonAppBar(
                          title: 'Widget Kit',
                          color: NeonTheme.magenta,
                        ),
                        Expanded(
                          child: ListView(
                            key: const ValueKey('widgetShowcaseList'),
                            padding: const EdgeInsets.all(NeonTheme.s16),
                            children: [
                              const SectionHeader(
                                title: 'Buttons & Interactive',
                              ),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'CommonButton',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s16,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    CommonButton(
                                      key: _spotlightTargetKey,
                                      label: 'Primary',
                                      width: 140,
                                      onTap: () {},
                                    ),
                                    CommonButton(
                                      label: 'Secondary',
                                      width: 140,
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () {},
                                    ),
                                    CommonButton(
                                      label: 'Danger',
                                      width: 140,
                                      variant: CommonButtonVariant.danger,
                                      onTap: () {},
                                    ),
                                    CommonButton(
                                      icon: Icons.settings_rounded,
                                      variant: CommonButtonVariant.icon,
                                      onTap: () {},
                                    ),
                                    // IDEA-53: loading state — blocks re-tap and
                                    // shows a spinner for a fake 1.5s async call.
                                    CommonButton(
                                      label: 'Simulate async',
                                      width: 180,
                                      loading: _commonButtonLoading,
                                      onTap: _simulateAsyncButton,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'AsyncCommonButton',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s16,
                                  children: [
                                    // FEAT-50: self-managed loading→success, no
                                    // manual bool needed like the demo above.
                                    AsyncCommonButton(
                                      label: 'Save',
                                      width: 160,
                                      onPressed: () => Future<void>.delayed(
                                        const Duration(milliseconds: 1200),
                                      ),
                                    ),
                                    AsyncCommonButton(
                                      label: 'Fails',
                                      width: 160,
                                      variant: CommonButtonVariant.danger,
                                      onPressed: () => Future<void>.delayed(
                                        const Duration(milliseconds: 800),
                                        () => throw Exception('demo error'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CandyToggleSwitch',
                                child: Row(
                                  children: [
                                    CandyToggleSwitch(
                                      key: const Key('showcaseCandyToggle'),
                                      value: _toggleOn,
                                      onChanged: (v) =>
                                          setState(() => _toggleOn = v),
                                    ),
                                    const SizedBox(width: NeonTheme.s16),
                                    Text(_toggleOn ? 'On' : 'Off'),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'HoldToConfirmButton',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s16,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    HoldToConfirmButton(
                                      label: 'Delete',
                                      onConfirm: () =>
                                          setState(() => _holdToConfirmCount++),
                                    ),
                                    HoldToConfirmButton(
                                      label: 'Reset',
                                      shape: HoldToConfirmShape.linear,
                                      width: 180,
                                      onConfirm: () =>
                                          setState(() => _holdToConfirmCount++),
                                    ),
                                    Text('Confirmed: $_holdToConfirmCount'),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'SegmentedTabBar',
                                child: SegmentedTabBar(
                                  labels: const ['Easy', 'Normal', 'Hard'],
                                  selectedIndex: _tabIndex,
                                  onChanged: (i) =>
                                      setState(() => _tabIndex = i),
                                ),
                              ),
                              _Demo(
                                label: 'IconBadgeButton',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconBadgeButton(
                                      icon: Icons.notifications_rounded,
                                      semanticLabel: 'Notifications',
                                      showBadge: true,
                                      onTap: () {},
                                    ),
                                    const SizedBox(width: NeonTheme.s24),
                                    IconBadgeButton(
                                      icon: Icons.mail_rounded,
                                      semanticLabel: 'Mail',
                                      badgeCount: _mailBadgeCount,
                                      onTap: () =>
                                          setState(() => _mailBadgeCount++),
                                    ),
                                  ],
                                ),
                              ),
                              // Hidden if AudioManager isn't registered — the
                              // example app always registers it (see main.dart),
                              // so it renders here.
                              const _Demo(
                                label: 'SoundToggleFab',
                                child: SoundToggleFab(),
                              ),
                              _Demo(
                                label: 'AudioManager audio ducking (IDEA-45)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'showcase_duck_desc'.tr,
                                      style: TextStyle(
                                        color: NeonTheme.inkSoft,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'duckCount: $_duckDemoCount'
                                      '${_duckDemoCount > 0 ? ' (bgm ducked)' : ''}',
                                      style: TextStyle(
                                        color: NeonTheme.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Play SFX (duck bgm)',
                                      onTap: _playDuckDemo,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'showcase_throttle_desc'.tr,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        children: [
                                          CommonButton(
                                            label:
                                                'showcase_throttle_btn_no'.tr,
                                            onTap: () => setState(
                                              () => _plainTapCount++,
                                            ),
                                          ),
                                          Text(
                                            'showcase_throttle_count'.trParams({
                                              'count': '$_plainTapCount',
                                            }),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: NeonTheme.s16),
                                    Expanded(
                                      child: Column(
                                        children: [
                                          CommonButton(
                                            label:
                                                'showcase_throttle_btn_yes'.tr,
                                            onTap: _throttledIncrement,
                                          ),
                                          Text(
                                            'showcase_throttle_count'.trParams({
                                              'count': '$_throttledTapCount',
                                            }),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CandyTextField',
                                child: CandyTextField(
                                  controller: _candyTextFieldController,
                                  hintText: 'Player name',
                                  prefixIcon: Icons.person_outline,
                                  validator: (v) => (v == null || v.isEmpty)
                                      ? 'showcase_textfield_empty'.tr
                                      : null,
                                ),
                              ),
                              _Demo(
                                label: 'CandySlider',
                                child: SizedBox(
                                  width: 280,
                                  child: CandySlider(
                                    key: const Key('showcaseCandySlider'),
                                    value: _candySliderValue,
                                    onChanged: (v) =>
                                        setState(() => _candySliderValue = v),
                                  ),
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Feedback & Overlay'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'LoadingOverlay',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 120,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(18),
                                        child: Stack(
                                          children: [
                                            Container(color: NeonTheme.cardAlt),
                                            if (_showLoadingOverlay)
                                              const LoadingOverlay(
                                                message: 'Loading...',
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Show for 1.2s',
                                      onTap: _flashLoadingOverlay,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ToastBanner',
                                child: Wrap(
                                  spacing: NeonTheme.s8,
                                  runSpacing: NeonTheme.s8,
                                  children: [
                                    CommonButton(
                                      label: 'Show toast',
                                      onTap: () => ToastBanner.show(
                                        context,
                                        message: 'Saved!',
                                        color: NeonTheme.lime,
                                      ),
                                    ),
                                    CommonButton(
                                      key: const Key('showcaseQueueToasts'),
                                      label: 'Queue 3 toasts',
                                      onTap: () {
                                        for (final m in [
                                          'One',
                                          'Two',
                                          'Three',
                                        ]) {
                                          ToastBanner.show(
                                            context,
                                            message: m,
                                            duration: const Duration(
                                              milliseconds: 900,
                                            ),
                                            queue: true,
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ItemFlyOverlay',
                                child: Builder(
                                  builder: (ctx) => CommonButton(
                                    label: 'Fly items',
                                    onTap: () {
                                      final box =
                                          ctx.findRenderObject() as RenderBox?;
                                      final pos = box != null && box.attached
                                          ? box.localToGlobal(Offset.zero)
                                          : const Offset(100, 300);
                                      ItemFlyOverlay.show(
                                        ctx,
                                        from: pos,
                                        to: Offset(pos.dx + 120, pos.dy - 150),
                                        itemCount: 4,
                                        icon: Icons.star_rounded,
                                        color: NeonTheme.gold,
                                      );
                                    },
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'RewardSequenceCoordinator',
                                child: Container(
                                  padding: const EdgeInsets.all(NeonTheme.s16),
                                  decoration: BoxDecoration(
                                    color: NeonTheme.cardAlt,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: RewardSequenceCoordinator(
                                    stepDuration: const Duration(
                                      milliseconds: 200,
                                    ),
                                    banner: Text(
                                      'Stage Clear!',
                                      style: TextStyle(
                                        color: NeonTheme.ink,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 20,
                                      ),
                                    ),
                                    content: Text(
                                      '3 Stars Earned',
                                      style: TextStyle(
                                        color: NeonTheme.gold,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    actionButton: CommonButton(
                                      label: 'Claim All',
                                      onTap: () {},
                                    ),
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'TooltipBubble',
                                child: Wrap(
                                  spacing: NeonTheme.s24,
                                  runSpacing: NeonTheme.s16,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    TooltipBubble.text('Tap to pop!'),
                                    TooltipBubble(
                                      color: NeonTheme.cyan,
                                      direction: TooltipPointerDirection.down,
                                      child: Text(
                                        'Combo x3',
                                        style: TextStyle(
                                          color: NeonTheme.ink,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'BottomSheetPanel + showCommonBottomSheet',
                                child: CommonButton(
                                  label: 'Open sheet',
                                  onTap: _runBottomSheet,
                                ),
                              ),
                              _Demo(
                                label: 'ConfirmDialog (showConfirmDialog)',
                                child: CommonButton(
                                  label: 'Delete...',
                                  variant: CommonButtonVariant.danger,
                                  onTap: _runConfirmDialog,
                                ),
                              ),
                              _Demo(
                                label: 'Network Banner',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: NetworkStatusBanner(
                                        key: const Key('networkBannerDemo'),
                                        connected: _networkConnected,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: _networkConnected
                                          ? 'Go offline'
                                          : 'Go online',
                                      variant: _networkConnected
                                          ? CommonButtonVariant.danger
                                          : CommonButtonVariant.primary,
                                      onTap: () => setState(
                                        () => _networkConnected =
                                            !_networkConnected,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ConnectivityCoordinator (FEAT-62)',
                                child: StreamBuilder<ConnectivityState>(
                                  stream: _connectivity.stateStream,
                                  initialData: _connectivity.state,
                                  builder: (context, snapshot) {
                                    final state =
                                        snapshot.data ?? _connectivity.state;
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: NetworkStatusBanner.stream(
                                            key: const Key(
                                              'connectivityCoordinatorBanner',
                                            ),
                                            connected:
                                                _connectivity.connectedStream,
                                            initialConnected: false,
                                          ),
                                        ),
                                        const SizedBox(height: NeonTheme.s8),
                                        Text('State: ${state.name}'),
                                        const SizedBox(height: NeonTheme.s16),
                                        Wrap(
                                          spacing: NeonTheme.s8,
                                          children: [
                                            CommonButton(
                                              label: 'Interface up',
                                              variant:
                                                  CommonButtonVariant.secondary,
                                              onTap: () => _connectivitySignal
                                                  .setHasInterface(true),
                                            ),
                                            CommonButton(
                                              label: 'Interface down',
                                              variant:
                                                  CommonButtonVariant.danger,
                                              onTap: () => _connectivitySignal
                                                  .setHasInterface(false),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: NeonTheme.s8),
                                        CommonButton(
                                          label: _demoProbeSucceeds
                                              ? 'Probe: OK (tap to break it)'
                                              : 'Probe: FAILING (tap to fix it)',
                                          onTap: () => setState(
                                            () => _demoProbeSucceeds =
                                                !_demoProbeSucceeds,
                                          ),
                                        ),
                                        const SizedBox(height: NeonTheme.s16),
                                        Text(
                                          'showcase_queue_status'.trParams({
                                            'pending':
                                                '${_connectivity.queueLength}',
                                            'ran': '$_demoQueueRanCount',
                                          }),
                                        ),
                                        const SizedBox(height: NeonTheme.s8),
                                        CommonButton(
                                          label: 'Enqueue demo sync task',
                                          onTap: () => setState(
                                            () => _connectivity.enqueue(
                                              QueuedTask(
                                                idempotencyKey: 'demo_sync',
                                                run: () async => setState(
                                                  () => _demoQueueRanCount++,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              _Demo(
                                label: 'DeepLinkCommandRouter (FEAT-60)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CandyTextField(
                                      key: const Key('deepLinkUriField'),
                                      controller: _deepLinkController,
                                      hintText: 'Deep link URI',
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          label: 'Simulate link',
                                          onTap: () async {
                                            final uri = Uri.tryParse(
                                              _deepLinkController.text,
                                            );
                                            if (uri == null) {
                                              setState(
                                                () => _deepLinkLog =
                                                    'showcase_dl_invalid'.tr,
                                              );
                                              return;
                                            }
                                            final result = await _deepLinks
                                                .handleUri(uri);
                                            if (!mounted) return;
                                            setState(
                                              () => _deepLinkLog =
                                                  'outcome: ${result.outcome.name}',
                                            );
                                          },
                                        ),
                                        CommonButton(
                                          label:
                                              'showcase_simulate_duplicate'.tr,
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () async {
                                            final uri = Uri.tryParse(
                                              _deepLinkController.text,
                                            );
                                            if (uri == null) return;
                                            final result = await _deepLinks
                                                .handleUri(uri);
                                            if (!mounted) return;
                                            setState(
                                              () => _deepLinkLog =
                                                  'outcome: ${result.outcome.name}',
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Text(_effectiveDeepLinkLog),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'showcase_dl_adb_hint'.trParams({
                                        'cmd':
                                            'adb shell am start -a android.intent.action.VIEW '
                                            '-d "roycasualkit://open/level/5"',
                                      }),
                                      style: TextStyle(
                                        color: NeonTheme.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'AppVersionGate (FEAT-59)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CommonButton(
                                      label: 'showcase_scenario_btn'.trParams({
                                        'scenario': _versionGateScenario,
                                      }),
                                      onTap: () async {
                                        const order = [
                                          'ok',
                                          'soft',
                                          'force',
                                          'maintenance',
                                        ];
                                        final next =
                                            order[(order.indexOf(
                                                      _versionGateScenario,
                                                    ) +
                                                    1) %
                                                order.length];
                                        // Instance MỚI mỗi lần đổi scenario —
                                        // RemoteConfigService.init() không reset
                                        // _config khi load asset lỗi (giữ config
                                        // cũ làm fallback, đúng ý ENH-58), nên
                                        // gọi lại init() nhiều lần trên CÙNG 1
                                        // instance sẽ TÍCH LUỸ key cũ thay vì
                                        // thay hẳn — không đúng ý demo "đổi hẳn
                                        // sang scenario khác".
                                        final remoteConfig = RemoteConfigService(
                                          assetPath:
                                              'assets/nonexistent_app_version_gate.json',
                                          fetchRemote: () async {
                                            switch (next) {
                                              case 'soft':
                                                return {
                                                  'appVersionRecommended':
                                                      '9999.0.0',
                                                };
                                              case 'force':
                                                return {
                                                  'appVersionMinimum':
                                                      '9999.0.0',
                                                };
                                              case 'maintenance':
                                                return {
                                                  'appVersionMaintenanceActive':
                                                      true,
                                                  'appVersionMaintenanceMessage':
                                                      'showcase_maintenance_msg'
                                                          .tr,
                                                };
                                              default:
                                                return {};
                                            }
                                          },
                                        );
                                        await remoteConfig.init();
                                        if (!mounted) return;
                                        setState(() {
                                          _versionGateScenario = next;
                                          _versionGateRemoteConfig =
                                              remoteConfig;
                                          _versionGate =
                                              AppVersionGateController(
                                                remoteConfig: remoteConfig,
                                              );
                                        });
                                      },
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SizedBox(
                                        height: 320,
                                        child: AppVersionGateOverlay(
                                          decision: _versionGate.decisionFor(
                                            kAppVersion,
                                          ),
                                          config: _versionGate.config,
                                          launchStore: (url) async {
                                            ToastBanner.show(
                                              context,
                                              message: 'showcase_store_toast'
                                                  .trParams({'url': url}),
                                              color: NeonTheme.cyan,
                                            );
                                            return true;
                                          },
                                          onSoftDismiss: () => setState(
                                            () => _versionGate
                                                .recordSoftPromptDismissed(),
                                          ),
                                          child: Container(
                                            color: NeonTheme.card,
                                            alignment: Alignment.center,
                                            child: Text(
                                              'showcase_app_content'.tr,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Shimmer Loading',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_showShimmer)
                                      const Column(
                                        children: [
                                          ShimmerPlaceholder(
                                            height: 48,
                                            borderRadius: 12,
                                          ),
                                          SizedBox(height: NeonTheme.s8),
                                          ShimmerPlaceholder(
                                            height: 48,
                                            borderRadius: 12,
                                          ),
                                        ],
                                      )
                                    else
                                      const CommonListTile(
                                        title: 'Shop item loaded',
                                        subtitle: 'Content ready',
                                      ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: _showShimmer
                                          ? 'Show loaded content'
                                          : 'Show shimmer',
                                      onTap: () => setState(
                                        () => _showShimmer = !_showShimmer,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Progress & Reward'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'LevelGoalTracker (FEAT-125)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    LevelGoalTracker(goals: _levelGoalItems),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      key: const Key('bumpLevelGoalBtn'),
                                      label: 'Collect goal item (+1)',
                                      onTap: _bumpLevelGoal,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ProgressBarStars',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ProgressBarStars(progress: _progress),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: '+20% progress',
                                      onTap: _bumpProgress,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CircularProgressRing',
                                child: CircularProgressRing(
                                  progress: _progress,
                                  label: '${(_progress * 100).round()}%',
                                ),
                              ),
                              _Demo(
                                label: 'GoldenShimmerText (FEAT-108)',
                                child: Center(
                                  child: GoldenShimmerText(
                                    'JACKPOT 1,000,000',
                                    fontSize: 26,
                                    color: NeonTheme.gold,
                                    stroke: NeonTheme.ink,
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'StarRating',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StarRating(
                                      earned: _starsEarned,
                                      animate: false,
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Cycle stars',
                                      onTap: _cycleStars,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StarChestProgressHud (FEAT-134)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StarChestProgressHud(
                                      currentStars: _starChestAccumulated,
                                      targetStars: 20,
                                      onOpenChestTap: () => setState(() {
                                        _starChestOpenedCount++;
                                        _starChestAccumulated =
                                            (_starChestAccumulated - 20).clamp(
                                              0,
                                              999,
                                            );
                                        _starChestFeedback =
                                            'Opened Star Chest!';
                                      }),
                                      onInfoTap: () => setState(() {
                                        _starChestFeedback =
                                            'Need ${20 - _starChestAccumulated} more stars';
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Star Chest status: $_starChestFeedback · Opened: $_starChestOpenedCount',
                                      key: const Key('starChestShowcaseStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'starChestAddStarsBtn',
                                          ),
                                          label: 'Add +5 stars',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _starChestAccumulated += 5;
                                            _starChestFeedback =
                                                'Earned 5 stars';
                                          }),
                                        ),
                                        CommonButton(
                                          key: const Key('starChestResetBtn'),
                                          label: 'Reset stars',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _starChestAccumulated = 15;
                                            _starChestFeedback = 'none';
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CurrencyCounter',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Wrap (not Row) — on a narrower effective
                                    // width (larger system font scale / display
                                    // zoom, e.g. reproduced on a real Samsung
                                    // device with font_scale 1.08 + a density
                                    // override), 3 fixed-width items in a plain
                                    // Row(mainAxisSize.min) overflow instead of
                                    // shrinking; Wrap just flows the 3rd item to
                                    // a new line instead.
                                    Wrap(
                                      spacing: NeonTheme.s16,
                                      runSpacing: NeonTheme.s8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        CurrencyCounter(
                                          key: _coinCounterKey,
                                          value: _coins,
                                        ),
                                        CommonButton(
                                          label: '+25',
                                          width: 90,
                                          onTap: _bumpCoins,
                                        ),
                                        // FEAT-12: coins fly from the bottom of
                                        // the screen to this CurrencyCounter's
                                        // GlobalKey, bumping the value on arrival
                                        // instead of jumping instantly.
                                        CommonButton(
                                          label: 'Fly +25',
                                          width: 110,
                                          color: NeonTheme.gold,
                                          onTap: _flyCoins,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    // Idle-game scale value — shows
                                    // fmtNumCompact's K/M/B rounding (ENH-11)
                                    // instead of a raw digit string.
                                    const CurrencyCounter(value: 12345678),
                                  ],
                                ),
                              ),
                              _Demo(
                                // FloatingComboText.show() inserts into the root
                                // Overlay (screen-wide), so it pops centered over
                                // the whole screen rather than inside this card —
                                // tap repeatedly to see the spam behavior.
                                label: 'FloatingComboText',
                                child: CommonButton(
                                  label: 'Spam combo x5',
                                  color: NeonTheme.gold,
                                  onTap: _spamComboText,
                                ),
                              ),
                              _Demo(
                                label: 'RewardPopup',
                                child: CommonButton(
                                  label: 'Show reward',
                                  color: NeonTheme.gold,
                                  onTap: _openRewardPopup,
                                ),
                              ),
                              _Demo(
                                key: const Key('pooledParticleBurstDemo'),
                                label: 'PooledParticleBurst (FEAT-106)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 140,
                                      width: double.infinity,
                                      child: Stack(
                                        children: [
                                          PooledParticleBurst(
                                            key: _pooledBurstKey,
                                            particleCount: 50,
                                            onBurstFinished: () {
                                              if (mounted) {
                                                setState(
                                                  () =>
                                                      _particleBurstsCompleted++,
                                                );
                                              }
                                            },
                                          ),
                                          Center(
                                            child: Icon(
                                              Icons.stars_rounded,
                                              color: NeonTheme.gold,
                                              size: 32,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'Completed: $_particleBurstsCompleted · '
                                      'Objects created: ${_pooledBurstKey.currentState?.totalCreated ?? 0}',
                                      key: const Key('pooledBurstStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Burst 50 particles',
                                      color: NeonTheme.gold,
                                      onTap: () =>
                                          _pooledBurstKey.currentState?.burst(),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ConfettiOverlay',
                                child: SizedBox(
                                  height: 160,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Align(
                                        alignment: Alignment.bottomCenter,
                                        child: CommonButton(
                                          label: 'Trigger',
                                          onTap: _fireConfetti,
                                        ),
                                      ),
                                      if (_confettiActive)
                                        Positioned.fill(
                                          child: ConfettiOverlay(
                                            key: ValueKey(_confettiTrigger),
                                            onFinished: () {
                                              if (mounted) {
                                                setState(
                                                  () => _confettiActive = false,
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              _Demo(
                                // Highlights the "Primary" CommonButton up in
                                // Buttons & Interactive (keyed via
                                // _spotlightTargetKey) — scroll up after
                                // dismissing to see which one it was.
                                label: 'SpotlightOverlay',
                                child: CommonButton(
                                  label: 'Start tutorial',
                                  onTap: _startTutorial,
                                ),
                              ),
                              _Demo(
                                label: 'TutorialSequence',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CommonButton(
                                      label: 'Start 2-step tutorial',
                                      onTap: _startTutorialSequence,
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Start from JSON (IDEA-35)',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: _startTutorialSequenceFromJson,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'OnboardingCoordinatorService (IDEA-54)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Next eligible flow: '
                                      '${_onboarding.nextEligibleFlow() ?? "(none — all seen)"}',
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Run next onboarding flow',
                                      onTap:
                                          _onboarding.nextEligibleFlow() == null
                                          ? null
                                          : _runNextOnboardingFlow,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'BadgeDot',
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Icon(
                                      Icons.notifications_none_rounded,
                                      size: 32,
                                      color: NeonTheme.ink,
                                    ),
                                    const Positioned(
                                      top: -2,
                                      right: -2,
                                      child: BadgeDot(pulse: true, radar: true),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StreakCounter',
                                child: const StreakCounter(days: 7),
                              ),
                              _Demo(
                                label: 'CountdownChip',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // No key here (BUG-30 fix demo): tapping
                                    // "Restart 15s" changes `target` on this SAME
                                    // CountdownChip instance — didUpdateWidget
                                    // must pick up the new target and restart the
                                    // ticking, not require a remount to notice it.
                                    CountdownChip(
                                      target: _countdownTarget,
                                      onDone: () => ToastBanner.show(
                                        context,
                                        message: 'Countdown done!',
                                        color: NeonTheme.orange,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Restart 15s',
                                      onTap: () => setState(
                                        () => _countdownTarget = DateTime.now()
                                            .add(const Duration(seconds: 15)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'PersistentCooldownService + CooldownCountdownChip',
                                child: Obx(() {
                                  // Obx tracks whichever .obs .value getters
                                  // run inside this closure — reading
                                  // revision.value here is what makes it
                                  // rebuild on start/cancel; remainingOf()
                                  // itself touches no Rx value.
                                  _cooldown.revision.value;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CooldownCountdownChip(
                                        remaining: _cooldown.remainingOf(
                                          'demo_booster',
                                        ),
                                        onDone: () => ToastBanner.show(
                                          context,
                                          message: 'Booster cooldown ready!',
                                          color: NeonTheme.cyan,
                                        ),
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      CommonButton(
                                        label: 'Start 12s cooldown',
                                        onTap: () => _cooldown.start(
                                          'demo_booster',
                                          const Duration(seconds: 12),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'Page Dots',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 80,
                                      child: PageView(
                                        controller: _dotsPageController,
                                        onPageChanged: (i) =>
                                            setState(() => _dotsPageIndex = i),
                                        children: List.generate(
                                          4,
                                          (i) => Container(
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: NeonTheme.cardAlt,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              'Page ${i + 1}',
                                              style: TextStyle(
                                                color: NeonTheme.ink,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Center(
                                      child: PaginatedDotsIndicator(
                                        key: const Key('showcasePageDots'),
                                        count: 4,
                                        currentIndex: _dotsPageIndex,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              _Demo(
                                label: 'DailyLoginCalendarWidget',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DailyLoginCalendarWidget(
                                      currentStreakDay:
                                          _dailyLogin.currentStreakDay,
                                      claimedDaysInCycle:
                                          _dailyLogin.claimedDaysInCycle,
                                      canClaimToday: _dailyLogin
                                          .canClaimToday(),
                                      onClaim: _claimDailyLogin,
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    // IDEA-49: longestStreakEver keeps counting
                                    // past the 7-day calendar cycle and never
                                    // resets, unlike currentStreakDay above.
                                    Text(
                                      'Longest streak ever: '
                                      '${_dailyLogin.longestStreakEver}',
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'EnergyBar / LivesHeartHud (FEAT-126)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    EnergyBar(
                                      currentEnergy: _energy.currentEnergy,
                                      maxEnergy: _energy.maxEnergy,
                                      timeUntilNextEnergy:
                                          _energy.timeUntilNextEnergy,
                                      hasInfiniteLives:
                                          _energy.hasInfiniteLives,
                                      onRefillTap: _refillLives,
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          label: 'Consume 1 energy',
                                          onTap: _consumeEnergy,
                                        ),
                                        Text(
                                          'Refills: $_livesRefillTaps',
                                          key: const Key('livesRefillStatus'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'rescheduleEnergyReminder / '
                                    'rescheduleStreakReminder (ENH-90)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _energyReminderStatus ??
                                          'showcase_reminder_unchecked'.tr,
                                      style: TextStyle(color: NeonTheme.ink),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Reschedule energy reminder',
                                      onTap: _rescheduleEnergyReminder,
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Text(
                                      _streakReminderStatus ??
                                          'showcase_reminder_unchecked'.tr,
                                      style: TextStyle(color: NeonTheme.ink),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Reschedule streak reminder',
                                      onTap: _rescheduleStreakReminder,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'WheelSpinner',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    WheelSpinner(
                                      backgroundColor: NeonTheme.card,
                                      segments: _wheelSegments,
                                      controller: _wheelController,
                                      onTick: () =>
                                          setState(() => _wheelTicks++),
                                      onSpinEnd: (segment) => ToastBanner.show(
                                        context,
                                        message: 'Landed on ${segment.label}!',
                                        color: NeonTheme.gold,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Spin',
                                      onTap: _spinWheel,
                                    ),
                                    Text(
                                      'Wheel ticks: $_wheelTicks',
                                      key: const Key('wheelTickStatus'),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Layout & Cards'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'CardFlip3D (FEAT-103)',
                                child: Column(
                                  children: [
                                    GestureDetector(
                                      onTap: () => setState(
                                        () => _cardFlipped = !_cardFlipped,
                                      ),
                                      child: SizedBox(
                                        width: 180,
                                        height: 120,
                                        child: CardFlip3D(
                                          isFlipped: _cardFlipped,
                                          front: Container(
                                            decoration: BoxDecoration(
                                              color: NeonTheme.purple,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              boxShadow: NeonTheme.drop(),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.help_outline_rounded,
                                                  color: Colors.white,
                                                  size: 36,
                                                ),
                                                SizedBox(height: 6),
                                                Text(
                                                  'Tap to reveal',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          back: Container(
                                            decoration: BoxDecoration(
                                              color: NeonTheme.gold,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              boxShadow: NeonTheme.drop(),
                                            ),
                                            alignment: Alignment.center,
                                            child: const Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.star_rounded,
                                                  color: Colors.white,
                                                  size: 40,
                                                ),
                                                SizedBox(height: 6),
                                                Text(
                                                  'SSR HERO!',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: _cardFlipped
                                          ? 'Flip back'
                                          : 'Reveal card',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(
                                        () => _cardFlipped = !_cardFlipped,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CommonListTile',
                                child: Column(
                                  children: [
                                    CommonListTile(
                                      title: 'Daily Reward',
                                      subtitle: 'Claim your coins',
                                      leading: Icon(
                                        Icons.card_giftcard_rounded,
                                        color: NeonTheme.magenta,
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                      ),
                                      onTap: () {},
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonListTile(
                                      title: 'Leaderboard',
                                      leading: Icon(
                                        Icons.leaderboard_rounded,
                                        color: NeonTheme.cyan,
                                      ),
                                      onTap: () {},
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'LeaderboardList (IDEA-46: LocalScoreboardService)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    LeaderboardList(
                                      entries: [
                                        for (final entry
                                            in _showRankAround
                                                ? _scoreboard.entriesAround(
                                                    'You',
                                                    radius: 1,
                                                  )
                                                : _scoreboard.topN(3))
                                          LeaderboardEntry(
                                            rank: entry.rank,
                                            name: entry.name,
                                            score: entry.score,
                                            highlighted: entry.name == 'You',
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Submit random score',
                                      onTap: _submitRandomScore,
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: _showRankAround
                                          ? 'Show top 3'
                                          : 'Show rank around me (IDEA-48)',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(
                                        () =>
                                            _showRankAround = !_showRankAround,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'TieredLeaderboardRow (FEAT-139)',
                                child: Column(
                                  children: [
                                    TieredLeaderboardRow(
                                      rank: _tieredLeaderboardRankShifted
                                          ? 1
                                          : 2,
                                      playerName: 'RoyPlayer',
                                      score: '$_tieredLeaderboardScore',
                                      tier: LeaderboardTier.diamond,
                                      zone: TierZone.promotion,
                                      isCurrentPlayer: true,
                                      onTap: () => ToastBanner.show(
                                        context,
                                        message: 'You tapped your profile',
                                        color: NeonTheme.gold,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    TieredLeaderboardRow(
                                      rank: _tieredLeaderboardRankShifted
                                          ? 2
                                          : 1,
                                      playerName: 'Elena',
                                      score: '15,000',
                                      tier: LeaderboardTier.gold,
                                      zone: TierZone.safe,
                                      onTap: () => ToastBanner.show(
                                        context,
                                        message: 'Elena tapped',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    TieredLeaderboardRow(
                                      rank: 18,
                                      playerName: 'Bob',
                                      score: '4,200',
                                      tier: LeaderboardTier.silver,
                                      zone: TierZone.demotion,
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key('tieredRankBumpBtn'),
                                          label: '+500 score (climb rank)',
                                          onTap: () => setState(() {
                                            _tieredLeaderboardScore += 500;
                                            _tieredLeaderboardRankShifted =
                                                true;
                                          }),
                                        ),
                                        CommonButton(
                                          key: const Key('tieredRankResetBtn'),
                                          label: 'Reset rank demo',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _tieredLeaderboardScore = 15420;
                                            _tieredLeaderboardRankShifted =
                                                false;
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'QuestBoardPanel (IDEA-44)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    QuestBoardPanel(
                                      quests: [
                                        _localizedQuest(_questWinMatches),
                                        _localizedQuest(_questUseBooster),
                                      ],
                                      onClaim: _claimQuest,
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'showcase_btn_win_one'.tr,
                                      onTap: _bumpQuestProgress,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'EmptyStatePlaceholder',
                                child: const EmptyStatePlaceholder(
                                  icon: Icons.inbox_outlined,
                                  message: 'Nothing here yet.',
                                ),
                              ),
                              _Demo(
                                label: 'RetryErrorState',
                                child: RetryErrorState.fromSdkFailure(
                                  const SdkFailure(
                                    kind: SdkErrorKind.network,
                                    message: 'Could not reach the server.',
                                  ),
                                  compact: true,
                                  onRetry: () => Future<void>.delayed(
                                    const Duration(milliseconds: 800),
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'AvatarFrame',
                                child: AvatarFrame(
                                  color: NeonTheme.magenta,
                                  child: Container(
                                    color: NeonTheme.cardAlt,
                                    alignment: Alignment.center,
                                    child: Text(
                                      'RB',
                                      style: TextStyle(
                                        color: NeonTheme.ink,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'StackedAvatarGroup (FEAT-120)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    StackedAvatarGroup(
                                      key: const Key('stackedAvatarDemo'),
                                      maxAvatars: 3,
                                      semanticLabel: 'Online friends',
                                      onOverflowTap: () => setState(
                                        () => _avatarGroupStatus =
                                            'Opened 3 more',
                                      ),
                                      items: [
                                        for (final label in [
                                          'A',
                                          'B',
                                          'C',
                                          'D',
                                          'E',
                                          'F',
                                        ])
                                          StackedAvatarItem.widget(
                                            ColoredBox(
                                              color: NeonTheme.cardAlt,
                                              child: Center(child: Text(label)),
                                            ),
                                            semanticLabel: 'Friend $label',
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Avatar group: $_avatarGroupStatus',
                                      key: const Key('stackedAvatarStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'VictoryCardTemplate (share_helper wiring)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    RepaintBoundary(
                                      key: _victoryCardKey,
                                      child: VictoryCardTemplate(
                                        key: ValueKey(
                                          _victoryStarBurstRevision,
                                        ),
                                        title: 'Level 50 Complete!',
                                        statLines: const [
                                          'Score: 12,340',
                                          'Time: 01:23',
                                        ],
                                        starsEarned: 3,
                                        onStarPopped: (index) {
                                          if (mounted) {
                                            setState(
                                              () => _victoryStarsPopped.add(
                                                index,
                                              ),
                                            );
                                          }
                                        },
                                        avatar: const CircleAvatar(
                                          child: Text('RB'),
                                        ),
                                        qrData:
                                            'https://example.com/invite/abc123',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Star burst: ${_victoryStarsPopped.join(', ')}',
                                      key: const Key('victoryStarBurstStatus'),
                                    ),
                                    CommonButton(
                                      label: 'Replay star burst',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(() {
                                        _victoryStarsPopped.clear();
                                        _victoryStarBurstRevision++;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Share',
                                      width: 140,
                                      onTap: _shareVictoryCard,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'GameOverCardTemplate',
                                child: GameOverCardTemplate(
                                  title: 'Out of moves!',
                                  message: 'So close — try again?',
                                  icon: Icons.sentiment_dissatisfied_rounded,
                                  statLines: const ['Score: 1,200'],
                                  primaryActionLabel: 'Retry',
                                  onPrimaryAction: () => ToastBanner.show(
                                    context,
                                    message: 'Retry tapped',
                                    color: NeonTheme.cyan,
                                  ),
                                  secondaryActionLabel: 'Home',
                                  onSecondaryAction: () => ToastBanner.show(
                                    context,
                                    message: 'Home tapped',
                                    color: NeonTheme.muted,
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'BackupRestorePanel',
                                child: BackupRestorePanel(
                                  secret: 'showcase-demo-secret',
                                  onExport: (json) async {
                                    _lastBackup = json;
                                  },
                                  onImport: () async => _lastBackup,
                                ),
                              ),
                              _Demo(
                                label: 'SaveSlotManager (IDEA-56)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    for (final slot in _saveSlots.listSlots())
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: NeonTheme.s8,
                                        ),
                                        child: CommonListTile(
                                          title: slot.displayName,
                                          subtitle:
                                              'Demo score: ${_demoScoreFor(slot.id)}'
                                              '${slot.id == _saveSlots.activeSlotId ? " • Active" : ""}',
                                          trailing: IconButton(
                                            icon: Icon(
                                              Icons.delete_outline_rounded,
                                              color: NeonTheme.red,
                                            ),
                                            onPressed: () => _deleteSaveSlot(
                                              slot.id,
                                              slot.displayName,
                                            ),
                                          ),
                                          onTap: () =>
                                              _setActiveSaveSlot(slot.id),
                                        ),
                                      ),
                                    if (_saveSlots.listSlots().isEmpty)
                                      const Padding(
                                        padding: EdgeInsets.only(
                                          bottom: NeonTheme.s8,
                                        ),
                                        child: Text('No slots yet.'),
                                      ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: CommonButton(
                                            label: 'Create slot',
                                            onTap: _createSaveSlot,
                                          ),
                                        ),
                                        const SizedBox(width: NeonTheme.s8),
                                        Expanded(
                                          child: CommonButton(
                                            label: '+10 score',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap:
                                                _saveSlots.activeSlotId == null
                                                ? null
                                                : _addDemoScoreToActiveSlot,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CloudSaveStatusCard (Wave 19)',
                                child: CloudSaveStatusCard(
                                  status: _recoveryCloudBusy
                                      ? CloudSaveStatus.syncing
                                      : _recoveryCloudStatus,
                                  busy: _recoveryCloudBusy,
                                  pendingCount:
                                      _recoveryCloudStatus ==
                                          CloudSaveStatus.synced
                                      ? 0
                                      : 2,
                                  lastSyncText:
                                      _recoveryCloudStatus ==
                                          CloudSaveStatus.synced
                                      ? 'Synced just now'
                                      : 'Last synced earlier',
                                  onSync: _simulateCloudSync,
                                ),
                              ),
                              _Demo(
                                label: 'SaveConflictPicker (Wave 19)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SaveConflictPicker(
                                      local: SaveConflictSummary(
                                        revision: 'local-demo-r1',
                                        savedAtText: 'This device · 10:20',
                                        progressText: 'Level 8 · 320 stars',
                                      ),
                                      cloud: SaveConflictSummary(
                                        revision: 'cloud-demo-r1',
                                        savedAtText: 'Cloud · 10:18',
                                        progressText: 'Level 12 · 280 stars',
                                      ),
                                      onResolve: _resolveRecoveryConflict,
                                    ),
                                    if (_recoveryChoice != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 8),
                                        child: Text(
                                          'Kept: ${_recoveryChoice!.name}',
                                          key: const ValueKey(
                                            'recoveryConflictResult',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CheckpointResumeCard (Wave 19)',
                                child: CheckpointResumeCard(
                                  checkpoint: _recoveryCheckpointAvailable
                                      ? CheckpointSummary(
                                          revision: 'checkpoint-demo-r1',
                                          savedAtText: 'Saved 10 minutes ago',
                                          progressText:
                                              'Level 14 · 3 moves left',
                                        )
                                      : null,
                                  onResume: (_) async {},
                                  onStartNew: _startNewRecoveryGame,
                                ),
                              ),
                              _Demo(
                                label: 'SaveSlotPicker (FEAT-143)',
                                child: SaveSlotPicker(
                                  slots: _pickerSlots,
                                  activeSlotId: _pickerActiveSlotId,
                                  maxSlots: 3,
                                  onSelect: _onPickerSelect,
                                  onCreate: _onPickerCreate,
                                  onDelete: _onPickerDelete,
                                ),
                              ),
                              _Demo(
                                label: 'ConsentStateService (FEAT-61)',
                                child: Obx(() {
                                  // Obx tracks whichever .obs .value getters run
                                  // inside this closure — reading revision.value
                                  // is what makes it rebuild on grant/deny/reset.
                                  _consent.revision.value;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Analytics: ${_consent.statusOf(ConsentCategory.analytics).name}',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Grant analytics',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _consent.grant(
                                              ConsentCategory.analytics,
                                            ),
                                          ),
                                          CommonButton(
                                            label: 'Deny analytics',
                                            variant: CommonButtonVariant.danger,
                                            onTap: () => _consent.deny(
                                              ConsentCategory.analytics,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Text(
                                        'Personalization: ${_consent.statusOf(ConsentCategory.personalization).name}',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Grant personalization',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _consent.grant(
                                              ConsentCategory.personalization,
                                            ),
                                          ),
                                          CommonButton(
                                            label: 'Deny personalization',
                                            variant: CommonButtonVariant.danger,
                                            onTap: () => _consent.deny(
                                              ConsentCategory.personalization,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Text(
                                        'Demo events actually logged: $_demoAnalyticsEventCount',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      CommonButton(
                                        label: 'Log demo event (gated)',
                                        onTap: () => _gatedAnalytics.logEvent(
                                          'demo_event',
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'PrivacyAwareAnalyticsQueue (FEAT-98)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Analytics queue — Pending: ${_analyticsQueue.pendingCount} · '
                                      'Dropped: ${_analyticsQueue.auditSnapshot.totalDropped} · '
                                      'Uploaded: $_analyticsUploadedCount',
                                    ),
                                    if (_analyticsFlushStatus != null)
                                      Text(
                                        'Storage demo: $_analyticsFlushStatus',
                                      ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      runSpacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          label: 'Queue valid + PII',
                                          onTap: () async {
                                            await _analyticsQueue
                                                .enqueueDurably(
                                                  'demo_level_start',
                                                  {
                                                    'level': 1,
                                                    'email':
                                                        'redacted@example.com',
                                                  },
                                                );
                                            if (mounted) setState(() {});
                                          },
                                        ),
                                        CommonButton(
                                          label: 'Queue rejected',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () async {
                                            await _analyticsQueue.enqueueDurably(
                                              'demo_level_start',
                                              const {
                                                'email':
                                                    'never-persisted@example.com',
                                              },
                                            );
                                            if (mounted) setState(() {});
                                          },
                                        ),
                                        CommonButton(
                                          label: 'Flush fail',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () async {
                                            _analyticsUploadFails = true;
                                            await _analyticsQueue.flush();
                                            if (mounted) setState(() {});
                                          },
                                        ),
                                        CommonButton(
                                          label: 'Fail next ACK save',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () {
                                            setState(() {
                                              _analyticsUploadFails = false;
                                              _failNextAnalyticsAckPersistence =
                                                  true;
                                              _analyticsFlushStatus =
                                                  'Next ACK removal will fail (demo storage only)';
                                            });
                                          },
                                        ),
                                        CommonButton(
                                          label: 'Flush success',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () async {
                                            _analyticsUploadFails = false;
                                            final result = await _analyticsQueue
                                                .flush();
                                            if (!mounted) return;
                                            setState(() {
                                              _analyticsFlushStatus =
                                                  result is SdkFailure<int>
                                                  ? 'ACK received; save failed, event retained for retry'
                                                  : 'Flush saved; retry complete';
                                              if (result is SdkSuccess<int>) {
                                                _analyticsUploadedCount +=
                                                    result.value;
                                              }
                                            });
                                          },
                                        ),
                                        CommonButton(
                                          label: 'Revoke + purge',
                                          variant: CommonButtonVariant.danger,
                                          onTap: () async {
                                            _consent.deny(
                                              ConsentCategory.analytics,
                                            );
                                            await _analyticsQueue
                                                .flushPersistence();
                                            if (mounted) setState(() {});
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ExperimentBucketingService (IDEA-57)',
                                child: Obx(() {
                                  _consent.revision.value;
                                  final personalizationGranted = _consent
                                      .isGranted(
                                        ConsentCategory.personalization,
                                      );
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        personalizationGranted
                                            ? 'Experiment "$_demoExperimentKey" → '
                                                  '${_experiments.variantFor(_demoExperimentKey, _demoExperimentVariants)}'
                                            : 'Experiment "$_demoExperimentKey" → '
                                                  'blocked (no personalization consent)',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(
                                        'Device id: '
                                        '${_experiments.anonymousId.substring(0, 8)}…',
                                        style: TextStyle(
                                          color: NeonTheme.muted,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'AppSessionTracker (FEAT-63)',
                                child: Obx(() {
                                  // Obx tracks _consent.revision.value để rebuild
                                  // đúng lúc consent analytics đổi (ảnh hưởng
                                  // analyticsContext() bên dưới).
                                  _consent.revision.value;
                                  final context = _sessionTracker
                                      .analyticsContext();
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Session #${_sessionTracker.current.sequence} '
                                        '(id: ${_sessionTracker.current.sessionId.substring(0, 8)}…)',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(
                                        'Foreground: '
                                        '${fmtDur(_sessionTracker.foregroundDuration)}',
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      CommonButton(
                                        label: 'Refresh',
                                        variant: CommonButtonVariant.secondary,
                                        onTap: () => setState(() {}),
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Text(
                                        context.isEmpty
                                            ? 'showcase_analytics_no_consent'.tr
                                            : 'Analytics context: ${jsonEncode(context)}',
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'PlatformCapabilityRegistry (FEAT-71)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Platform: ${_platformCapabilities.snapshot.platformKind.name}',
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Haptics: ${_platformCapabilities.snapshot.supportsHaptics}  '
                                      '· Shaders: ${_platformCapabilities.snapshot.supportsShaders}',
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Notifications: ${_platformCapabilities.snapshot.supportsNotifications}  '
                                      '· Background audio: ${_platformCapabilities.snapshot.supportsBackgroundAudio}',
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Fire haptic (with fallback)',
                                      onTap: () => _platformCapabilities
                                          .withFallback<void>(
                                            supported: _platformCapabilities
                                                .snapshot
                                                .supportsHaptics,
                                            ifSupported: () {
                                              fireHaptic(HapticLevel.light);
                                              ToastBanner.show(
                                                context,
                                                message: 'Haptic fired',
                                                color: NeonTheme.cyan,
                                              );
                                            },
                                            fallback: () => ToastBanner.show(
                                              context,
                                              message:
                                                  'Haptics not supported here — fallback: no-op',
                                              color: NeonTheme.muted,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ContentRevisionHistoryPanel (Wave 22)',
                                child: Column(
                                  children: [
                                    ContentRevisionHistoryPanel(
                                      key: const ValueKey(
                                        'contentRevisionShowcase',
                                      ),
                                      revisions: _contentRevisionSummaries,
                                      currentRevision: _contentCurrentRevision,
                                      onRollback: _restoreContentRevision,
                                    ),
                                    if (_contentRollbackResult != null)
                                      Text(
                                        _contentRollbackResult!,
                                        key: const ValueKey(
                                          'contentRevisionResult',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 33 analytics schema audit',
                                child: EventSchemaAuditCard(
                                  snapshot: EventSchemaAuditSnapshot(
                                    totalValidations: 42,
                                    rejectedCount: 3,
                                    redactedCount: 5,
                                  ),
                                ),
                              ),
                              _Demo(
                                label:
                                    'Wave 32 onboarding queue and experiments',
                                child: Column(
                                  children: [
                                    OnboardingFlowQueueCard(
                                      rows: [
                                        for (final flow in _w32Flows)
                                          OnboardingFlowRow(
                                            flowId: flow.id,
                                            label: flow.label,
                                            priority: flow.priority,
                                            version: 1,
                                            isSeen: _w32Seen.contains(flow.id),
                                            isNext: _w32NextFlowId == flow.id,
                                          ),
                                      ],
                                      onMarkSeen: (id) async =>
                                          setState(() => _w32Seen.add(id)),
                                    ),
                                    Text(
                                      'Demo seen flows: ${_w32Seen.length}',
                                      key: const ValueKey('w32SeenCount'),
                                    ),
                                    const SizedBox(height: 12),
                                    ExperimentVariantAssignmentCard(
                                      rows: [
                                        ExperimentVariantRow(
                                          experimentKey: 'shop_layout',
                                          label: 'Shop layout',
                                          assignedVariant:
                                              _w32Override ?? 'control',
                                          availableVariants: const [
                                            'control',
                                            'wide',
                                          ],
                                          isOverridden: _w32Override != null,
                                        ),
                                      ],
                                      onSelectOverride: (key, variant) async =>
                                          setState(
                                            () => _w32Override = variant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 31 reward preview and audit trail',
                                child: Column(
                                  children: [
                                    RewardPlanPreviewCard(
                                      lines: [
                                        RewardPlanPreviewLine(
                                          label: 'Gems',
                                          amountText: '+50',
                                        ),
                                      ],
                                      status: _w31PlanStatus,
                                      onConfirm: _executeWave31Plan,
                                      onRefresh: _refreshWave31Plan,
                                    ),
                                    Text(
                                      'Demo confirms: $_w31PlanConfirms, refreshes: $_w31PlanRefreshes',
                                      key: const ValueKey('w31PlanCounts'),
                                    ),
                                    const SizedBox(height: 12),
                                    RewardAuditTrailPanel(
                                      rows: [
                                        RewardAuditRow(
                                          sourceLabel: 'Daily login',
                                          timeText: 'Yesterday, 09:10',
                                          summaryText: '1 currency line',
                                          status: RewardAuditStatus.committed,
                                        ),
                                        RewardAuditRow(
                                          sourceLabel: 'Quest',
                                          timeText: 'Today, 10:30',
                                          summaryText:
                                              '2 currency lines, 1 item',
                                          status: RewardAuditStatus.partial,
                                        ),
                                      ],
                                      onResumePending: () async =>
                                          setState(() => _w31Resumes++),
                                    ),
                                    Text(
                                      'Demo reward retries: $_w31Resumes',
                                      key: const ValueKey('w31Resumes'),
                                    ),
                                    const SizedBox(height: 12),
                                    ReplayVerificationResultCard(
                                      status: _w31ReplayChecked
                                          ? ReplayVerificationStatus.matched
                                          : ReplayVerificationStatus.notChecked,
                                      checkedOutcomeCount: _w31ReplayChecked
                                          ? 3
                                          : 0,
                                      onVerifyAgain: () async => setState(
                                        () => _w31ReplayChecked =
                                            !_w31ReplayChecked,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'Wave 29 config, reminder and connectivity',
                                child: Column(
                                  children: [
                                    RemoteConfigHealthCard(
                                      source: _w29ConfigSource,
                                      violationCount: 1,
                                      lastCheckedText: 'Just now',
                                      onRefresh: () async => setState(() {
                                        _w29ConfigSource =
                                            RemoteConfigHealthSource
                                                .remoteMerged;
                                        _w29Refreshes++;
                                      }),
                                    ),
                                    Text(
                                      'Demo config refreshes: $_w29Refreshes',
                                      key: const ValueKey('w29ConfigRefreshes'),
                                    ),
                                    const SizedBox(height: 12),
                                    ReminderPreferencesPanel(
                                      intervalOptions: [
                                        ReminderIntervalOption(
                                          id: 'daily',
                                          label: 'Every day',
                                        ),
                                        ReminderIntervalOption(
                                          id: 'weekly',
                                          label: 'Every week',
                                        ),
                                      ],
                                      enabled: _w29ReminderEnabled,
                                      selectedId: _w29ReminderInterval,
                                      onChanged: (enabled, id) async {
                                        setState(() {
                                          _w29ReminderEnabled = enabled;
                                          _w29ReminderInterval = id;
                                          _w29ReminderChanges++;
                                        });
                                      },
                                    ),
                                    Text(
                                      'Demo reminder changes: $_w29ReminderChanges',
                                      key: const ValueKey('w29ReminderChanges'),
                                    ),
                                    const SizedBox(height: 12),
                                    ConnectivityStatusCard(
                                      state: _w29Connectivity,
                                      queuedCount: 4,
                                      onRetry: () async => setState(() {
                                        _w29Connectivity =
                                            ConnectivityCardState.online;
                                        _w29Retries++;
                                      }),
                                    ),
                                    Text(
                                      'Demo retries: $_w29Retries',
                                      key: const ValueKey('w29Retries'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 28 analytics and restore preview',
                                child: Column(
                                  children: [
                                    AnalyticsQueueStatusCard(
                                      snapshot: AnalyticsQueueSnapshot(
                                        pendingCount: 12,
                                        uploadedCount: 88,
                                        droppedCounts: {
                                          'Rate limited': 4,
                                          'Schema rejected': 2,
                                        },
                                      ),
                                      consentGranted: _w28Consent,
                                      onFlush: () async =>
                                          setState(() => _w28Flushes++),
                                    ),
                                    SwitchListTile(
                                      key: const ValueKey('w28Consent'),
                                      title: const Text(
                                        'Demo analytics consent',
                                      ),
                                      value: _w28Consent,
                                      onChanged: (value) =>
                                          setState(() => _w28Consent = value),
                                    ),
                                    Text(
                                      'Demo flushes: $_w28Flushes',
                                      key: const ValueKey('w28Flushes'),
                                    ),
                                    const SizedBox(height: 12),
                                    SaveRestorePreviewPanel(
                                      slots: [
                                        RestoreSlotPreview(
                                          slotName: 'Hero Slot',
                                          lastPlayedText: 'Yesterday, 16:05',
                                          keyCount: 42,
                                        ),
                                        RestoreSlotPreview(
                                          slotName: 'Speed Run',
                                          lastPlayedText: 'Last week',
                                          keyCount: 19,
                                        ),
                                      ],
                                      appVersionText: '0.6.0',
                                      generatedAtText: 'Today, 10:30',
                                      onConfirmRestore: () async =>
                                          setState(() => _w28Restores++),
                                    ),
                                    Text(
                                      'Demo restores: $_w28Restores',
                                      key: const ValueKey('w28Restores'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 27 QA states',
                                child: Column(
                                  children: [
                                    MemoryWatchdogPanel(
                                      orphans: const [],
                                      recentlyDisposed: [
                                        WatchdogRow(
                                          kindLabel: 'Controller',
                                          ownerText: 'DemoController',
                                          ageText: '2s ago',
                                          labelText: 'sample only',
                                        ),
                                      ],
                                      onRefresh: () async => setState(
                                        () => _w27WatchdogRefreshes++,
                                      ),
                                    ),
                                    Text(
                                      'Demo refreshes: $_w27WatchdogRefreshes',
                                      key: const ValueKey(
                                        'w27WatchdogRefreshes',
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    AnnouncementPreviewCard(
                                      messageText:
                                          'Level 7 complete. 250 coins earned.',
                                      localeLabel: 'English',
                                      categoryLabel: 'Reward',
                                      throttleText: '1.5 seconds per category',
                                      onPreview: () async => setState(
                                        () => _w27AnnouncementPreviews++,
                                      ),
                                    ),
                                    Text(
                                      'Demo previews: $_w27AnnouncementPreviews',
                                      key: const ValueKey(
                                        'w27AnnouncementPreviews',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 26 session and trust inspection',
                                child: Column(
                                  children: [
                                    SessionTimelineInspector(
                                      rows: [
                                        SessionTimelineRow(
                                          offsetText: '00:00',
                                          phaseLabel: 'Ready',
                                        ),
                                        SessionTimelineRow(
                                          offsetText: '00:03',
                                          phaseLabel: 'Playing',
                                        ),
                                        SessionTimelineRow(
                                          offsetText: '00:17',
                                          phaseLabel: 'Won',
                                          detailText: 'Level completion',
                                        ),
                                      ],
                                      durationText: '00:17',
                                      terminalLabel: 'Won',
                                    ),
                                    const SizedBox(height: 12),
                                    EconomyCertificateStatusCard(
                                      status: EconomyCertificateCardStatus
                                          .clockSuspicious,
                                      summaryText:
                                          'Certificate verification result only; no balances shown.',
                                      onVerifyAgain: () async => setState(
                                        () => _w26CertificateVerifications++,
                                      ),
                                    ),
                                    Text(
                                      'Demo rechecks: $_w26CertificateVerifications',
                                      key: const ValueKey(
                                        'w26CertificateRechecks',
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    GuardrailStatusPanel(
                                      rows: [
                                        GuardrailStatusRow(
                                          featureLabel: 'Shop rollout',
                                          metricLabel: 'Crash rate',
                                          state: GuardrailRowState.violated,
                                        ),
                                        GuardrailStatusRow(
                                          featureLabel: 'Quest rollout',
                                          metricLabel: 'Failure rate',
                                          state: GuardrailRowState.ok,
                                          boundsText: 'below 2%',
                                          currentText: '0.4%',
                                        ),
                                        GuardrailStatusRow(
                                          featureLabel: 'Offer rollout',
                                          metricLabel: 'Load time',
                                          state: GuardrailRowState.noData,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 25 operational status',
                                child: Column(
                                  children: [
                                    RemoteKillSwitchPanel(
                                      items: [
                                        KillSwitchItem(
                                          id: 'shop',
                                          label: 'Event shop',
                                          killed: _w25ShopKilled,
                                          sourceLabel: _w25ShopKilled
                                              ? 'Local override'
                                              : 'Bundled default',
                                          localOverride: _w25ShopKilled,
                                        ),
                                        KillSwitchItem(
                                          id: 'remote-event',
                                          label: 'Remote event',
                                          killed: true,
                                          sourceLabel: 'Remote configuration',
                                        ),
                                        if (_w25LocalKilled)
                                          KillSwitchItem(
                                            id: 'local-event',
                                            label: 'Demo local event',
                                            killed: true,
                                            sourceLabel: 'Local override',
                                            localOverride: true,
                                          ),
                                      ],
                                      onKillLocally: (id) async {
                                        setState(() {
                                          if (id == 'shop') {
                                            _w25ShopKilled = true;
                                          }
                                        });
                                      },
                                      onClearOverride: (id) async {
                                        setState(() {
                                          if (id == 'shop') {
                                            _w25ShopKilled = false;
                                          }
                                          if (id == 'local-event') {
                                            _w25LocalKilled = false;
                                          }
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    PlatformCapabilityMatrix(
                                      platformLabel: _platformCapabilities
                                          .snapshot
                                          .platformKind
                                          .name,
                                      rows: [
                                        PlatformCapabilityRow(
                                          label: 'Haptics',
                                          supported: _platformCapabilities
                                              .snapshot
                                              .supportsHaptics,
                                        ),
                                        PlatformCapabilityRow(
                                          label: 'Shaders',
                                          supported: _platformCapabilities
                                              .snapshot
                                              .supportsShaders,
                                        ),
                                        PlatformCapabilityRow(
                                          label: 'Notifications',
                                          supported: _platformCapabilities
                                              .snapshot
                                              .supportsNotifications,
                                        ),
                                        PlatformCapabilityRow(
                                          label: 'Background audio',
                                          supported: _platformCapabilities
                                              .snapshot
                                              .supportsBackgroundAudio,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    DeepLinkResultCard(
                                      status:
                                          DeepLinkResultStatus.handlerFailed,
                                      summaryText: 'Demo result only',
                                      onRetry: () async {},
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'Wave 24 privacy, sync and battery',
                                child: Column(
                                  children: [
                                    ConsentPreferencesPanel(
                                      items: [
                                        ConsentPreferenceItem(
                                          id: 'analytics',
                                          label: 'Analytics',
                                          description: 'Help improve the game.',
                                          status: _w24Analytics,
                                        ),
                                        ConsentPreferenceItem(
                                          id: 'personalization',
                                          label: 'Personalization',
                                          description:
                                              'Tailor content to your play.',
                                          status: _w24Personalization,
                                        ),
                                      ],
                                      onChanged: (id, status) async {
                                        setState(() {
                                          if (id == 'analytics') {
                                            _w24Analytics = status;
                                          } else {
                                            _w24Personalization = status;
                                          }
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    SyncStatusCard(
                                      status: _w24SyncStatus,
                                      lastSyncedText: _w24SyncAttempts == 0
                                          ? 'Yesterday, 16:05'
                                          : 'Just now',
                                      onSync: () async {
                                        setState(() {
                                          _w24SyncStatus = SyncStatus.syncing;
                                          _w24SyncAttempts++;
                                        });
                                        await Future<void>.delayed(
                                          const Duration(milliseconds: 300),
                                        );
                                        if (!mounted) return;
                                        setState(() {
                                          _w24SyncStatus = SyncStatus.synced;
                                        });
                                      },
                                    ),
                                    Text(
                                      'Demo sync attempts: $_w24SyncAttempts',
                                      key: const ValueKey('w24SyncResult'),
                                    ),
                                    const SizedBox(height: 12),
                                    SwitchListTile(
                                      key: const ValueKey('w24BatteryToggle'),
                                      title: const Text(
                                        'Simulate low-battery saver',
                                      ),
                                      value: _w24BatterySaver,
                                      onChanged: (value) => setState(
                                        () => _w24BatterySaver = value,
                                      ),
                                    ),
                                    BatterySaverIndicator(
                                      active: _w24BatterySaver,
                                      batteryPercent: _w24BatterySaver
                                          ? 12
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'Wave 23 prestige, cooldown, data rights',
                                child: Column(
                                  children: [
                                    PrestigeReadinessCard(
                                      current: _w23Coins,
                                      threshold: 1000,
                                      multiplierText:
                                          'Multiplier x${(1 + 0.1 * _w23Prestiges).toStringAsFixed(1)}',
                                      onPrestige: () =>
                                          PrestigeConfirmationCard.show(
                                            context,
                                            currentLevel: _w23Prestiges,
                                            requiredPrestigeValue:
                                                '1,000 demo coins',
                                            currentMultiplier:
                                                1 + 0.1 * _w23Prestiges,
                                            nextMultiplier:
                                                1 + 0.1 * (_w23Prestiges + 1),
                                            rewards: [
                                              PrestigeReward(
                                                icon: Icons.auto_awesome,
                                                label: 'Permanent multiplier',
                                                amount:
                                                    'x${(1 + 0.1 * (_w23Prestiges + 1)).toStringAsFixed(1)}',
                                              ),
                                            ],
                                            onConfirm: () => setState(() {
                                              _w23Coins = 0;
                                              _w23Prestiges++;
                                            }),
                                            onCancel: () {},
                                          ),
                                    ),
                                    OutlinedButton(
                                      key: const ValueKey('w23AddCoins'),
                                      onPressed: () =>
                                          setState(() => _w23Coins += 600),
                                      child: const Text('Add 600 demo coins'),
                                    ),
                                    Text(
                                      'Prestiges: $_w23Prestiges',
                                      key: const ValueKey('w23PrestigeResult'),
                                    ),
                                    const SizedBox(height: 12),
                                    CooldownActionButton(
                                      label: 'Claim booster',
                                      remaining: _w23Cooldown,
                                      onTap: () => setState(() {
                                        _w23CooldownUses++;
                                        _w23Cooldown = const Duration(
                                          seconds: 3,
                                        );
                                      }),
                                      onReady: () => setState(
                                        () => _w23Cooldown = Duration.zero,
                                      ),
                                    ),
                                    Text(
                                      'Claims: $_w23CooldownUses',
                                      key: const ValueKey('w23CooldownResult'),
                                    ),
                                    const SizedBox(height: 12),
                                    PlayerDataRightsPanel(
                                      onExport: () async =>
                                          setState(() => _w23Exports++),
                                      onErase: () async =>
                                          setState(() => _w23Erasures++),
                                    ),
                                    Text(
                                      'Demo exports: $_w23Exports · erasures: $_w23Erasures (no real data touched)',
                                      key: const ValueKey('w23RightsResult'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ContentPackStatusCard (Wave 20)',
                                child: ContentPackStatusCard(
                                  status: _deliveryPackStatus,
                                  contentVersion: _deliveryPackVersion,
                                  updatedAtText: 'Caller demo · local only',
                                  onRefresh: _refreshDeliveryPack,
                                ),
                              ),
                              _Demo(
                                label: 'ScenePreloadStatusPanel (Wave 20)',
                                child: ScenePreloadStatusPanel(
                                  sceneId: 'demo-level-7',
                                  status: _deliverySceneStatus,
                                  progress: _deliverySceneProgress,
                                  itemCount: 5,
                                  busy: _deliverySceneBusy,
                                  onStart: _startDeliveryPreload,
                                  onRetry: _retryDeliveryPreload,
                                  onCancel: _cancelDeliveryPreload,
                                ),
                              ),
                              _Demo(
                                label: 'AssetPreloadCoordinator (FEAT-47)',
                                child: Obx(() {
                                  final progress = _assetPreload.progress.value;
                                  final phase =
                                      _assetSession.snapshot.value.phase;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      LinearProgressIndicator(value: progress),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(
                                        'Progress: ${(progress * 100).toStringAsFixed(0)}%  '
                                        '· Session phase: ${phase.name}',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(_effectiveAssetDemoStatus),
                                      const SizedBox(height: NeonTheme.s16),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        runSpacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Preload OK',
                                            onTap: () =>
                                                _runAssetDemoPreload('ok'),
                                          ),
                                          CommonButton(
                                            label: 'Preload (optional fail)',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _runAssetDemoPreload(
                                              'optionalFail',
                                            ),
                                          ),
                                          CommonButton(
                                            label: 'Preload (required fail)',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _runAssetDemoPreload(
                                              'requiredFail',
                                            ),
                                          ),
                                          CommonButton(
                                            label: 'Cancel',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: _assetPreload.cancel,
                                          ),
                                          CommonButton(
                                            label: 'Retry failed',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () async {
                                              final result = await _assetPreload
                                                  .retryFailed();
                                              if (!mounted) return;
                                              setState(() {
                                                if (result
                                                    is SdkSuccess<void>) {
                                                  _assetSession.markReady();
                                                  _assetSession.start();
                                                  _assetDemoStatus =
                                                      'showcase_preload_retry_ok'
                                                          .tr;
                                                } else if (result
                                                    is SdkFailure<void>) {
                                                  _assetDemoStatus =
                                                      'showcase_preload_retry_fail'
                                                          .trParams({
                                                            'msg':
                                                                result.message,
                                                          });
                                                }
                                              });
                                            },
                                          ),
                                          CommonButton(
                                            label: 'Unload scene',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () {
                                              _assetPreload.unloadScene();
                                              _assetSession.restart();
                                              setState(
                                                () => _assetDemoStatus =
                                                    'showcase_preload_unloaded'
                                                        .tr,
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'SceneTransitionOverlay (FEAT-58)',
                                child: Obx(() {
                                  final phase = _sceneTransition.phase.value;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        height: 320,
                                        child: SceneTransitionOverlay(
                                          controller: _sceneTransition,
                                          wipeShape: _sceneWipeShape,
                                          onRetry: () => _sceneTransition.retry(
                                            _sceneDemoLoad,
                                          ),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: NeonTheme.cardAlt,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    NeonTheme.s16,
                                                  ),
                                            ),
                                            child: Center(
                                              child: Text(
                                                'Scene #$_sceneRevision',
                                                style: TextStyle(
                                                  color: NeonTheme.ink,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text('Phase: ${phase.name}'),
                                      const SizedBox(height: NeonTheme.s8),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        children: [
                                          for (final shape
                                              in SceneWipeShape.values)
                                            ChoiceChip(
                                              key: Key(
                                                'sceneWipeShape_${shape.name}',
                                              ),
                                              label: Text(shape.name),
                                              selected:
                                                  _sceneWipeShape == shape,
                                              onSelected: (_) => setState(
                                                () => _sceneWipeShape = shape,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        runSpacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'showcase_scene_btn_ok'.tr,
                                            onTap: () async {
                                              _sceneDemoForceFail = false;
                                              final result =
                                                  await _sceneTransition.run(
                                                    _sceneDemoLoad,
                                                  );
                                              if (!mounted) return;
                                              if (result is SdkSuccess<void>) {
                                                setState(
                                                  () => _sceneRevision++,
                                                );
                                              }
                                            },
                                          ),
                                          CommonButton(
                                            label: 'showcase_scene_btn_fail'.tr,
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () {
                                              _sceneDemoForceFail = true;
                                              _sceneTransition.run(
                                                _sceneDemoLoad,
                                              );
                                            },
                                          ),
                                          CommonButton(
                                            label: 'Cancel transition',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: _sceneTransition.cancel,
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'PlayerProgressionService (FEAT-43)',
                                child: Obx(() {
                                  final snap = _progression.snapshot.value;
                                  final progress = snap.isMaxLevel
                                      ? 1.0
                                      : snap.xpIntoLevel / snap.xpToNextLevel;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Level ${snap.level}'
                                        '${snap.isMaxLevel ? ' (MAX)' : ''}',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      LinearProgressIndicator(value: progress),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(
                                        snap.isMaxLevel
                                            ? 'Total XP: ${snap.totalXpEarned}'
                                            : 'XP: ${snap.xpIntoLevel}/${snap.xpToNextLevel}'
                                                  ' (total: ${snap.totalXpEarned})',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(
                                        'Unlock gems: ${_progressionWallet.balanceOf('gem')}',
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        runSpacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Grant 50 XP',
                                            onTap: () => _grantProgressionXp(
                                              context,
                                              50,
                                            ),
                                          ),
                                          CommonButton(
                                            label: 'Grant 300 XP (multi-level)',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _grantProgressionXp(
                                              context,
                                              300,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'InventoryService (FEAT-44)',
                                child: Obx(() {
                                  final snap = _inventory.snapshot.value;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Slots: ${snap.slots.length}/${snap.capacity}',
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      for (final slot in snap.slots)
                                        Text(
                                          '${slot.itemId} x${slot.quantity}'
                                          '${slot.equipped ? ' (equipped)' : ''}',
                                        ),
                                      if (snap.slots.isEmpty)
                                        Text('showcase_empty'.tr),
                                      const SizedBox(height: NeonTheme.s8),
                                      Text(_inventoryStatus),
                                      const SizedBox(height: NeonTheme.s16),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        runSpacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Grant potion x3',
                                            onTap: () =>
                                                _inventoryGrant('potion', 3),
                                          ),
                                          CommonButton(
                                            label: 'Consume potion x2',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () =>
                                                _inventoryConsume('potion', 2),
                                          ),
                                          CommonButton(
                                            label: 'Grant sword',
                                            onTap: () =>
                                                _inventoryGrant('sword', 1),
                                          ),
                                          CommonButton(
                                            label: 'Equip sword',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () {
                                              final swords = snap.slotsFor(
                                                'sword',
                                              );
                                              if (swords.isEmpty) return;
                                              final swordSlot = swords.first;
                                              _inventory.setEquipped(
                                                slotId: swordSlot.slotId,
                                                equipped: !swordSlot.equipped,
                                              );
                                            },
                                          ),
                                          // FEAT-96: preview a combined
                                          // currency+item plan, show it in a
                                          // confirm dialog, execute only on
                                          // confirm.
                                          CommonButton(
                                            label: 'Preview & claim reward',
                                            onTap: () =>
                                                _previewAndClaimReward(context),
                                          ),
                                        ],
                                      ),
                                      if (_rewardPlanStatus.isNotEmpty) ...[
                                        const SizedBox(height: NeonTheme.s8),
                                        Text(_rewardPlanStatus),
                                      ],
                                    ],
                                  );
                                }),
                              ),
                              _Demo(
                                label: 'InventoryGrid (FEAT-56)',
                                child: Obx(() {
                                  final snap = _inventory.snapshot.value;
                                  return SizedBox(
                                    height: 200,
                                    child: InventoryGrid(
                                      snapshot: snap,
                                      unlockedCapacity: 3,
                                      crossAxisCount: 4,
                                      selectedSlotId: _selectedInventorySlotId,
                                      onSlotTap: (slot) => setState(
                                        () => _selectedInventorySlotId =
                                            _selectedInventorySlotId ==
                                                slot.slotId
                                            ? null
                                            : slot.slotId,
                                      ),
                                      onReorder: (from, to) =>
                                          _inventory.moveSlot(
                                            fromSlotId: from,
                                            toSlotId: to,
                                          ),
                                      itemBuilder: (context, slot, isSelected) {
                                        final def =
                                            exampleInventoryCatalog[slot
                                                .itemId];
                                        final rarityColor = switch (def
                                            ?.rarity) {
                                          ItemRarity.rare => NeonTheme.cyan,
                                          ItemRarity.epic => NeonTheme.purple,
                                          ItemRarity.legendary =>
                                            NeonTheme.gold,
                                          _ => NeonTheme.inkSoft,
                                        };
                                        return DecoratedBox(
                                          key: ValueKey(
                                            'inv_grid_tile_${slot.slotId}',
                                          ),
                                          decoration: BoxDecoration(
                                            color: NeonTheme.card,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: isSelected
                                                  ? NeonTheme.gold
                                                  : rarityColor,
                                              width: isSelected ? 3 : 2,
                                            ),
                                          ),
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Text(
                                                slot.itemId,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: NeonTheme.ink,
                                                ),
                                              ),
                                              if (slot.quantity > 1)
                                                Positioned(
                                                  right: 2,
                                                  bottom: 2,
                                                  child: Text(
                                                    'x${slot.quantity}',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: NeonTheme.ink,
                                                    ),
                                                  ),
                                                ),
                                              if (slot.equipped)
                                                const Positioned(
                                                  left: 2,
                                                  top: 2,
                                                  child: Icon(
                                                    Icons.check_circle,
                                                    size: 12,
                                                    color: Colors.green,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                }),
                              ),
                              _Demo(
                                label:
                                    'OfflineOutboxService (FEAT-67 / Wave 21)',
                                child: Obx(() {
                                  final pending = _outbox.items
                                      .where((item) => !item.manualReview)
                                      .length;
                                  final manual = _outbox.manualReviewItems;
                                  final conflicts = <OutboxConflictSummary>[];
                                  final currentKeys = manual
                                      .map((item) => item.idempotencyKey)
                                      .toSet();
                                  _outboxConflictRefs.removeWhere(
                                    (key, _) => !currentKeys.contains(key),
                                  );
                                  _outboxConflictKeys
                                    ..clear()
                                    ..addEntries(
                                      _outboxConflictRefs.entries.map(
                                        (entry) =>
                                            MapEntry(entry.value, entry.key),
                                      ),
                                    );
                                  for (final item in manual) {
                                    final reference = _outboxConflictRefs
                                        .putIfAbsent(
                                          item.idempotencyKey,
                                          () =>
                                              'review-${++_outboxConflictRefCounter}',
                                        );
                                    _outboxConflictKeys[reference] =
                                        item.idempotencyKey;
                                    conflicts.add(
                                      OutboxConflictSummary(
                                        reference: reference,
                                        localLabel: 'Local change needs review',
                                        remoteLabel: 'Remote version differs',
                                      ),
                                    );
                                  }
                                  final status = _outboxBusy
                                      ? OutboxQueueStatus.draining
                                      : _connectivity.state ==
                                            ConnectivityState.offline
                                      ? OutboxQueueStatus.offline
                                      : OutboxQueueStatus.idle;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      OutboxQueueStatusCard(
                                        pendingCount: pending,
                                        manualReviewCount: manual.length,
                                        status: status,
                                        busy: _outboxBusy,
                                        onDrain: _drainOutbox,
                                      ),
                                      const SizedBox(height: NeonTheme.s8),
                                      OutboxConflictSummaryPanel(
                                        conflicts: conflicts,
                                        busy: _outboxBusy,
                                        onResolve: _resolveOutboxConflict,
                                      ),
                                      const SizedBox(height: NeonTheme.s16),
                                      Wrap(
                                        spacing: NeonTheme.s8,
                                        runSpacing: NeonTheme.s8,
                                        children: [
                                          CommonButton(
                                            label: 'Enqueue OK',
                                            onTap: () async {
                                              _outboxCounter++;
                                              final result = await _outbox
                                                  .enqueueDurably(
                                                    idempotencyKey:
                                                        'score_$_outboxCounter',
                                                    payload: {
                                                      'score':
                                                          _outboxCounter * 10,
                                                    },
                                                  );
                                              if (!context.mounted) return;
                                              if (result is SdkFailure<void>) {
                                                ToastBanner.show(
                                                  context,
                                                  message:
                                                      'Could not save outbox item',
                                                  color: NeonTheme.red,
                                                );
                                              }
                                            },
                                          ),
                                          CommonButton(
                                            label: 'Enqueue (conflict)',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () async {
                                              _outboxCounter++;
                                              final result = await _outbox
                                                  .enqueueDurably(
                                                    idempotencyKey:
                                                        'score_$_outboxCounter',
                                                    payload: {
                                                      'score':
                                                          _outboxCounter * 10,
                                                      'forceConflict': true,
                                                    },
                                                  );
                                              if (!context.mounted) return;
                                              if (result is SdkFailure<void>) {
                                                ToastBanner.show(
                                                  context,
                                                  message:
                                                      'Could not save outbox item',
                                                  color: NeonTheme.red,
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Adaptive HUD'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'AdaptiveGameHud (FEAT-52)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ClipRect(
                                      child: ColoredBox(
                                        color: NeonTheme.bgMid,
                                        child: SizedBox(
                                          height: 240,
                                          child: AdaptiveGameHud(
                                            debugShowBounds: _hudDebugBounds,
                                            compactBreakpointWidth: 500,
                                            slots: {
                                              HudSlot.topStart: const _HudChip(
                                                'HUD score: 900',
                                              ),
                                              HudSlot.topEnd: const _HudChip(
                                                'HUD pause',
                                              ),
                                              HudSlot.bottom: const _HudChip(
                                                'HUD lives 3 · coins 350',
                                              ),
                                              HudSlot.side: const _HudChip(
                                                'HUD boost',
                                              ),
                                            },
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: _hudDebugBounds
                                          ? 'showcase_hide_bounds'.tr
                                          : 'showcase_show_bounds'.tr,
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(
                                        () =>
                                            _hudDebugBounds = !_hudDebugBounds,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Level Select'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'LevelSelectGrid',
                                child: LevelSelectGrid(
                                  states: _levelStates,
                                  starsEarnedByLevel: _levelStars,
                                  onLevelTap: (level) => ToastBanner.show(
                                    context,
                                    message: 'Level $level tapped',
                                    color: NeonTheme.cyan,
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'LevelPathMap (FEAT-133)',
                                child: Column(
                                  children: [
                                    LevelPathMap(
                                      width: 280,
                                      rowHeight: 80,
                                      nodes: [
                                        LevelPathNode(
                                          level: 1,
                                          state: LevelState.completed,
                                          starsEarned: 3,
                                        ),
                                        LevelPathNode(
                                          level: 2,
                                          state: LevelState.completed,
                                          starsEarned: 2,
                                        ),
                                        LevelPathNode(
                                          level: 3,
                                          state: LevelState.completed,
                                          starsEarned: 1,
                                        ),
                                        LevelPathNode(
                                          level: 4,
                                          state: LevelState.unlocked,
                                          isCurrent: true,
                                        ),
                                        LevelPathNode(
                                          level: 5,
                                          state: LevelState.locked,
                                        ),
                                        LevelPathNode(
                                          level: 6,
                                          state: LevelState.locked,
                                        ),
                                      ],
                                      onLevelTap: (level) => setState(() {
                                        _lastSelectedPathLevel = level;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Path Level selected: $_lastSelectedPathLevel',
                                      key: const Key('levelPathMapStatus'),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(
                                title: 'Level nodes, inventory, diagnostics',
                              ),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'LevelNodeButton',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s8,
                                  children: const [
                                    LevelNodeButton(
                                      levelNumber: 1,
                                      state: LevelState.completed,
                                      starsEarned: 3,
                                    ),
                                    LevelNodeButton(
                                      levelNumber: 2,
                                      state: LevelState.unlocked,
                                      pulse: true,
                                    ),
                                    LevelNodeButton(
                                      levelNumber: 3,
                                      state: LevelState.locked,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'LevelPathMapTile',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s8,
                                  children: [
                                    LevelPathMapTile(
                                      node: LevelPathNode(
                                        level: 101,
                                        state: LevelState.completed,
                                        starsEarned: 2,
                                      ),
                                      onTap: () {},
                                    ),
                                    LevelPathMapTile(
                                      node: LevelPathNode(
                                        level: 102,
                                        state: LevelState.unlocked,
                                        isCurrent: true,
                                      ),
                                      onTap: () {},
                                    ),
                                    LevelPathMapTile(
                                      node: LevelPathNode(
                                        level: 103,
                                        state: LevelState.locked,
                                      ),
                                      onTap: () {},
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'WheelPointerClicker',
                                child: const Center(
                                  child: WheelPointerClicker(angle: 0.35),
                                ),
                              ),
                              _Demo(
                                label: 'AnimatedInventoryGrid',
                                child: AnimatedInventoryGrid(
                                  snapshot: const InventorySnapshot(
                                    slots: [
                                      InventorySlot(
                                        slotId: 1,
                                        itemId: 'potion',
                                        quantity: 2,
                                      ),
                                      InventorySlot(
                                        slotId: 2,
                                        itemId: 'shield',
                                        quantity: 1,
                                      ),
                                      InventorySlot(
                                        slotId: 3,
                                        itemId: 'key',
                                        quantity: 3,
                                      ),
                                    ],
                                    capacity: 6,
                                  ),
                                  itemBuilder: (context, slot, isSelected) =>
                                      Center(
                                        child: Text(
                                          '${slot.itemId} x${slot.quantity}',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: NeonTheme.ink,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                ),
                              ),
                              _Demo(
                                label: 'LiveFrameGraph (debug diagnostics)',
                                child: const LiveFrameGraph(capacity: 60),
                              ),
                              _Demo(
                                label: 'ConsentBanner',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CommonButton(
                                      key: const Key('consentBannerDemoButton'),
                                      label: 'Show consent banner',
                                      onTap: () => setState(
                                        () => _consentBannerDemoRuns++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    SizedBox(
                                      height: 140,
                                      child: _consentBannerDemoRuns == 0
                                          ? const Center(
                                              child: Text(
                                                'Tap the button to mount the banner.',
                                              ),
                                            )
                                          : ConsentBanner(
                                              key: ValueKey(
                                                'consentBannerDemo$_consentBannerDemoRuns',
                                              ),
                                              flowId:
                                                  'consent_banner_demo_$_consentBannerDemoRuns',
                                              child: const Center(
                                                child: Text('App content'),
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Radial Actions'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'RadialActionMenu (FEAT-118)',
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 220,
                                  child: RadialActionMenu(
                                    radius: 84,
                                    startAngleDegrees: 180,
                                    sweepAngleDegrees: 90,
                                    items: [
                                      RadialActionItem(
                                        label: 'Share',
                                        icon: Icons.share_rounded,
                                        onTap: () => setState(
                                          () => _lastRadialAction = 'Share',
                                        ),
                                      ),
                                      RadialActionItem(
                                        label: 'Rank',
                                        icon: Icons.emoji_events_rounded,
                                        onTap: () => setState(
                                          () => _lastRadialAction = 'Rank',
                                        ),
                                      ),
                                      RadialActionItem(
                                        label: 'Help',
                                        icon: Icons.help_outline_rounded,
                                        onTap: () => setState(
                                          () => _lastRadialAction = 'Help',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                'Last action: $_lastRadialAction',
                                key: const Key('radialActionStatus'),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Swipe Actions'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'SwipeableActionTile (FEAT-119)',
                                child: SwipeableActionTile(
                                  key: const Key('swipeActionDemo'),
                                  leadingActions: [
                                    SwipeableAction(
                                      label: 'Claim',
                                      icon: Icons.card_giftcard_rounded,
                                      color: NeonTheme.lime,
                                      onTap: () => setState(
                                        () => _lastSwipeAction = 'Claimed',
                                      ),
                                    ),
                                  ],
                                  trailingActions: [
                                    SwipeableAction(
                                      label: 'Delete',
                                      icon: Icons.delete_outline_rounded,
                                      color: NeonTheme.red,
                                      onTap: () => setState(
                                        () => _lastSwipeAction = 'Deleted',
                                      ),
                                    ),
                                  ],
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: ColoredBox(
                                      color: NeonTheme.cardAlt,
                                      child: const ListTile(
                                        leading: Icon(Icons.mail_outline),
                                        title: Text('Daily reward is ready'),
                                        subtitle: Text(
                                          'Swipe to reveal actions',
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'Swipe action: $_lastSwipeAction',
                                key: const Key('swipeActionStatus'),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Search & Filters'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                key: const Key('candySearchFilterDemo'),
                                label:
                                    'CandySearchBar & FilterChipRow (FEAT-116)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CandySearchBar(
                                      controller: _candySearchController,
                                      hintText: 'Search items',
                                      onChanged: (value) => setState(
                                        () => _debouncedSearch = value,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    FilterChipRow<String>(
                                      filters: const [
                                        CandyFilter(
                                          value: 'rare',
                                          label: 'Rare',
                                        ),
                                        CandyFilter(
                                          value: 'fire',
                                          label: 'Fire',
                                        ),
                                        CandyFilter(
                                          value: 'water',
                                          label: 'Water',
                                        ),
                                        CandyFilter(
                                          value: 'nature',
                                          label: 'Nature',
                                        ),
                                      ],
                                      selectedValues: _selectedFilters,
                                      onChanged: (values) => setState(
                                        () => _selectedFilters = values,
                                      ),
                                    ),
                                    Text(
                                      'Search: ${_debouncedSearch ?? '(waiting)'} · '
                                      'Filters: ${_selectedFilters.join(', ')}',
                                      key: const Key('candySearchStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Expandable Panel'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'ExpandablePanel (FEAT-114)',
                                child: Column(
                                  children: [
                                    ExpandablePanel(
                                      header: const Text(
                                        'How do I earn more coins?',
                                      ),
                                      content: const Text(
                                        'Win levels and collect daily rewards to fill your wallet.',
                                      ),
                                      isExpanded: _faqExpanded,
                                      semanticLabel: 'FAQ: earning coins',
                                      onExpansionChanged: (expanded) =>
                                          setState(
                                            () => _faqExpanded = expanded,
                                          ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    for (var i = 0; i < 2; i++)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: NeonTheme.s8,
                                        ),
                                        child: ExpandablePanel(
                                          header: Text('More details ${i + 1}'),
                                          content: Text(
                                            'Additional help topic ${i + 1}.',
                                          ),
                                          semanticLabel: 'Help topic ${i + 1}',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Staggered Grid'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'StaggeredAnimatedGrid (FEAT-115)',
                                child: SizedBox(
                                  height: 360,
                                  child: StaggeredAnimatedGrid(
                                    itemCount: 6,
                                    crossAxisCount: 3,
                                    spacing: NeonTheme.s8,
                                    itemBuilder: (context, index) => Material(
                                      color: NeonTheme.gold,
                                      borderRadius: BorderRadius.circular(16),
                                      child: InkWell(
                                        key: ValueKey(
                                          'staggeredGridTile_$index',
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () => setState(
                                          () => _staggeredGridTaps++,
                                        ),
                                        child: Center(
                                          child: Text(
                                            'Tile ${index + 1}',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: NeonTheme.ink,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'Tapped: $_staggeredGridTaps',
                                key: const Key('staggeredGridStatus'),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Candy Choices'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label:
                                    'CandyRadioGroup & CandyCheckboxTile (FEAT-113)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    CandyRadioGroup<String>(
                                      value: _candyRadioMode,
                                      options: const [
                                        CandyRadioOption(
                                          value: 'Classic',
                                          label: 'Classic mode',
                                          subtitle: 'Balanced game pace',
                                        ),
                                        CandyRadioOption(
                                          value: 'Relaxed',
                                          label: 'Relaxed mode',
                                          subtitle: 'No move timer',
                                        ),
                                        CandyRadioOption(
                                          value: 'Challenge',
                                          label: 'Challenge mode',
                                          subtitle: 'Extra objectives',
                                        ),
                                      ],
                                      onChanged: (value) => setState(
                                        () => _candyRadioMode = value,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CandyCheckboxTile(
                                      label: 'Enable extra hints',
                                      subtitle: 'Show helpful suggestions',
                                      value: _candyCheckboxEnabled,
                                      onChanged: (value) => setState(
                                        () => _candyCheckboxEnabled = value,
                                      ),
                                    ),
                                    Text(
                                      'Mode: $_candyRadioMode · Hints: ${_candyCheckboxEnabled ? 'on' : 'off'}',
                                      key: const Key('candyChoiceStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Scratch Card'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'ScratchCard (FEAT-112)',
                                child: Column(
                                  children: [
                                    SizedBox(
                                      height: 180,
                                      child: ScratchCard(
                                        prize: Center(
                                          child: Text(
                                            'PRIZE: +1000 coins',
                                            key: const Key('scratchPrize'),
                                            style: TextStyle(
                                              color: NeonTheme.gold,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 22,
                                            ),
                                          ),
                                        ),
                                        cover: const DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Color(0xFF888888),
                                                Color(0xFFE0E0E0),
                                                Color(0xFF999999),
                                              ],
                                            ),
                                          ),
                                          child: Center(
                                            child: Text('SCRATCH TO WIN'),
                                          ),
                                        ),
                                        onRevealed: () => setState(
                                          () => _scratchPrizeRevealed = true,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _scratchPrizeRevealed
                                          ? 'Prize revealed'
                                          : 'Scratch area to reveal prize',
                                      key: const Key('scratchCardStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Mystery Chest'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'MysteryChestOpening (FEAT-110)',
                                child: Column(
                                  children: [
                                    MysteryChestOpening(
                                      semanticLabel:
                                          'Open mystery reward chest',
                                      onRevealed: () => setState(
                                        () => _chestRewardRevealed = true,
                                      ),
                                      reward: Text(
                                        _chestRewardRevealed
                                            ? 'Reward revealed: +500 coins'
                                            : '',
                                        key: const Key('mysteryChestReward'),
                                        style: TextStyle(
                                          color: NeonTheme.gold,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Battle Pass'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'BattlePassRoad (FEAT-109)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Progress: $_battlePassProgress XP · '
                                      'VIP: ${_battlePassVipEnabled ? 'enabled' : 'locked'}',
                                      key: const Key('battlePassStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    SizedBox(
                                      height: 520,
                                      child: BattlePassRoad(
                                        milestones: _battlePassMilestones,
                                        progress: _battlePassProgress,
                                        vipEnabled: _battlePassVipEnabled,
                                        claimedFreeIds: _battlePassClaimedFree,
                                        claimedVipIds: _battlePassClaimedVip,
                                        onClaimMilestone:
                                            _claimBattlePassMilestone,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'battlePassEarnProgress',
                                          ),
                                          label: 'Earn 100 battle pass XP',
                                          onTap: () => setState(
                                            () => _battlePassProgress += 100,
                                          ),
                                        ),
                                        CommonButton(
                                          label: _battlePassVipEnabled
                                              ? 'Disable VIP'
                                              : 'Enable VIP',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(
                                            () => _battlePassVipEnabled =
                                                !_battlePassVipEnabled,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Piggy Bank'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'PiggyBankVault (FEAT-111)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Win bonus: +100 coins',
                                      textAlign: TextAlign.center,
                                    ),
                                    CommonButton(
                                      key: const Key('piggyBankAddWinCoins'),
                                      label: 'Add win coins',
                                      onTap: () => setState(() {
                                        _piggyBankAmount =
                                            (_piggyBankAmount + 100).clamp(
                                              0,
                                              1000,
                                            );
                                      }),
                                    ),
                                    PiggyBankVault(
                                      amount: _piggyBankAmount,
                                      capacity: 1000,
                                      isUnlocked: _piggyBankUnlocked,
                                      onBreak: _piggyBankAmount >= 1000
                                          ? () => setState(
                                              () => _piggyBankAmount = 0,
                                            )
                                          : null,
                                      onUnlock: () => setState(
                                        () => _piggyBankUnlocked = true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Reward Choice'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'RewardChoicePanel',
                                child: RewardChoicePanel(
                                  options: _rewardChoices,
                                  onConfirm: (ids) async {
                                    await Future<void>.delayed(
                                      const Duration(milliseconds: 500),
                                    );
                                    if (context.mounted) {
                                      ToastBanner.show(
                                        context,
                                        message: 'Granted: ${ids.join(', ')}',
                                        color: NeonTheme.cyan,
                                      );
                                    }
                                  },
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Shop'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'RibbonBadge',
                                child: Wrap(
                                  spacing: NeonTheme.s16,
                                  runSpacing: NeonTheme.s16,
                                  children: [
                                    RibbonBadge(
                                      text: 'SALE',
                                      child: SizedBox(
                                        width: 100,
                                        height: 80,
                                        child: PanelCard(
                                          alt: true,
                                          child: SizedBox.expand(),
                                        ),
                                      ),
                                    ),
                                    RibbonBadge(
                                      text: 'NEW',
                                      color: NeonTheme.lime,
                                      child: SizedBox(
                                        width: 100,
                                        height: 80,
                                        child: PanelCard(
                                          alt: true,
                                          child: SizedBox.expand(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'ShopItemCard (IDEA-47: PurchaseLedgerService)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Gems: ${_purchases.balanceOf(_gemsSku)}',
                                      style: TextStyle(
                                        color: NeonTheme.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s16,
                                      runSpacing: NeonTheme.s16,
                                      children: [
                                        ShopItemCard(
                                          icon: Icons.diamond_rounded,
                                          title: '100 Gems',
                                          priceLabel: r'$0.99',
                                          onBuy: () => _buyGems(100),
                                        ),
                                        ShopItemCard(
                                          icon: Icons.diamond_rounded,
                                          title: 'Mega Gem Pack',
                                          priceLabel: r'$4.99',
                                          ribbonText: 'BEST VALUE',
                                          ribbonColor: NeonTheme.gold,
                                          iconColor: NeonTheme.gold,
                                          onBuy: () => _buyGems(500),
                                        ),
                                        ShopItemCard(
                                          icon: Icons.block_rounded,
                                          title: 'Remove Ads',
                                          priceLabel:
                                              _purchases.owns(_removeAdsSku)
                                              ? 'Owned'
                                              : r'$2.99',
                                          ribbonText: 'NEW',
                                          ribbonColor: NeonTheme.lime,
                                          onBuy: _purchases.owns(_removeAdsSku)
                                              ? null
                                              : _buyRemoveAds,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'OfflineEarningsPopup (FEAT-140)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Offline coins collected: $_offlineCollectedCoins · Double seam calls: $_offlineDoubleRequests',
                                      key: const Key(
                                        'offlineEarningsShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key(
                                        'simulateOfflineReturnBtn',
                                      ),
                                      label: 'Simulate 4h offline return',
                                      onTap: () => OfflineEarningsPopup.show(
                                        context,
                                        coins: 1250,
                                        elapsed: const Duration(hours: 4),
                                        ratePerSecond: 0.087,
                                        onCollect: () => setState(
                                          () => _offlineCollectedCoins += 1250,
                                        ),
                                        onDoubleTap: () => setState(
                                          () => _offlineDoubleRequests++,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'PrestigeConfirmationCard (FEAT-141)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Prestige confirms: $_prestigeConfirms · Keep playing: $_prestigeCancels',
                                      key: const Key(
                                        'prestigeConfirmationShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('openPrestigeCardBtn'),
                                      label: 'Open prestige confirmation',
                                      onTap: () =>
                                          PrestigeConfirmationCard.show(
                                            context,
                                            currentLevel: 50,
                                            requiredPrestigeValue: 'Level 50',
                                            currentMultiplier: 1.0,
                                            nextMultiplier: 1.5,
                                            rewards: const [
                                              PrestigeReward(
                                                icon: Icons.bolt_rounded,
                                                label: 'Permanent Energy Boost',
                                                amount: '+25%',
                                              ),
                                              PrestigeReward(
                                                icon:
                                                    Icons.auto_awesome_rounded,
                                                label: 'Prestige Star',
                                                amount: 'x1',
                                              ),
                                            ],
                                            onConfirm: () => setState(
                                              () => _prestigeConfirms++,
                                            ),
                                            onCancel: () => setState(
                                              () => _prestigeCancels++,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StreakShieldCard (FEAT-144)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Streak: $_demoProtectedStreak days · Shields: $_demoShieldCount · Repairs: $_demoShieldRepairs',
                                      key: const Key(
                                        'streakShieldShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('openStreakShieldCardBtn'),
                                      label: 'Open streak shield modal',
                                      onTap: () => StreakShieldCard.show(
                                        context,
                                        streakDays: _demoProtectedStreak,
                                        shieldCount: _demoShieldCount,
                                        missedDateLabel: 'Yesterday',
                                        onUseShield: _useDemoStreakShield,
                                        onRepair: () => setState(
                                          () => _demoShieldRepairs++,
                                        ),
                                        onDismiss: () => setState(
                                          () => _demoShieldDismissals++,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'VipPerkProgressRow (FEAT-145)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    VipPerkProgressRow(
                                      key: const Key('vipPerkShowcaseRow'),
                                      currentTier: _demoVipTier,
                                      currentPoints: _demoVipPoints,
                                      nextTierPoints: _demoVipNextPoints,
                                      perks: [
                                        const VipPerk(
                                          icon: Icons.bolt_rounded,
                                          label: '+10% Coins',
                                        ),
                                        VipPerk(
                                          icon: Icons.favorite_rounded,
                                          label: '+1 Max Life',
                                          isUnlocked: _demoVipTier >= 2,
                                        ),
                                      ],
                                      onAction: () =>
                                          setState(() => _demoVipPerkTaps++),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'VIP $_demoVipTier · $_demoVipPoints pts · Perk taps: $_demoVipPerkTaps',
                                      key: const Key('vipPerkShowcaseStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('vipPerkAddPointsBtn'),
                                      label: 'Add 250 VIP points',
                                      onTap: _addDemoVipPoints,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'InboxMessageCard (FEAT-146)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InboxMessageCard(
                                      key: const Key('inboxShowcaseCard'),
                                      title: 'Weekly Boss Event Reward',
                                      body:
                                          'Great job defeating the event boss! Here are your community milestone rewards.',
                                      receivedLabel: '5 minutes ago',
                                      isRead: _demoInboxRead,
                                      isClaimed: _demoInboxClaimed,
                                      attachments: const [
                                        InboxAttachment(
                                          icon: Icons.diamond_rounded,
                                          label: 'Gems',
                                          amount: 100,
                                        ),
                                        InboxAttachment(
                                          icon: Icons.monetization_on_rounded,
                                          label: 'Coins',
                                          amount: 2500,
                                        ),
                                      ],
                                      expiresAt: _demoInboxExpiresAt,
                                      onOpen: () =>
                                          setState(() => _demoInboxRead = true),
                                      onClaim: () => setState(() {
                                        _demoInboxRead = true;
                                        _demoInboxClaimed = true;
                                        _demoInboxClaimTaps++;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Inbox read: $_demoInboxRead · collected: $_demoInboxClaimed · count: $_demoInboxClaimTaps',
                                      key: const Key('inboxShowcaseStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'RankPromotionDialog (FEAT-147)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Rank continues: $_demoRankPromotions · shares: $_demoRankShares',
                                      key: const Key(
                                        'rankPromotionShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('openRankPromotionBtn'),
                                      label: 'Open rank promotion',
                                      onTap: () => RankPromotionDialog.show(
                                        context,
                                        fromTier: LeaderboardTier.silver,
                                        toTier: LeaderboardTier.gold,
                                        rewards: [
                                          MilestoneReward(
                                            icon: Icons.diamond_rounded,
                                            label: 'Gems',
                                            amountLabel: 'x200',
                                          ),
                                          MilestoneReward(
                                            icon: Icons.shield_rounded,
                                            label: 'Freeze Shield',
                                            amountLabel: 'x2',
                                          ),
                                        ],
                                        onContinue: () => setState(
                                          () => _demoRankPromotions++,
                                        ),
                                        onShare: () =>
                                            setState(() => _demoRankShares++),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'DailyOfferStack (FEAT-148)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    DailyOfferStack(
                                      key: const Key('dailyOfferShowcaseStack'),
                                      offers: const [
                                        DailyOffer(
                                          id: 'daily_starter',
                                          title: 'Daily Starter Pack',
                                          priceLabel: r'$0.99',
                                          subtitle: 'Gems and bonus lives',
                                          badgeLabel: 'TODAY',
                                          icon: Icons.bolt_rounded,
                                        ),
                                        DailyOffer(
                                          id: 'daily_coin_bundle',
                                          title: 'Coin Bundle',
                                          priceLabel: r'$1.99',
                                          subtitle: 'Limited daily value',
                                          badgeLabel: 'BEST VALUE',
                                          icon: Icons.monetization_on_rounded,
                                        ),
                                        DailyOffer(
                                          id: 'daily_expired',
                                          title: 'Yesterday Offer',
                                          priceLabel: r'$0.49',
                                          isExpired: true,
                                          icon:
                                              Icons.hourglass_disabled_rounded,
                                        ),
                                      ],
                                      onOpen: (_) => setState(
                                        () => _demoOpenedOfferCount++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Offers opened: $_demoOpenedOfferCount',
                                      key: const Key(
                                        'dailyOfferShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'EventCalendarCard (FEAT-149)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    EventCalendarCard(
                                      key: const Key(
                                        'eventCalendarShowcaseCard',
                                      ),
                                      events: const [
                                        EventCalendarItem(
                                          id: 'weekly_boss',
                                          dayLabel: 'MON',
                                          title: 'Weekly Boss',
                                          timeLabel: '10:00–18:00',
                                          status: EventCalendarStatus.active,
                                          icon: Icons.bolt_rounded,
                                        ),
                                        EventCalendarItem(
                                          id: 'puzzle_tourney',
                                          dayLabel: 'WED',
                                          title: 'Puzzle Tournament',
                                          timeLabel: 'Starts 12:00',
                                          status: EventCalendarStatus.upcoming,
                                          icon: Icons.extension_rounded,
                                        ),
                                        EventCalendarItem(
                                          id: 'flashback',
                                          dayLabel: 'SUN',
                                          title: 'Flashback Challenge',
                                          timeLabel: 'Ended 20:00',
                                          status: EventCalendarStatus.ended,
                                          icon: Icons.history_rounded,
                                        ),
                                      ],
                                      onOpen: (_) => setState(
                                        () => _demoOpenedEventCount++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Events opened: $_demoOpenedEventCount',
                                      key: const Key(
                                        'eventCalendarShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'RewardTrackRoad (FEAT-150)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    RewardTrackRoad(
                                      key: const Key('rewardTrackShowcaseRoad'),
                                      tiers: [
                                        for (var tier = 1; tier <= 3; tier++)
                                          RewardTrackTier(
                                            id: 'showcase_tier_$tier',
                                            requiredXp: tier * 100,
                                            freeReward: MilestoneReward(
                                              icon:
                                                  Icons.monetization_on_rounded,
                                              label: 'Coins',
                                              amountLabel: 'x${tier * 100}',
                                            ),
                                            premiumReward: MilestoneReward(
                                              icon: Icons.diamond_rounded,
                                              label: 'Gems',
                                              amountLabel: 'x${tier * 10}',
                                            ),
                                          ),
                                      ],
                                      currentXp: _demoTrackXp,
                                      premiumEnabled: _demoPremiumTrack,
                                      claimedFreeIds: _demoClaimedTrackIds,
                                      claimedPremiumIds: _demoClaimedTrackIds,
                                      onClaim: (id, lane) => setState(() {
                                        _demoClaimedTrackIds.add(
                                          '$id:${lane.name}',
                                        );
                                        _demoTrackClaimCount++;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      runSpacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key('rewardTrackAddXpBtn'),
                                          label: 'Add 100 XP',
                                          onTap: () => setState(
                                            () => _demoTrackXp += 100,
                                          ),
                                        ),
                                        CommonButton(
                                          key: const Key(
                                            'rewardTrackPremiumBtn',
                                          ),
                                          label: _demoPremiumTrack
                                              ? 'Premium On'
                                              : 'Unlock Premium',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(
                                            () => _demoPremiumTrack =
                                                !_demoPremiumTrack,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Claims: $_demoTrackClaimCount',
                                      key: const Key(
                                        'rewardTrackShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'AchievementRoadmapCard (FEAT-158)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AchievementRoadmapCard(
                                      key: const Key(
                                        'achievementRoadmapShowcaseCard',
                                      ),
                                      items: [
                                        AchievementRoadmapItem(
                                          id: 'demo_collector',
                                          title: 'Collect 100 Items',
                                          description:
                                              'Find items in every region',
                                          progress: 62,
                                          target: 100,
                                          reward: MilestoneReward(
                                            icon: Icons.diamond_rounded,
                                            label: 'Gems',
                                            amountLabel: 'x50',
                                          ),
                                        ),
                                        AchievementRoadmapItem(
                                          id: 'demo_champion',
                                          title: 'Win 25 Matches',
                                          progress: 25,
                                          target: 25,
                                          reward: MilestoneReward(
                                            icon: Icons.emoji_events_rounded,
                                            label: 'Trophy',
                                          ),
                                        ),
                                      ],
                                      onClaim: (_) => setState(
                                        () => _demoAchievementClaimCount++,
                                      ),
                                      onOpen: (id) => setState(
                                        () => _demoLastOpenedAchievement = id,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Claims: $_demoAchievementClaimCount · Opened: $_demoLastOpenedAchievement',
                                      key: const Key(
                                        'achievementRoadmapShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CharacterCollectionGrid (FEAT-159)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CharacterCollectionGrid(
                                      key: const Key(
                                        'characterCollectionShowcaseGrid',
                                      ),
                                      characters: [
                                        CharacterCollectionItem(
                                          id: 'knight',
                                          name: 'Knight',
                                          rarity: ItemRarity.common,
                                          isOwned: true,
                                          isSelected:
                                              _demoSelectedCharacter ==
                                              'knight',
                                        ),
                                        CharacterCollectionItem(
                                          id: 'mage',
                                          name: 'Mage',
                                          rarity: ItemRarity.epic,
                                          isOwned: true,
                                          isSelected:
                                              _demoSelectedCharacter == 'mage',
                                        ),
                                        const CharacterCollectionItem(
                                          id: 'dragon',
                                          name: 'Dragon Lord',
                                          rarity: ItemRarity.legendary,
                                          isOwned: false,
                                        ),
                                      ],
                                      filter: _demoCharacterFilter,
                                      onFilterChanged: (filter) => setState(
                                        () => _demoCharacterFilter = filter,
                                      ),
                                      onCharacterTap: (_) =>
                                          setState(() => _demoCharacterTaps++),
                                      onSelect: (id) => setState(
                                        () => _demoSelectedCharacter = id,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Selected: $_demoSelectedCharacter · Taps: $_demoCharacterTaps',
                                      key: const Key(
                                        'characterCollectionShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'TeamRosterList (FEAT-160)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 300,
                                      child: TeamRosterList(
                                        key: const Key(
                                          'teamRosterShowcaseList',
                                        ),
                                        members: _demoTeamMembers,
                                        maxMembers: 50,
                                        expand: true,
                                        onMemberTap: (id) => setState(
                                          () => _demoTeamMemberTaps++,
                                        ),
                                        onPromote: (id) => setState(
                                          () => _demoLastPromotedMember = id,
                                        ),
                                        onKick: (id) => setState(
                                          () => _demoLastKickedMember = id,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Taps: $_demoTeamMemberTaps · Promoted: $_demoLastPromotedMember · Kicked: $_demoLastKickedMember',
                                      key: const Key(
                                        'teamRosterShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'GiftLivesRequestCard (FEAT-161)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GiftLivesRequestCard(
                                      key: const Key('giftLivesShowcaseCard'),
                                      request: GiftLivesRequest(
                                        requestId: 'showcase_req',
                                        senderName: 'Maya Rose',
                                        requestedAtText: '10m ago',
                                        state: _demoGiftLivesState,
                                      ),
                                      statusText: 'Expires in 2h',
                                      onSendLife: (id) => setState(() {
                                        _demoGiftLivesSentCount++;
                                        _demoGiftLivesState =
                                            GiftLivesRequestState.sent;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Lives Sent: $_demoGiftLivesSentCount · State: ${_demoGiftLivesState.name}',
                                      key: const Key('giftLivesShowcaseStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'SupportDiagnosticsCard (FEAT-175)',
                                child: SupportDiagnosticsCard(
                                  key: const Key('supportDiagnosticsShowcase'),
                                  summary: SupportDiagnosticsSummary(
                                    appVersion: kAppVersion,
                                    generatedAtText: 'Today, 10:30',
                                    sections: const [
                                      'health',
                                      'replay',
                                      'config',
                                    ],
                                    truncated: _demoDiagnosticsShares > 0,
                                    errors: _demoDiagnosticsShares > 1
                                        ? const {'logs': 'section omitted'}
                                        : const {},
                                  ),
                                  preview: const Text(
                                    'Redacted preview: health + replay + config',
                                  ),
                                  onShare: () async {
                                    await Future<void>.delayed(
                                      const Duration(milliseconds: 200),
                                    );
                                    if (!mounted) return;
                                    setState(() => _demoDiagnosticsShares++);
                                  },
                                ),
                              ),
                              _Demo(
                                label: 'ContrastPreviewCard (FEAT-173)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ContrastPreviewCard(
                                      key: const Key('contrastPreviewShowcase'),
                                      foreground: Colors.white,
                                      background: const Color(0xFF0072B2),
                                      sampleText: 'Readable sample text',
                                    ),
                                    const SizedBox(height: 8),
                                    ContrastPreviewCard(
                                      foreground: Colors.white,
                                      background: Colors.white,
                                      sampleText: 'Low contrast sample',
                                      largeText: true,
                                      onTap: () =>
                                          setState(() => _demoContrastEdits++),
                                    ),
                                    Text(
                                      'Contrast edits: $_demoContrastEdits',
                                      key: const Key('contrastPreviewStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'HapticPatternPicker (FEAT-174)',
                                child: HapticPatternPicker(
                                  key: const Key('hapticPatternPickerShowcase'),
                                  options: [
                                    HapticPatternOption(
                                      id: 'soft',
                                      label: 'Soft',
                                      pattern: HapticPattern([
                                        const HapticPulse(
                                          level: HapticLevel.light,
                                        ),
                                      ]),
                                    ),
                                    HapticPatternOption(
                                      id: 'reward',
                                      label: 'Reward',
                                      pattern: HapticPattern.reward,
                                    ),
                                    HapticPatternOption(
                                      id: 'error',
                                      label: 'Error',
                                      pattern: HapticPattern.error,
                                    ),
                                  ],
                                  selectedId: _demoHapticSelected,
                                  busy: _demoHapticBusy,
                                  hapticsEnabled:
                                      StorageService.maybe?.getBool(
                                        StorageKeys.hapticsEnabled,
                                        def: true,
                                      ) ??
                                      true,
                                  onSelect: (id) =>
                                      setState(() => _demoHapticSelected = id),
                                  onPreview: _previewHapticPattern,
                                ),
                              ),
                              _Demo(
                                label: 'AccessibilityPreviewPanel (FEAT-172)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AccessibilityPreviewPanel(
                                      key: const Key(
                                        'accessibilityPreviewShowcase',
                                      ),
                                      maxHeight: 480,
                                      onClose: () =>
                                          setState(() => _demoA11yCloseCount++),
                                      targets: const [],
                                      preview: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            const Text(
                                              'Player profile',
                                              style: TextStyle(fontSize: 20),
                                            ),
                                            const SizedBox(height: 12),
                                            ProfileStatsCard(
                                              name: 'Maya Rose',
                                              title: 'Explorer',
                                              avatar: const Icon(Icons.face),
                                              stats: const [],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'Preview closed: $_demoA11yCloseCount',
                                      key: const Key(
                                        'accessibilityPreviewStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'TitleChipPicker (FEAT-170)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TitleChipPicker(
                                      key: const Key('titleChipPickerShowcase'),
                                      selectedId: _demoTitleId,
                                      options: [
                                        TitleOption(
                                          id: 'explorer',
                                          label: 'Explorer',
                                        ),
                                        TitleOption(
                                          id: 'streak',
                                          label: 'Streak Master',
                                        ),
                                        TitleOption(
                                          id: 'legend',
                                          label: 'Legendary Champion',
                                          locked: true,
                                          unlockHint: 'Reach level 50',
                                        ),
                                      ],
                                      onSelect: (id) =>
                                          setState(() => _demoTitleId = id),
                                      onLockedTap: (id) => setState(
                                        () => _demoLockedTitleHint = id,
                                      ),
                                    ),
                                    Text(
                                      'Title: ${_demoTitleId ?? 'none'} · locked tap: $_demoLockedTitleHint',
                                      key: const Key('titleChipPickerStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'BadgeShowcaseStrip (FEAT-169)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BadgeShowcaseStrip(
                                      key: const Key('badgeStripShowcase'),
                                      slotCount: 5,
                                      badges: [
                                        BadgeShowcaseItem(
                                          id: 'first_win',
                                          label: 'First Win',
                                          icon: Icons.emoji_events_rounded,
                                        ),
                                        BadgeShowcaseItem(
                                          id: 'streak_7',
                                          label: '7-Day Streak',
                                          icon: Icons
                                              .local_fire_department_rounded,
                                        ),
                                      ],
                                      onSlotTap: (_) =>
                                          setState(() => _demoBadgeSlotTaps++),
                                    ),
                                    Text(
                                      'Badge slot taps: $_demoBadgeSlotTaps',
                                      key: const Key('badgeStripStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ProfileStatsCard (FEAT-171)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ProfileStatsCard(
                                      key: const Key('profileStatsShowcase'),
                                      name: 'Maya Rose',
                                      title: 'Explorer',
                                      avatar: const Icon(Icons.face),
                                      frameColor: NeonTheme.gold,
                                      level: ProfileLevel(
                                        level: 12,
                                        currentXp: 60,
                                        xpForNextLevel: 100,
                                        label: 'Adventurer',
                                      ),
                                      stats: [
                                        ProfileStat(
                                          label: 'Wins',
                                          valueText: '$_demoProfileWins',
                                          icon: Icons.emoji_events_rounded,
                                        ),
                                        ProfileStat(
                                          label: 'Best streak',
                                          valueText: '14 days',
                                          icon: Icons
                                              .local_fire_department_rounded,
                                        ),
                                      ],
                                      onTap: () => setState(
                                        () => _demoProfileOpen = true,
                                      ),
                                      onEditAvatar: () => setState(
                                        () => _demoProfileEditCount++,
                                      ),
                                    ),
                                    Text(
                                      'Avatar edits: $_demoProfileEditCount',
                                      key: const Key('profileStatsEditStatus'),
                                    ),
                                    CommonButton(
                                      key: const Key('profileStatsWin'),
                                      label: '+1 win',
                                      width: double.infinity,
                                      onTap: () =>
                                          setState(() => _demoProfileWins++),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'AvatarFrameSelector (FEAT-168)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AvatarFrameSelector(
                                      key: const Key('avatarFrameShowcase'),
                                      selectedId: _demoFrameId,
                                      previewChild: const Icon(
                                        Icons.person_rounded,
                                      ),
                                      options: const [
                                        AvatarFrameOption(
                                          id: 'classic',
                                          label: 'Classic Cyan',
                                          color: Colors.cyan,
                                        ),
                                        AvatarFrameOption(
                                          id: 'neon',
                                          label: 'Neon Purple',
                                          color: Colors.purple,
                                        ),
                                        AvatarFrameOption(
                                          id: 'gold',
                                          label: 'Golden Legend',
                                          color: Colors.amber,
                                          locked: true,
                                          lockHint: 'Reach level 50',
                                        ),
                                      ],
                                      onSelect: (id) =>
                                          setState(() => _demoFrameId = id),
                                      onLockedTap: (id) => setState(
                                        () => _demoFrameLockedHint = id,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Frame: $_demoFrameId · locked tap: $_demoFrameLockedHint',
                                      key: const Key('avatarFrameStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'NextRewardTeaserChip (FEAT-167)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    NextRewardTeaserChip(
                                      key: const Key('nextRewardChipShowcase'),
                                      rewardLabel: 'Star Chest',
                                      remainingText:
                                          '${5 - _demoChipWins} wins to go',
                                      progress: _demoChipWins / 5,
                                      ready: _demoChipWins >= 5,
                                      onTap: () =>
                                          setState(() => _demoChipOpen = true),
                                    ),
                                    CommonButton(
                                      key: const Key('nextRewardChipWin'),
                                      label: '+1 win',
                                      width: double.infinity,
                                      onTap: () => setState(
                                        () => _demoChipWins =
                                            (_demoChipWins + 1).clamp(0, 5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StreakMilestoneStrip (FEAT-166)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    StreakMilestoneStrip(
                                      key: const Key('streakStripShowcase'),
                                      milestones: const [
                                        StreakMilestone(
                                          days: 3,
                                          rewardLabel: '50 coins',
                                        ),
                                        StreakMilestone(
                                          days: 7,
                                          rewardLabel: 'Mystery chest',
                                        ),
                                        StreakMilestone(
                                          days: 14,
                                          rewardLabel: 'Rare skin',
                                        ),
                                        StreakMilestone(
                                          days: 30,
                                          rewardLabel: 'Legendary hero',
                                        ),
                                      ],
                                      currentStreak: _demoStreak,
                                      claimedDays: _demoStreakClaimed,
                                      onClaim: (days) => setState(
                                        () => _demoStreakClaimed.add(days),
                                      ),
                                    ),
                                    Text(
                                      'Streak $_demoStreak · claimed ${(_demoStreakClaimed.toList()..sort()).join(',')}',
                                      key: const Key('streakStripStatus'),
                                    ),
                                    CommonButton(
                                      key: const Key('streakStripAdvance'),
                                      label: '+6 days',
                                      width: double.infinity,
                                      onTap: () =>
                                          setState(() => _demoStreak += 6),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'XpLevelHeader (FEAT-165)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    XpLevelHeader(
                                      key: const Key('xpHeaderShowcase'),
                                      level: 7,
                                      currentXp: _demoXp,
                                      xpForNextLevel: 100,
                                      title: 'Explorer',
                                      onTap: () => setState(
                                        () => _demoLevelInfoOpen = true,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    CommonButton(
                                      key: const Key('xpHeaderGain'),
                                      label: '+20 XP',
                                      width: double.infinity,
                                      onTap: () => setState(
                                        () => _demoXp = (_demoXp + 20).clamp(
                                          0,
                                          100,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'QuestProgressPill (FEAT-164)',
                                child: QuestProgressPill(
                                  key: const Key('questPillShowcase'),
                                  completed: _demoQuestCompleted,
                                  total: 3,
                                  claimableCount: _demoQuestClaimable,
                                  onTap: () => setState(
                                    () => _demoQuestBoardOpen = true,
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'FriendRequestTile (FEAT-163)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    FriendRequestTile(
                                      key: const Key(
                                        'friendRequestShowcaseTile',
                                      ),
                                      request: FriendRequestItem(
                                        requestId: 'showcase_friend',
                                        name: 'Maya Rose',
                                        subtitle: 'Level 42',
                                        mutualFriendsCount: 3,
                                      ),
                                      busyAction: _demoFriendBusy,
                                      onAccept: (_) => _demoRespondToFriend(
                                        FriendRequestAction.accept,
                                      ),
                                      onDecline: (_) => _demoRespondToFriend(
                                        FriendRequestAction.decline,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Friend response: $_demoFriendResult',
                                      key: const Key(
                                        'friendRequestShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ClanChatPreviewBar (FEAT-162)',
                                child: ClanChatPreviewBar(
                                  key: const Key('clanChatShowcaseBar'),
                                  senderName: 'Maya Rose',
                                  message: 'Ready for the team event?',
                                  timestampText: '2m ago',
                                  unreadCount: _demoClanUnread,
                                  onTap: () => setState(() {
                                    _demoClanChatOpen = true;
                                    _demoClanUnread = 0;
                                  }),
                                ),
                              ),
                              _Demo(
                                label: 'UpgradePreviewPanel (FEAT-157)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    UpgradePreviewPanel(
                                      key: const Key(
                                        'upgradePreviewShowcasePanel',
                                      ),
                                      title: 'Dragon Sword',
                                      currentLevel: _demoUpgradeLevel,
                                      nextLevel: _demoUpgradeLevel + 1,
                                      subtitle: 'A sturdy weapon upgrade',
                                      statChanges: [
                                        UpgradeStatChange(
                                          label: 'Attack',
                                          currentValue:
                                              '${20 + _demoUpgradeLevel * 5}',
                                          nextValue:
                                              '${25 + _demoUpgradeLevel * 5}',
                                          icon: Icons.flash_on_rounded,
                                        ),
                                        UpgradeStatChange(
                                          label: 'Defense',
                                          currentValue:
                                              '${5 + _demoUpgradeLevel}',
                                          nextValue: '${7 + _demoUpgradeLevel}',
                                          icon: Icons.shield_rounded,
                                        ),
                                      ],
                                      costs: const [
                                        UpgradeCost(
                                          label: 'Coins',
                                          currentAmount: 5000,
                                          requiredAmount: 750,
                                        ),
                                        UpgradeCost(
                                          label: 'Gems',
                                          currentAmount: 30,
                                          requiredAmount: 10,
                                          icon: Icons.diamond_rounded,
                                        ),
                                      ],
                                      onUpgrade: () => setState(() {
                                        _demoUpgradeLevel++;
                                        _demoUpgradeCount++;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Level: $_demoUpgradeLevel · Upgrades: $_demoUpgradeCount',
                                      key: const Key(
                                        'upgradePreviewShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CraftingRecipeCard (FEAT-156)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CraftingRecipeCard(
                                      key: const Key(
                                        'craftingRecipeShowcaseCard',
                                      ),
                                      recipeId: 'demo_iron_shield',
                                      title: 'Iron Shield Recipe',
                                      subtitle: 'A sturdy defense item',
                                      output: MilestoneReward(
                                        icon: Icons.shield_rounded,
                                        label: 'Iron Shield',
                                        amountLabel: 'x1',
                                      ),
                                      ingredients: [
                                        CraftingIngredient(
                                          itemId: 'demo_iron',
                                          label: 'Iron',
                                          ownedQuantity: 5,
                                          requiredQuantity: 3,
                                          icon: Icons.hardware_rounded,
                                        ),
                                        CraftingIngredient(
                                          itemId: 'demo_wood',
                                          label: 'Wood',
                                          ownedQuantity: _demoCraftCount == 0
                                              ? 2
                                              : 1,
                                          requiredQuantity: 2,
                                          icon: Icons.park_rounded,
                                        ),
                                      ],
                                      onCraft: () => setState(() {
                                        _demoCraftCount++;
                                        _demoCraftedShields++;
                                      }),
                                      onIngredientTap: (_) {},
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Crafts: $_demoCraftCount · Shields: $_demoCraftedShields',
                                      key: const Key(
                                        'craftingRecipeShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'FriendInviteProgressCard (FEAT-155)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FriendInviteProgressCard(
                                      key: const Key(
                                        'friendInviteShowcaseCard',
                                      ),
                                      completedInvites: _demoFriendInvites,
                                      inviteGoal: 3,
                                      inviteCode: 'ROY2026',
                                      milestones: [
                                        FriendInviteMilestone(
                                          id: 'friend_1',
                                          requiredInvites: 1,
                                          reward: MilestoneReward(
                                            icon: Icons.diamond_rounded,
                                            label: 'Gems',
                                            amountLabel: 'x20',
                                          ),
                                        ),
                                        FriendInviteMilestone(
                                          id: 'friend_3',
                                          requiredInvites: 3,
                                          reward: MilestoneReward(
                                            icon: Icons.shield_rounded,
                                            label: 'Freeze Shield',
                                            amountLabel: 'x1',
                                          ),
                                        ),
                                      ],
                                      onInvite: () => setState(
                                        () => _demoFriendInvites =
                                            (_demoFriendInvites + 1).clamp(
                                              0,
                                              3,
                                            ),
                                      ),
                                      onCopyInvite: () => setState(
                                        () => _demoFriendInviteCopies++,
                                      ),
                                      onClaimReward: (_) => setState(
                                        () => _demoFriendInviteClaims++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Invites: $_demoFriendInvites · Claims: $_demoFriendInviteClaims · Copies: $_demoFriendInviteCopies',
                                      key: const Key(
                                        'friendInviteShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CommunityLeaderboardCard (FEAT-154)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CommunityLeaderboardCard(
                                      key: const Key(
                                        'communityLeaderboardShowcaseCard',
                                      ),
                                      title: 'Guild Contribution Rankings',
                                      entries: const [
                                        CommunityLeaderboardEntry(
                                          id: 'guild_alpha',
                                          rank: 1,
                                          playerName: 'Alpha Guild',
                                          score: '25,000 pts',
                                          zone: TierZone.promotion,
                                          tier: LeaderboardTier.diamond,
                                        ),
                                        CommunityLeaderboardEntry(
                                          id: 'guild_beta',
                                          rank: 2,
                                          playerName: 'Your Guild',
                                          score: '18,400 pts',
                                          zone: TierZone.safe,
                                          tier: LeaderboardTier.gold,
                                          isCurrentPlayer: true,
                                        ),
                                        CommunityLeaderboardEntry(
                                          id: 'guild_gamma',
                                          rank: 3,
                                          playerName: 'Gamma Guild',
                                          score: '15,200 pts',
                                          zone: TierZone.demotion,
                                          tier: LeaderboardTier.silver,
                                        ),
                                      ],
                                      onPlayerTap: (id) => setState(
                                        () => _demoLastLeaderboardPlayer = id,
                                      ),
                                      onRefresh: () => setState(
                                        () => _demoLeaderboardRefreshes++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Last player: $_demoLastLeaderboardPlayer · Refreshes: $_demoLeaderboardRefreshes',
                                      key: const Key(
                                        'communityLeaderboardShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'GuildContributionCard (FEAT-153)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GuildContributionCard(
                                      key: const Key(
                                        'guildContributionShowcaseCard',
                                      ),
                                      guildName: 'Star Seekers',
                                      goalTitle: 'Community Boss',
                                      totalContribution: _demoGuildTotal,
                                      goalContribution: 1000,
                                      memberContribution: _demoGuildPersonal,
                                      milestones: [
                                        GuildContributionMilestone(
                                          id: 'demo_m100',
                                          requiredContribution: 100,
                                          reward: MilestoneReward(
                                            icon: Icons.diamond_rounded,
                                            label: 'Gems',
                                            amountLabel: 'x50',
                                          ),
                                        ),
                                        GuildContributionMilestone(
                                          id: 'demo_m500',
                                          requiredContribution: 500,
                                          reward: MilestoneReward(
                                            icon: Icons.shield_rounded,
                                            label: 'Shield',
                                            amountLabel: 'x2',
                                          ),
                                        ),
                                      ],
                                      onContribute: () => setState(() {
                                        _demoGuildTotal += 50;
                                        _demoGuildPersonal += 50;
                                      }),
                                      onClaimMilestone: (_) =>
                                          setState(() => _demoGuildClaims++),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Guild claims: $_demoGuildClaims',
                                      key: const Key(
                                        'guildContributionShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CollectionAlbumPanel (FEAT-152)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CollectionAlbumPanel(
                                      key: const Key(
                                        'collectionAlbumShowcasePanel',
                                      ),
                                      title: 'Forest Collection',
                                      items: const [
                                        CollectionAlbumItem(
                                          id: 'forest_fox',
                                          name: 'Blue Fox',
                                          rarity: ItemRarity.rare,
                                          ownedCount: 1,
                                          requiredCount: 1,
                                          icon: Icons.pets_rounded,
                                        ),
                                        CollectionAlbumItem(
                                          id: 'moon_crown',
                                          name: 'Moon Crown',
                                          rarity: ItemRarity.legendary,
                                          ownedCount: 0,
                                          requiredCount: 1,
                                          icon: Icons.workspace_premium_rounded,
                                        ),
                                        CollectionAlbumItem(
                                          id: 'star_shard',
                                          name: 'Star Shard',
                                          rarity: ItemRarity.epic,
                                          ownedCount: 2,
                                          requiredCount: 5,
                                          icon: Icons.auto_awesome_rounded,
                                        ),
                                      ],
                                      completionRewardLabel: 'Golden Avatar',
                                      onItemTap: (_) => setState(
                                        () => _demoCollectionItemTaps++,
                                      ),
                                      onViewReward: () => setState(
                                        () => _demoCollectionItemTaps++,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Items tapped: $_demoCollectionItemTaps',
                                      key: const Key(
                                        'collectionAlbumShowcaseStatus',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ComebackBundleCard (FEAT-151)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ComebackBundleCard(
                                      key: const Key(
                                        'comebackBundleShowcaseCard',
                                      ),
                                      title: 'Welcome Back Bundle',
                                      body:
                                          'A special bundle to celebrate your return.',
                                      absenceLabel: '7 days away',
                                      rewards: [
                                        MilestoneReward(
                                          icon: Icons.diamond_rounded,
                                          label: 'Gems',
                                          amountLabel: 'x100',
                                        ),
                                        MilestoneReward(
                                          icon: Icons.favorite_rounded,
                                          label: 'Lives',
                                          amountLabel: 'x5',
                                        ),
                                      ],
                                      expiryLabel: 'Limited time offer',
                                      isExpired: _demoComebackExpired,
                                      badgeLabel: 'RETURN GIFT',
                                      onViewOffer: () =>
                                          setState(() => _demoComebackViews++),
                                      onClaim: () =>
                                          setState(() => _demoComebackClaims++),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Views: $_demoComebackViews · Claims: $_demoComebackClaims · Expired: $_demoComebackExpired',
                                      key: const Key(
                                        'comebackBundleShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key(
                                        'comebackBundleToggleExpiryBtn',
                                      ),
                                      label: _demoComebackExpired
                                          ? 'Reactivate demo offer'
                                          : 'Expire demo offer',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(
                                        () => _demoComebackExpired =
                                            !_demoComebackExpired,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'FlashSaleOfferCard (FEAT-127)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FlashSaleOfferCard(
                                      title: 'Starter Bundle',
                                      subtitle: '500 Gems + 5 Lives',
                                      priceLabel: r'$1.99',
                                      originalPriceLabel: r'$9.99',
                                      discountPercent: 80,
                                      expiresAt: _flashSaleEndsAt,
                                      onBuyTap: () =>
                                          setState(() => _flashSaleBuys++),
                                      onExpired: () => setState(
                                        () => _flashSaleExpired = true,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Flash sale buys: $_flashSaleBuys · Expired: $_flashSaleExpired',
                                      key: const Key('flashSaleShowcaseStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'TieredRewardChest (FEAT-124)',
                                child: Column(
                                  children: [
                                    TieredRewardChest(
                                      currentTier: _chestTier,
                                      isOpened: _chestOpened,
                                      onOpen: () =>
                                          setState(() => _chestOpened = true),
                                      tierRewards: {
                                        for (final t in ChestTier.values)
                                          t: Text(
                                            '${t.displayName} reward: ${(t.index + 1) * 100} gems',
                                            key: const Key('tieredChestReward'),
                                            style: TextStyle(
                                              color: NeonTheme.ink,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                      },
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Tier: ${_chestTier.displayName} · Opened: $_chestOpened',
                                      key: const Key('tieredChestStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'tieredChestUpgradeBtn',
                                          ),
                                          label: 'Upgrade tier',
                                          onTap:
                                              _chestOpened ||
                                                  _chestTier ==
                                                      ChestTier.diamond
                                              ? null
                                              : () => setState(
                                                  () => _chestTier =
                                                      ChestTier
                                                          .values[_chestTier
                                                              .index +
                                                          1],
                                                ),
                                        ),
                                        CommonButton(
                                          key: const Key('tieredChestResetBtn'),
                                          label: 'Reset chest',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _chestTier = ChestTier.wood;
                                            _chestOpened = false;
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ComboMeterBar (FEAT-128)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ComboMeterBar(
                                      multiplier: _comboMultiplier,
                                      progress: _comboProgress,
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Multiplier: x$_comboMultiplier · Progress: ${(_comboProgress * 100).round()}%',
                                      key: const Key('comboMeterStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key('comboMeterAddBtn'),
                                          label: 'Combo +',
                                          onTap: () => setState(() {
                                            if (_comboProgress < 0.8) {
                                              _comboProgress =
                                                  (_comboProgress + 0.34).clamp(
                                                    0.0,
                                                    1.0,
                                                  );
                                            } else {
                                              _comboMultiplier++;
                                              _comboProgress = 0.0;
                                            }
                                          }),
                                        ),
                                        CommonButton(
                                          key: const Key('comboMeterResetBtn'),
                                          label: 'Drop combo',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _comboMultiplier = 1;
                                            _comboProgress = 0.0;
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'TapHintPointer (FEAT-131)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 120,
                                      child: Stack(
                                        children: [
                                          Positioned(
                                            left: 24,
                                            top: 36,
                                            child: CommonButton(
                                              key: _hintTargetKey,
                                              label: 'Tap me',
                                              onTap: () => setState(
                                                () => _hintTargetTaps++,
                                              ),
                                            ),
                                          ),
                                          Positioned.fill(
                                            child: TapHintPointer(
                                              key: const Key('tapHintDemo'),
                                              targetKey: _hintTargetKey,
                                              gesture: TapHintGesture.tap,
                                              visible:
                                                  _hintVisible &&
                                                  _hintGesture ==
                                                      TapHintGesture.tap,
                                            ),
                                          ),
                                          Positioned.fill(
                                            child: TapHintPointer(
                                              key: const Key('swipeHintDemo'),
                                              position: const Offset(60, 90),
                                              gesture: TapHintGesture.swipe,
                                              swipeTo: const Offset(240, 90),
                                              visible:
                                                  _hintVisible &&
                                                  _hintGesture ==
                                                      TapHintGesture.swipe,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'Hint: ${_hintVisible ? _hintGesture.name : 'hidden'} · Target taps: $_hintTargetTaps',
                                      key: const Key('tapHintStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key('tapHintToggleBtn'),
                                          label: _hintVisible
                                              ? 'Hide hint'
                                              : 'Show hint',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(
                                            () => _hintVisible = !_hintVisible,
                                          ),
                                        ),
                                        CommonButton(
                                          key: const Key('tapHintGestureBtn'),
                                          label: 'Switch tap/swipe',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(
                                            () => _hintGesture =
                                                _hintGesture ==
                                                    TapHintGesture.tap
                                                ? TapHintGesture.swipe
                                                : TapHintGesture.tap,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'MoveHintPopup (FEAT-138)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hints: $_moveHintCount · Shown: $_moveHintShown · Refills: $_moveHintRefillCount · $_moveHintFeedback',
                                      key: const Key('moveHintShowcaseStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('openMoveHintBtn'),
                                      label: 'Open move hint',
                                      onTap: () => MoveHintPopup.show(
                                        context,
                                        type: MoveHintType.swap,
                                        title: 'Swap Tiles',
                                        message:
                                            'Swap these gems to complete a match.',
                                        remainingHints: _moveHintCount,
                                        onHintTap: () => setState(() {
                                          _moveHintCount--;
                                          _moveHintShown++;
                                          _moveHintFeedback = 'Hint shown';
                                        }),
                                        onEmptyHintTap: () => setState(() {
                                          _moveHintRefillCount++;
                                          _moveHintFeedback =
                                              'Refill requested';
                                        }),
                                        onDismiss: () => setState(() {
                                          _moveHintFeedback = 'Dismissed';
                                        }),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('moveHintForceEmptyBtn'),
                                      label: 'Set hints to 0',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => setState(() {
                                        _moveHintCount = 0;
                                        _moveHintFeedback = 'Out of hints';
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'SeasonEventBanner (FEAT-130)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SeasonEventBanner(
                                      title: 'Autumn Harvest',
                                      subtitle: 'Earn Golden Acorns',
                                      milestoneLabel: 'Tier 3/5',
                                      endsAt: _seasonEventEndsAt,
                                      progress: _seasonEventProgress,
                                      color: NeonTheme.orange,
                                      onTap: () =>
                                          setState(() => _seasonEventTaps++),
                                      onEnded: () => setState(
                                        () => _seasonEventEnded = true,
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Event taps: $_seasonEventTaps · Ended: $_seasonEventEnded · Progress: ${(_seasonEventProgress * 100).round()}%',
                                      key: const Key('seasonEventStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'seasonEventProgressBtn',
                                          ),
                                          label: 'Add progress (+25%)',
                                          onTap: () => setState(() {
                                            _seasonEventProgress =
                                                (_seasonEventProgress + 0.25)
                                                    .clamp(0.0, 1.0);
                                          }),
                                        ),
                                        CommonButton(
                                          key: const Key('seasonEventResetBtn'),
                                          label: 'Reset progress',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _seasonEventProgress = 0.0;
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'WeeklyChallengeCard (FEAT-136)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    WeeklyChallengeCard(
                                      title: 'Weekly Gem Race',
                                      subtitle: 'Earn 100 gems this week',
                                      expiresAt: _seasonEventEndsAt,
                                      currentProgress: _weeklyChallengeProgress,
                                      targetProgress: 100,
                                      milestones: [
                                        ChallengeMilestone(
                                          target: 25,
                                          label: '25 gems',
                                          isClaimed: _weeklyChallengeClaimed
                                              .contains(0),
                                        ),
                                        ChallengeMilestone(
                                          target: 75,
                                          label: '75 gems',
                                          isClaimed: _weeklyChallengeClaimed
                                              .contains(1),
                                        ),
                                        ChallengeMilestone(
                                          target: 100,
                                          label: 'Crown',
                                          isClaimed: _weeklyChallengeClaimed
                                              .contains(2),
                                        ),
                                      ],
                                      onClaimMilestone: (index) => setState(() {
                                        _weeklyChallengeClaimed.add(index);
                                        _weeklyChallengeClaims++;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Weekly progress: $_weeklyChallengeProgress · Claims: $_weeklyChallengeClaims',
                                      key: const Key(
                                        'weeklyChallengeShowcaseStatus',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'weeklyChallengeAddBtn',
                                          ),
                                          label: 'Add +30 progress',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _weeklyChallengeProgress =
                                                (_weeklyChallengeProgress + 30)
                                                    .clamp(0, 100);
                                          }),
                                        ),
                                        CommonButton(
                                          key: const Key(
                                            'weeklyChallengeResetBtn',
                                          ),
                                          label: 'Reset weekly',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _weeklyChallengeProgress = 20;
                                            _weeklyChallengeClaimed.clear();
                                            _weeklyChallengeClaims = 0;
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'BoosterSlotBar (FEAT-129)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BoosterSlotBar(
                                      slots: _showcaseBoosterSlots,
                                      onSlotTap: (id) => setState(() {
                                        if (id == 'hammer' &&
                                            _boosterHammerCount > 0) {
                                          _boosterHammerCount--;
                                        }
                                        _lastBoosterAction = 'Used $id';
                                      }),
                                      onEmptySlotTap: (id) => setState(() {
                                        if (id == 'bomb') {
                                          _boosterBombCount += 3;
                                        }
                                        _lastBoosterAction =
                                            'Refilled $id (+3)';
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Booster action: $_lastBoosterAction · Hammer: $_boosterHammerCount · Bomb: $_boosterBombCount',
                                      key: const Key('boosterSlotStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'boosterRefillHammerBtn',
                                          ),
                                          label: 'Add +1 Hammer',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(
                                            () => _boosterHammerCount++,
                                          ),
                                        ),
                                        CommonButton(
                                          key: const Key(
                                            'boosterResetCountsBtn',
                                          ),
                                          label: 'Reset boosters',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _boosterHammerCount = 2;
                                            _boosterBombCount = 0;
                                            _lastBoosterAction = 'none';
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'MilestoneCelebrationDialog (FEAT-135)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CommonButton(
                                      key: const Key('openMilestoneBtn'),
                                      label: 'Open milestone (Level 50)',
                                      onTap: () =>
                                          MilestoneCelebrationDialog.show(
                                            context,
                                            level: 50,
                                            subtitle:
                                                'You cleared 50 levels. Amazing!',
                                            rewards: [
                                              MilestoneReward(
                                                icon: Icons
                                                    .monetization_on_rounded,
                                                label: 'Coins',
                                                amountLabel: '+500',
                                              ),
                                              MilestoneReward(
                                                icon: Icons.flash_on_rounded,
                                                label: 'Hammer',
                                                amountLabel: 'x2',
                                              ),
                                            ],
                                            onClaim: () => setState(
                                              () => _milestoneClaims++,
                                            ),
                                          ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Milestone claimed: $_milestoneClaims',
                                      key: const Key('milestoneStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CoinMultiplierWheel (FEAT-132)',
                                child: Column(
                                  children: [
                                    CoinMultiplierWheel(
                                      backgroundColor: NeonTheme.card,
                                      controller: _multiplierWheelController,
                                      onStopped: (m) => setState(() {
                                        _multiplierWheelWon = m;
                                      }),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Won multiplier: ${_multiplierWheelWon != null ? 'x$_multiplierWheelWon' : 'spinning'} · Prize: ${_multiplierWheelWon != null ? '${100 * _multiplierWheelWon!} coins' : 'pending'}',
                                      key: const Key('multiplierWheelStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'multiplierWheelStopBtn',
                                          ),
                                          label: 'Stop needle',
                                          onTap: () =>
                                              _multiplierWheelController.stop(),
                                        ),
                                        CommonButton(
                                          key: const Key(
                                            'multiplierWheelResetBtn',
                                          ),
                                          label: 'Reset needle',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () => setState(() {
                                            _multiplierWheelWon = null;
                                            _multiplierWheelController.reset();
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              _Demo(
                                label: 'WinStreakFlameHud (FEAT-137)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    WinStreakFlameHud(
                                      streakCount: _winStreak,
                                      multiplierLabel: _winStreakMultiplier,
                                      onInfoTap: () =>
                                          setState(() => _winStreakInfoTaps++),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Win streak: $_winStreak · Info taps: $_winStreakInfoTaps',
                                      key: const Key('winStreakShowcaseStatus'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        CommonButton(
                                          key: const Key('winRoundBtn'),
                                          label: 'Win round (+1)',
                                          onTap: () =>
                                              setState(() => _winStreak++),
                                        ),
                                        CommonButton(
                                          key: const Key('loseRoundBtn'),
                                          label: 'Lose round (reset)',
                                          variant:
                                              CommonButtonVariant.secondary,
                                          onTap: () =>
                                              setState(() => _winStreak = 0),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: NeonTheme.s24),
                              const SectionHeader(title: 'Game Feel'),
                              const SizedBox(height: NeonTheme.s16),
                              _Demo(
                                label: 'SquashStretch (tap the card)',
                                child: SquashStretch(
                                  onTap: _bumpSquashTapCount,
                                  child: PanelCard(
                                    alt: true,
                                    child: SizedBox(
                                      width: 120,
                                      height: 60,
                                      child: Center(
                                        child: Text(
                                          'Taps: $_squashTapCount',
                                          style: TextStyle(
                                            color: NeonTheme.ink,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'ScreenShake',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ScreenShake(
                                      controller: _screenShakeController,
                                      child: PanelCard(
                                        alt: true,
                                        child: SizedBox(
                                          width: 120,
                                          height: 60,
                                          child: Center(
                                            child: Icon(
                                              Icons.warning_amber_rounded,
                                              color: NeonTheme.orange,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Shake!',
                                      onTap: () =>
                                          _screenShakeController.shake(),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ComboHeatBackground',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ComboHeatBackground(
                                      heat: _comboHeat,
                                      child: SizedBox(
                                        width: double.infinity,
                                        height: 60,
                                        child: Center(
                                          child: Text(
                                            'Heat: ${(_comboHeat * 100).round()}%',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s16),
                                    CommonButton(
                                      label: 'Bump heat',
                                      onTap: _cycleComboHeat,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'JuicyFeedback (FEAT-107)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Uses example-owned assets/audio/demo_sfx.mp3',
                                    ),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      runSpacing: NeonTheme.s8,
                                      children: [
                                        for (final preset in JuicyPreset.values)
                                          CommonButton(
                                            label: preset.name,
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => JuicyFeedback.trigger(
                                              preset,
                                              sfxAsset: 'audio/demo_sfx.mp3',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'HapticChoreographer (IDEA-41)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: CommonButton(
                                            label: 'Reward',
                                            onTap: () => _playHaptic(
                                              HapticPattern.reward,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: NeonTheme.s8),
                                        Expanded(
                                          child: CommonButton(
                                            label: 'Combo',
                                            variant:
                                                CommonButtonVariant.secondary,
                                            onTap: () => _playHaptic(
                                              HapticPattern.combo,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: NeonTheme.s8),
                                        Expanded(
                                          child: CommonButton(
                                            label: 'Error',
                                            variant: CommonButtonVariant.danger,
                                            onTap: () => _playHaptic(
                                              HapticPattern.error,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Pulses fired: ${_hapticLog?.isEmpty ?? true ? '(none yet)' : _hapticLog}',
                                      style: TextStyle(
                                        color: NeonTheme.inkSoft,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'AchievementUnlockListener (IDEA-43)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _achievements.isCompleted(
                                            'widget_kit_explorer',
                                          )
                                          ? 'widget_kit_explorer: unlocked!'
                                          : 'widget_kit_explorer: $_achievementTaps / 3',
                                      style: TextStyle(color: NeonTheme.ink),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'Tap to progress',
                                      onTap: _bumpAchievementProgress,
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'ReviewPromptTrigger (ENH-87)',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Win streak: $_reviewWinStreak | '
                                              'showcase_review_shown'
                                          .trParams({
                                            'count': '$_reviewPromptShown',
                                          }),
                                      style: TextStyle(color: NeonTheme.ink),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      label: 'showcase_simulate_win'.tr,
                                      onTap: _simulateLevelWin,
                                    ),
                                  ],
                                ),
                              ),

                              _Demo(
                                label: 'FloatingEmojiBurst (FEAT-121)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      height: 220,
                                      width: double.infinity,
                                      child: FloatingEmojiBurst(
                                        key: _emojiBurstKey,
                                        origin: const Offset(0.85, 0.9),
                                      ),
                                    ),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      children: [
                                        for (final emoji in ['❤️', '😂', '👏'])
                                          CommonButton(
                                            key: ValueKey('emojiButton_$emoji'),
                                            label: emoji,
                                            width: 72,
                                            onTap: () => setState(
                                              () => _emojiBurstKey.currentState
                                                  ?.burst(emoji),
                                            ),
                                          ),
                                      ],
                                    ),
                                    Text(
                                      'Active emoji: ${_emojiBurstKey.currentState?.activeCount ?? 0}',
                                      key: const Key('emojiBurstStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StreakRepairDialog (FEAT-123)',
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CommonButton(
                                      key: const Key(
                                        'openStreakRepairShowcase',
                                      ),
                                      label: 'Open streak repair (14 days)',
                                      color: NeonTheme.orange,
                                      onTap: () => StreakRepairDialog.show(
                                        context,
                                        streakDays: 14,
                                        costGems: 20,
                                        onRepair: () => setState(
                                          () => _streakRepairCount++,
                                        ),
                                        onSkip: () {},
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Streaks repaired: $_streakRepairCount',
                                      key: const Key('streakRepairStatus'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'StatBar (drop HP to see the lag strip)',
                                child: Column(
                                  children: [
                                    StatBar(
                                      key: const Key('showcaseStatBar'),
                                      value: _statHp,
                                      max: 100,
                                      label: 'HP',
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        TextButton(
                                          key: const Key('showcaseStatHurt'),
                                          onPressed: () => setState(
                                            () => _statHp = (_statHp - 25)
                                                .clamp(0, 100),
                                          ),
                                          child: const Text('Hurt'),
                                        ),
                                        TextButton(
                                          key: const Key('showcaseStatHeal'),
                                          onPressed: () => setState(
                                            () => _statHp = (_statHp + 25)
                                                .clamp(0, 100),
                                          ),
                                          child: const Text('Heal'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label:
                                    'CandyDropdown (search appears from 8 items)',
                                child: CandyDropdown<String>(
                                  key: const Key('showcaseDropdown'),
                                  label: 'Country',
                                  placeholder: 'Choose a country',
                                  value: _dropdownCountry,
                                  items: [
                                    for (final c in const [
                                      'Brazil',
                                      'Canada',
                                      'France',
                                      'Germany',
                                      'India',
                                      'Japan',
                                      'Mexico',
                                      'Vietnam',
                                    ])
                                      CandyDropdownItem(value: c, label: c),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _dropdownCountry = v),
                                ),
                              ),
                              _Demo(
                                label: 'CandyBottomNavBar',
                                child: CandyBottomNavBar(
                                  key: const Key('showcaseBottomNav'),
                                  currentIndex: _navIndex,
                                  onChanged: (i) =>
                                      setState(() => _navIndex = i),
                                  items: [
                                    CandyBottomNavItem(
                                      icon: Icons.home_outlined,
                                      selectedIcon: Icons.home,
                                      label: 'Lobby',
                                    ),
                                    CandyBottomNavItem(
                                      icon: Icons.storefront_outlined,
                                      selectedIcon: Icons.storefront,
                                      label: 'Store',
                                      badgeCount: 3,
                                    ),
                                    CandyBottomNavItem(
                                      icon: Icons.flag_outlined,
                                      selectedIcon: Icons.flag,
                                      label: 'Quests',
                                      badgeCount: 120,
                                    ),
                                    CandyBottomNavItem(
                                      icon: Icons.person_outline,
                                      selectedIcon: Icons.person,
                                      label: 'Profile',
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'OnboardingCarousel (parallax)',
                                child: SizedBox(
                                  height: 320,
                                  child: OnboardingCarousel(
                                    key: const Key('showcaseOnboarding'),
                                    onFinished: () {},
                                    skipLabel: 'Bypass',
                                    nextLabel: 'Forward',
                                    doneLabel: 'Finish',
                                    background: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            NeonTheme.cyan.withValues(
                                              alpha: 0.25,
                                            ),
                                            NeonTheme.purple.withValues(
                                              alpha: 0.25,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    pages: const [
                                      Text('Match tiles to score'),
                                      Text('Use boosters wisely'),
                                      Text('Come back daily for rewards'),
                                    ],
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'SwipeDirectionDetector (swipe the box)',
                                child: SwipeDirectionDetector(
                                  key: const Key('showcaseSwipe'),
                                  onSwipe: (d) =>
                                      setState(() => _lastSwipe = d.name),
                                  child: Container(
                                    height: 120,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: NeonTheme.cardAlt,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Text(
                                      'Last swipe: $_lastSwipe',
                                      key: const Key('showcaseSwipeResult'),
                                    ),
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'QuantityStepper (hold + / - to repeat)',
                                child: Center(
                                  child: QuantityStepper(
                                    key: const Key('showcaseQuantityStepper'),
                                    value: _quantity,
                                    min: 1,
                                    max: 99,
                                    semanticLabel: 'Quantity',
                                    onChanged: (v) =>
                                        setState(() => _quantity = v),
                                  ),
                                ),
                              ),
                              _Demo(
                                label:
                                    'SwipeCardStack (drag a gem card, or use the buttons)',
                                child: SizedBox(
                                  height: 380,
                                  child: Column(
                                    children: [
                                      Text(
                                        _gemResult,
                                        key: const Key('showcaseGemResult'),
                                        style: TextStyle(
                                          color: NeonTheme.inkSoft,
                                        ),
                                      ),
                                      Expanded(
                                        child: SwipeCardStack<String>(
                                          key: const Key(
                                            'showcaseSwipeCardStack',
                                          ),
                                          items: const [
                                            'Ruby',
                                            'Sapphire',
                                            'Emerald',
                                            'Topaz',
                                            'Amethyst',
                                          ],
                                          controller: _gemCards,
                                          allowUndoLast: true,
                                          pickLabel: 'Keep gem',
                                          skipLabel: 'Drop gem',
                                          undoLabel: 'Undo gem',
                                          emptyBuilder: (_) => const Center(
                                            child: Text('All gems decided'),
                                          ),
                                          onSwiped: (gem, d) => setState(
                                            () => _gemResult =
                                                '$gem: ${d == SwipeDecision.pick ? 'kept' : 'dropped'}',
                                          ),
                                          onUndone: (gem) => setState(
                                            () => _gemResult =
                                                '$gem: back on top',
                                          ),
                                          cardBuilder: (context, gem) =>
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: NeonTheme.card,
                                                  borderRadius:
                                                      BorderRadius.circular(24),
                                                  border: Border.all(
                                                    color: NeonTheme.purple,
                                                    width: 2,
                                                  ),
                                                ),
                                                child: Center(
                                                  child: Text(
                                                    gem,
                                                    style: TextStyle(
                                                      color: NeonTheme.ink,
                                                      fontSize: 28,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              _Demo(
                                label: 'StepProgressIndicator',
                                child: Column(
                                  children: [
                                    StepProgressIndicator(
                                      key: const Key('showcaseStepProgress'),
                                      steps: const [
                                        'Cart',
                                        'Shipping',
                                        'Payment',
                                        'Done',
                                      ],
                                      currentIndex: _checkoutStep,
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Wrap(
                                      spacing: NeonTheme.s8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        CommonButton(
                                          key: const Key(
                                            'showcasePreviousStep',
                                          ),
                                          label: 'Previous step',
                                          onTap: _checkoutStep == 0
                                              ? null
                                              : () => setState(
                                                  () => _checkoutStep--,
                                                ),
                                        ),
                                        CommonButton(
                                          key: const Key('showcaseNextStep'),
                                          label: 'Next step',
                                          onTap: _checkoutStep == 4
                                              ? null
                                              : () => setState(
                                                  () => _checkoutStep++,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'DialogueBox',
                                child: Column(
                                  children: [
                                    DialogueBox(
                                      key: ValueKey(
                                        'showcaseDialogue$_dialogueLine',
                                      ),
                                      speaker: 'Mia',
                                      text: _dialogueLine == 0
                                          ? 'The bridge is out, so we take the long way around.'
                                          : 'Which road do you want to take?',
                                      onNext: () =>
                                          setState(() => _dialogueLine = 1),
                                      choices: _dialogueLine == 0
                                          ? const []
                                          : const ['Forest road', 'River road'],
                                      onChoice: (i) => setState(
                                        () => _dialogueChoice = i == 0
                                            ? 'Forest road'
                                            : 'River road',
                                      ),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Chosen: $_dialogueChoice',
                                      key: const Key('showcaseDialogueChoice'),
                                    ),
                                    CommonButton(
                                      key: const Key('showcaseDialogueReset'),
                                      label: 'Restart dialogue',
                                      onTap: () => setState(() {
                                        _dialogueLine = 0;
                                        _dialogueChoice = 'none yet';
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'CoachMark (does not block taps)',
                                child: Column(
                                  children: [
                                    CommonButton(
                                      key: _coachTarget,
                                      label: 'Count a tap',
                                      onTap: () =>
                                          setState(() => _coachTargetTaps++),
                                    ),
                                    Text(
                                      'Counted: $_coachTargetTaps',
                                      key: const Key('showcaseCoachTaps'),
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    CommonButton(
                                      key: const Key('showcaseShowCoach'),
                                      label: 'Show hint',
                                      variant: CommonButtonVariant.secondary,
                                      onTap: () => CoachMark.show(
                                        context,
                                        target: _coachTarget,
                                        message: 'Tap this button to count',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'PodiumWidget',
                                child: PodiumWidget(
                                  key: const Key('showcasePodium'),
                                  entries: const [
                                    LeaderboardEntry(
                                      rank: 1,
                                      name: 'Mia',
                                      score: '9,200',
                                      avatar: Center(child: Text('M')),
                                    ),
                                    LeaderboardEntry(
                                      rank: 2,
                                      name: 'Noor',
                                      score: '8,150',
                                      avatar: Center(child: Text('N')),
                                    ),
                                    LeaderboardEntry(
                                      rank: 3,
                                      name: 'Omar',
                                      score: '7,400',
                                      avatar: Center(child: Text('O')),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'FeedbackSheet',
                                child: Column(
                                  children: [
                                    CommonButton(
                                      key: const Key('showcaseOpenFeedback'),
                                      label: 'Open feedback form',
                                      onTap: () {
                                        final navigator = Navigator.of(context);
                                        FeedbackSheet.show(
                                          context,
                                          FeedbackSheet(
                                            categories: const [
                                              CandyRadioOption(
                                                value: 'bug',
                                                label: 'Bug',
                                              ),
                                              CandyRadioOption(
                                                value: 'idea',
                                                label: 'Idea',
                                              ),
                                            ],
                                            diagnosticsBuilder: () async => {
                                              'appVersion': 'demo',
                                              'fps': 60,
                                            },
                                            diagnosticsSummary:
                                                'App version and frame rate only',
                                            onSubmit: (s) async {
                                              // Demo only: nothing leaves the
                                              // device. The first send fails to
                                              // show the retry path.
                                              if (_feedbackFailures > 0) {
                                                _feedbackFailures--;
                                                return const SdkFailure<void>(
                                                  kind: SdkErrorKind.network,
                                                  message:
                                                      'No connection (demo). Tap Send again.',
                                                  retryable: true,
                                                );
                                              }
                                              setState(
                                                () => _feedbackLast =
                                                    '${s.category}: ${s.text}'
                                                    '${s.diagnostics == null ? '' : ' (+diagnostics)'}',
                                              );
                                              return const SdkSuccess<void>(
                                                null,
                                              );
                                            },
                                            onSent: () {
                                              Future<void>.delayed(
                                                const Duration(
                                                  milliseconds: 900,
                                                ),
                                                navigator.pop,
                                              );
                                            },
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: NeonTheme.s8),
                                    Text(
                                      'Last: $_feedbackLast',
                                      key: const Key('showcaseFeedbackLast'),
                                    ),
                                  ],
                                ),
                              ),
                              _Demo(
                                label: 'SettingsSection',
                                child: SettingsSection(
                                  title: 'settings'.tr,
                                  children: [
                                    SettingsSwitchTile(
                                      title: 'sound'.tr,
                                      value: _settingsSound,
                                      onChanged: (v) =>
                                          setState(() => _settingsSound = v),
                                    ),
                                    SettingsSliderTile(
                                      title: 'bgm_volume'.tr,
                                      value: _settingsVolume,
                                      valueLabel:
                                          '${(_settingsVolume * 100).round()}%',
                                      onChanged: (v) =>
                                          setState(() => _settingsVolume = v),
                                    ),
                                    SettingsChoiceTile<String>(
                                      title: 'language'.tr,
                                      subtitle: _settingsLanguage.toUpperCase(),
                                      selected: _settingsLanguage,
                                      options: [
                                        SettingsChoiceOption(
                                          value: 'en',
                                          label: 'EN',
                                        ),
                                        SettingsChoiceOption(
                                          value: 'vi',
                                          label: 'VI',
                                        ),
                                      ],
                                      onSelected: (v) =>
                                          setState(() => _settingsLanguage = v),
                                    ),
                                    SettingsDangerTile(
                                      title:
                                          'settings_request_erasure_title'.tr,
                                      subtitle:
                                          'Demo resets: $_settingsResetCount',
                                      confirmTitle:
                                          'settings_erasure_dialog_title'.tr,
                                      confirmMessage:
                                          'settings_erasure_dialog_message'.tr,
                                      onConfirmed: () =>
                                          setState(() => _settingsResetCount++),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: NeonTheme.s24),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_demoProfileOpen)
                  Positioned.fill(
                    key: const Key('profileStatsOverlay'),
                    child: NeonDialog.overlay(
                      onBarrier: () => setState(() => _demoProfileOpen = false),
                      panel: NeonDialog.panel(
                        title: 'Maya Rose',
                        color: NeonTheme.purple,
                        message: 'Explorer · Level 12 · $_demoProfileWins wins',
                        actions: [
                          NeonDialogAction(
                            label: 'Close',
                            color: NeonTheme.purple,
                            onTap: () =>
                                setState(() => _demoProfileOpen = false),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_demoChipOpen)
                  Positioned.fill(
                    key: const Key('nextRewardChipOverlay'),
                    child: NeonDialog.overlay(
                      onBarrier: () => setState(() => _demoChipOpen = false),
                      panel: NeonDialog.panel(
                        title: 'Star Chest',
                        color: NeonTheme.purple,
                        message: '$_demoChipWins / 5 wins',
                        actions: [
                          NeonDialogAction(
                            label: 'Close',
                            color: NeonTheme.purple,
                            onTap: () => setState(() => _demoChipOpen = false),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_demoLevelInfoOpen)
                  Positioned.fill(
                    key: const Key('xpLevelInfoOverlay'),
                    child: NeonDialog.overlay(
                      onBarrier: () =>
                          setState(() => _demoLevelInfoOpen = false),
                      panel: NeonDialog.panel(
                        title: 'Level 7',
                        color: NeonTheme.purple,
                        message: '$_demoXp / 100 XP to level 8',
                        actions: [
                          NeonDialogAction(
                            label: 'Close',
                            color: NeonTheme.purple,
                            onTap: () =>
                                setState(() => _demoLevelInfoOpen = false),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_demoQuestBoardOpen)
                  Positioned.fill(
                    key: const Key('questBoardShowcaseOverlay'),
                    child: NeonDialog.overlay(
                      onBarrier: () =>
                          setState(() => _demoQuestBoardOpen = false),
                      panel: NeonDialog.panel(
                        title: 'Quests',
                        color: NeonTheme.purple,
                        message:
                            '$_demoQuestCompleted/3 complete, $_demoQuestClaimable ready',
                        actions: [
                          NeonDialogAction(
                            label: 'Claim all',
                            color: NeonTheme.lime,
                            onTap: () => setState(() {
                              _demoQuestClaimable = 0;
                              _demoQuestBoardOpen = false;
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_demoClanChatOpen)
                  Positioned.fill(
                    key: const Key('clanChatShowcaseOverlay'),
                    child: NeonDialog.overlay(
                      onBarrier: () =>
                          setState(() => _demoClanChatOpen = false),
                      panel: NeonDialog.panel(
                        title: 'Clan chat',
                        color: NeonTheme.purple,
                        message: 'Maya Rose: Ready for the team event?',
                        actions: [
                          NeonDialogAction(
                            label: 'Close chat',
                            color: NeonTheme.purple,
                            onTap: () =>
                                setState(() => _demoClanChatOpen = false),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_rewardPopupOpen)
                  Positioned.fill(
                    child: NeonDialog.overlay(
                      onBarrier: _closeRewardPopup,
                      panel: GestureDetector(
                        onTap: _closeRewardPopup,
                        child: RewardPopup(
                          title: 'Level Complete!',
                          message: '+50 coins earned',
                          icon: Icons.emoji_events_rounded,
                          color: NeonTheme.gold,
                          content: const StarRating(earned: 3, animate: true),
                        ),
                      ),
                    ),
                  ),
                if (_spotlightActive)
                  Positioned.fill(
                    child: SpotlightOverlay(
                      targetKey: _spotlightTargetKey,
                      title: 'Try this',
                      message:
                          'This is the Primary button — the main action '
                          'on any screen.',
                      color: NeonTheme.cyan,
                      onDismiss: _endTutorial,
                    ),
                  ),
                TutorialSequence(
                  controller: _tutorialSequenceController,
                  child: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// FEAT-61: fake "real" analytics provider for the ConsentStateService
/// demo — just counts events it actually received, so the demo can prove
/// ConsentGatedAnalyticsProvider really did (or didn't) forward the call.
class _DemoAnalyticsStorage extends StorageService {
  _DemoAnalyticsStorage() : super(null);

  bool failNextRemoval = false;

  @override
  Future<void> remove(String key) {
    if (key == 'widget_showcase_analytics_queue_demo' && failNextRemoval) {
      failNextRemoval = false;
      return Future.error(StateError('simulated queue removal failure'));
    }
    return super.remove(key);
  }
}

class _DemoAnalyticsProvider implements AnalyticsProvider {
  _DemoAnalyticsProvider(this.onEvent);

  final VoidCallback onEvent;

  @override
  void logEvent(String name, [Map<String, Object?>? params]) => onEvent();
}

/// One example: a small caption naming the widget under demo (so the source
/// of a given visual is unambiguous), then the live widget itself — laid out
/// in a [PanelCard], the kit's own generic container.
class _Demo extends StatelessWidget {
  const _Demo({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: NeonTheme.s16),
      child: PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: NeonTheme.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: NeonTheme.s8),
            child,
          ],
        ),
      ),
    );
  }
}

/// A small pill of HUD content for the AdaptiveGameHud demo (FEAT-52) —
/// stands in for whatever a real game would put in a slot (a score
/// counter, a pause button, ...).
class _HudChip extends StatelessWidget {
  const _HudChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: NeonTheme.card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NeonTheme.s16,
          vertical: NeonTheme.s8,
        ),
        child: Text(
          text,
          style: TextStyle(color: NeonTheme.ink, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
