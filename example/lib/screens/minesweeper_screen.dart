import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'minesweeper_save_v1';

class MinesweeperScreen extends StatefulWidget {
  const MinesweeperScreen({super.key, this.seed});

  final int? seed;

  @override
  State<MinesweeperScreen> createState() => _MinesweeperScreenState();
}

class _MinesweeperScreenState extends State<MinesweeperScreen> {
  late MinesweeperEngine _game;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  bool _flagMode = false;

  MinesweeperEngine _create(int seed) =>
      (MinesweeperEngine.create(width: 9, height: 9, mines: 10, seed: seed)
              as SdkSuccess<MinesweeperEngine>)
          .value;

  int _seed() => widget.seed ?? Random().nextInt(0x7fffffff);

  @override
  void initState() {
    super.initState();
    _save = VersionedJsonStore<Map<String, Object?>>(
      storage: StorageService.to,
      key: _saveKey,
      schemaVersion: 1,
      toJson: (json) => json,
      fromJson: (json) => json,
      migrate: (_, json) => json,
    );
    _game = _create(_seed());
    final saved = _save.load();
    final seed = saved?['seed'];
    if (saved != null && seed is int) {
      final candidate = _create(seed);
      if (candidate.restore(saved).isSuccess) _game = candidate;
    }
  }

  // A failed write only loses the resume point, so it is not worth crashing for.
  void _persist() =>
      unawaited(_save.save(_game.toJson()).catchError((Object _) {}));

  void _play(GridPoint point) {
    if (_game.status != MinesweeperStatus.playing) return;
    var changed = false;
    setState(() {
      if (_flagMode) {
        changed = _game.toggleFlag(point).value ?? false;
      } else if (_game.view(point) == MineCellView.revealed) {
        changed = _game.chord(point).value?.isNotEmpty ?? false;
      } else {
        changed = _game.reveal(point).value?.isNotEmpty ?? false;
      }
    });
    if (changed) _persist();
  }

  void _restart() {
    setState(() {
      _game = _create(_seed());
      _flagMode = false;
    });
    _persist();
  }

  Widget _cell(int x, int y, double size) {
    final point = GridPoint(x, y);
    final view = _game.view(point);
    final number = _game.numberAt(point);
    final (label, symbol) = switch (view) {
      MineCellView.hidden => ('mine_hidden'.tr, ''),
      MineCellView.flagged => ('mine_flagged'.tr, '⚑'),
      MineCellView.mine => ('mine_mine'.tr, '✱'),
      MineCellView.exploded => ('mine_exploded'.tr, '✱'),
      MineCellView.wrongFlag => ('mine_wrong_flag'.tr, '×'),
      MineCellView.revealed => (
        number == 0 ? 'mine_empty'.tr : '$number',
        number == 0 ? '' : '$number',
      ),
    };
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': label,
      }),
      button: true,
      enabled: _game.status == MinesweeperStatus.playing,
      onTap: _game.status == MinesweeperStatus.playing
          ? () => _play(point)
          : null,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            color: view == MineCellView.exploded
                ? NeonTheme.orange
                : view == MineCellView.revealed
                ? NeonTheme.card
                : NeonTheme.cardAlt,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              key: Key('mineCell${y * 9 + x}'),
              borderRadius: BorderRadius.circular(6),
              onTap: _game.status == MinesweeperStatus.playing
                  ? () => _play(point)
                  : null,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    symbol,
                    style: TextStyle(
                      fontSize: size * 0.46,
                      fontWeight: FontWeight.bold,
                      color: NeonTheme.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _minCell = 24.0;
  static const _maxCell = 48.0;

  Widget _result() {
    final status = _game.status;
    // Both messages are always laid out, only one shown, so the board never
    // jumps however long either wraps (a placeholder of one line is not enough).
    Widget message(String text, bool shown) => Visibility(
      visible: shown,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: Semantics(
        liveRegion: shown,
        child: Text(
          text,
          key: shown ? const Key('mineResult') : null,
          textAlign: TextAlign.center,
          style: TextStyle(color: NeonTheme.ink, fontSize: 24),
        ),
      ),
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        message('mine_won'.tr, status == MinesweeperStatus.won),
        message('mine_lost'.tr, status == MinesweeperStatus.lost),
      ],
    );
  }

  Widget _panel() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('mine_help'.tr, style: TextStyle(color: NeonTheme.ink)),
      const SizedBox(height: 12),
      Text(
        'mine_remaining'.trParams({'count': '${_game.minesRemaining}'}),
        key: const Key('mineRemaining'),
        style: TextStyle(color: NeonTheme.ink),
      ),
      _result(),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: [
          Semantics(
            toggled: _flagMode,
            child: CommonButton(
              key: const Key('mineFlagMode'),
              label: (_flagMode ? 'mine_mode_flag' : 'mine_mode_open').tr,
              color: _flagMode ? NeonTheme.orange : NeonTheme.cyan,
              onTap: () => setState(() => _flagMode = !_flagMode),
            ),
          ),
          CommonButton(
            key: const Key('mineRestart'),
            label: 'merge_new_game'.tr,
            color: NeonTheme.teal,
            onTap: _restart,
          ),
        ],
      ),
    ],
  );

  Widget _board(double size) => Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      key: const Key('mineBoard'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var y = 0; y < 9; y++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (var x = 0; x < 9; x++) _cell(x, y, size)],
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: NeonBg(
      child: SafeArea(
        child: Column(
          children: [
            NeonAppBar(title: 'mine_title'.tr, onBack: Get.back),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  const pad = 16.0;
                  // Landscape and wide windows put the board beside the
                  // controls and size it by height; portrait stacks them and
                  // sizes by width. Cells never leave 24..48 logical pixels,
                  // and the page scrolls if even 24 does not fit.
                  // Side by side only when the minimum board and a readable
                  // control column both fit; otherwise stack them.
                  final wide =
                      box.maxWidth > box.maxHeight * 1.2 &&
                      box.maxWidth >= 9 * _minCell + 3 * pad + 160;
                  if (wide) {
                    final size = min(
                      (box.maxHeight - 2 * pad) / 9,
                      (box.maxWidth - 3 * pad) * 0.55 / 9,
                    ).clamp(_minCell, _maxCell).floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _panel()),
                          const SizedBox(width: pad),
                          _board(size),
                        ],
                      ),
                    );
                  }
                  final size = ((box.maxWidth - 2 * pad) / 9)
                      .clamp(_minCell, _maxCell)
                      .floorToDouble();
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(pad),
                    child: Column(
                      children: [
                        _panel(),
                        const SizedBox(height: pad),
                        // Below 9 * 24 + 2 * pad (a split-screen or floating
                        // window) the board scrolls sideways: a cell never
                        // gets smaller than 24, which is already hard to tap.
                        Center(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: _board(size),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
