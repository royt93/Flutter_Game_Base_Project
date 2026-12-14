import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

import '../game/merge_slide_engine.dart';

const _saveKey = 'merge_slide_save_v1';
const _winCoins = 25;

/// A second, deliberately small demo game (FEAT-218): slide and merge tiles on
/// a [Grid]. It wires the kit the same way Match-3 Lite does (session
/// controller, pause overlay, wallet, scoreboard, versioned save) but with a
/// different genre, a swipe input, and `UndoStack` for undo. All rules live in
/// [MergeSlideEngine]; this screen only draws and routes input.
class MergeSlideScreen extends StatefulWidget {
  const MergeSlideScreen({super.key, this.random, this.target = 2048});

  /// Test hook: a seeded generator makes the game repeatable.
  final math.Random? random;

  /// The tile that wins; a smaller one lets tests reach a win quickly.
  final int target;

  @override
  State<MergeSlideScreen> createState() => _MergeSlideScreenState();
}

class _MergeSlideScreenState extends State<MergeSlideScreen> {
  late MergeSlideEngine _game;
  late final math.Random _random = widget.random ?? math.Random();
  late final EconomyWallet _wallet;
  late final LocalScoreboardService _scoreboard;
  late final GameSessionController _session;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  Worker? _phaseWatch;
  int _best = 0;
  int _runId = 0;

  @override
  void initState() {
    super.initState();
    _wallet =
        EconomyWallet.maybe ??
        Get.put(EconomyWallet(storage: StorageService.to), permanent: true);
    _scoreboard =
        LocalScoreboardService.maybe ??
        Get.put(LocalScoreboardService(capacity: 20), permanent: true);
    // Put through Get so the controller registers its lifecycle hook
    // (background auto-pause); deleted again in dispose().
    _session = Get.put<GameSessionController>(
      GameSessionController.withHookName(
        lifecycle: RoyLifecycleCoordinator.maybe,
        hookName: 'merge-session',
      ),
    )..markReady();
    // Pause and resume can come from the pause menu or the system, so the
    // screen follows the session instead of assuming it caused the change.
    _phaseWatch = ever(_session.snapshot, (_) {
      if (mounted) setState(() {});
    });
    _save = VersionedJsonStore<Map<String, Object?>>(
      storage: StorageService.to,
      key: _saveKey,
      schemaVersion: 1,
      toJson: (m) => m,
      fromJson: (j) => j,
      migrate: (version, json) => json,
    );
    _game = _newGame();
    final saved = _save.load();
    final bestRaw = saved?['best'];
    if (bestRaw is int && bestRaw >= 0) _best = bestRaw;
    final runRaw = saved?['runId'];
    if (runRaw is int && runRaw >= 0) _runId = runRaw;
    final game = saved?['game'];
    if (game is Map) {
      // A save that does not fit (another size, a hand-edited tile) is
      // refused by restore() and the fresh game stays.
      _game.restore(Map<String, Object?>.from(game));
    }
    _syncSession();
  }

  MergeSlideEngine _newGame() =>
      MergeSlideEngine(random: _random, target: widget.target);

  @override
  void dispose() {
    _phaseWatch?.dispose();
    // Get.delete runs the controller's onClose(), which removes the hook.
    Get.delete<GameSessionController>();
    super.dispose();
  }

  bool get _paused => _session.snapshot.value.phase == GameSessionPhase.paused;

  /// Keeps the kit session in step with the game: `playing` from the first
  /// move on, `won` / `lost` once the board says so. A transition the state
  /// machine refuses is ignored by design.
  void _syncSession() {
    final phase = _session.snapshot.value.phase;
    if (_game.status != MergeStatus.playing) {
      if (!_session.snapshot.value.isTerminal) {
        // The machine only ends a session that is playing; a game that ends
        // on its first move (or is restored already over) starts it first.
        if (phase == GameSessionPhase.ready) _session.start();
        _game.status == MergeStatus.won ? _session.win() : _session.lose();
      }
      return;
    }
    if (phase == GameSessionPhase.ready && _game.moves > 0) _session.start();
  }

  Future<void> _persist() =>
      _save.save({'game': _game.toJson(), 'best': _best, 'runId': _runId});

  void _slide(SwipeDirection direction) {
    if (!_game.slide(direction)) return;
    if (_game.score > _best) _best = _game.score;
    setState(_syncSession);
    unawaited(_persist());
    if (_game.status != MergeStatus.playing) unawaited(_finish());
  }

  // Called once for each move that ends the game. If that move is undone and
  // the game ends again, the score is listed again, but the coins are not paid
  // twice: the wallet remembers the transaction id of this run.
  Future<void> _finish() async {
    _scoreboard.submitScore('Player', _game.score);
    if (_game.status == MergeStatus.won) {
      await _wallet.earn(
        currency: 'coins',
        amount: _winCoins,
        transactionId: 'merge_win_$_runId',
      );
    }
    if (mounted) setState(() {});
    unawaited(_persist());
  }

  void _undo() {
    if (!_game.undo()) return;
    setState(_syncSessionAfterUndo);
    unawaited(_persist());
  }

  void _syncSessionAfterUndo() {
    if (_session.snapshot.value.isTerminal &&
        _game.status == MergeStatus.playing) {
      _session.restart();
      _session.markReady();
      if (_game.moves > 0) _session.start();
    }
  }

  void _newGameNow() {
    setState(() {
      _runId++;
      _game = _newGame();
      _session.restart();
      _session.markReady();
    });
    unawaited(_persist());
  }

  void _pause() {
    _session.pause(GamePauseReason.user);
  }

  Color _tileColor(int value) {
    if (value == 0) return NeonTheme.cardAlt;
    const palette = <Color>[
      Color(0xFFFFD166),
      Color(0xFFFFB347),
      Color(0xFFFF8C5A),
      Color(0xFFFF6B6B),
      Color(0xFFE56BB0),
      Color(0xFFB36BE5),
      Color(0xFF7B6BE5),
      Color(0xFF4FA3E5),
      Color(0xFF3BC4B0),
      Color(0xFF4FD07A),
      Color(0xFF9BD94F),
    ];
    final step = (math.log(value) / math.ln2).round() - 1;
    return palette[step.clamp(0, palette.length - 1)];
  }

  Widget _tile(int x, int y) {
    final v = _game.tileAt(x, y);
    return AnimatedContainer(
      duration: NeonTheme.motionDuration(context, NeonTheme.motionFast),
      decoration: BoxDecoration(
        color: _tileColor(v),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: v == 0
          ? null
          : FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  '$v',
                  style: TextStyle(
                    color: v <= 4 ? const Color(0xFF3D2C00) : Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _board(double side) => Semantics(
    label: 'merge_board_summary'.trParams({'tile': '${_game.maxTile}'}),
    child: SwipeDirectionDetector(
      key: const Key('mergeBoard'),
      onSwipe: _slide,
      child: SizedBox.square(
        dimension: side,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: NeonTheme.card,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (var y = 0; y < _game.size; y++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var x = 0; x < _game.size; x++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: _tile(x, y),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _chip(String text) => PanelCard(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(
      text,
      style: TextStyle(color: NeonTheme.ink, fontWeight: FontWeight.w800),
    ),
  );

  Widget _arrow(String key, IconData icon, String label, SwipeDirection d) =>
      CommonButton(
        key: Key(key),
        icon: icon,
        variant: CommonButtonVariant.icon,
        semanticLabel: label.tr,
        onTap: _paused ? null : () => _slide(d),
      );

  Widget _result() {
    if (_game.status == MergeStatus.playing) return const SizedBox.shrink();
    final won = _game.status == MergeStatus.won;
    return Semantics(
      liveRegion: true,
      child: Text(
        won
            ? 'merge_won'.trParams({'tile': '${_game.target}'})
            : 'merge_lost'.tr,
        key: const Key('mergeResult'),
        style: TextStyle(
          color: NeonTheme.ink,
          fontSize: 20,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        NeonBg(
          child: SafeArea(
            child: Column(
              children: [
                NeonAppBar(title: 'merge_title'.tr, onBack: Get.back),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final side = math.max(
                        120.0,
                        math.min(c.maxWidth - 24, c.maxHeight * 0.6),
                      );
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: Column(
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _chip(
                                      'match3_score'.trParams({
                                        'score': '${_game.score}',
                                      }),
                                    ),
                                    _chip(
                                      'match3_moves'.trParams({
                                        'moves': '${_game.moves}',
                                      }),
                                    ),
                                    _chip(
                                      'match3_best'.trParams({
                                        'score': '$_best',
                                      }),
                                    ),
                                    _chip(
                                      'match3_coins'.trParams({
                                        'coins':
                                            '${_wallet.balanceOf('coins')}',
                                      }),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _board(side),
                                const SizedBox(height: 12),
                                _result(),
                                const SizedBox(height: 8),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _arrow(
                                      'mergeLeft',
                                      Icons.arrow_back_rounded,
                                      'merge_move_left',
                                      SwipeDirection.left,
                                    ),
                                    _arrow(
                                      'mergeUp',
                                      Icons.arrow_upward_rounded,
                                      'merge_move_up',
                                      SwipeDirection.up,
                                    ),
                                    _arrow(
                                      'mergeDown',
                                      Icons.arrow_downward_rounded,
                                      'merge_move_down',
                                      SwipeDirection.down,
                                    ),
                                    _arrow(
                                      'mergeRight',
                                      Icons.arrow_forward_rounded,
                                      'merge_move_right',
                                      SwipeDirection.right,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    CommonButton(
                                      key: const Key('mergeUndo'),
                                      label: 'merge_undo'.tr,
                                      variant: CommonButtonVariant.secondary,
                                      onTap: _game.canUndo && !_paused
                                          ? _undo
                                          : null,
                                    ),
                                    CommonButton(
                                      key: const Key('mergeNewGame'),
                                      label: 'merge_new_game'.tr,
                                      onTap: _paused ? null : _newGameNow,
                                    ),
                                    CommonButton(
                                      key: const Key('mergePause'),
                                      label: 'match3_pause'.tr,
                                      variant: CommonButtonVariant.secondary,
                                      onTap: _pause,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        PauseOverlay(
          session: _session,
          showForSystemPause: true,
          onRestart: _newGameNow,
          onQuit: Get.back,
        ),
      ],
    ),
  );
}
