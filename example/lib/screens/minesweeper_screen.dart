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

  void _persist() => unawaited(_save.save(_game.toJson()));

  void _play(GridPoint point) {
    if (_game.status != MinesweeperStatus.playing) return;
    setState(() {
      if (_flagMode) {
        _game.toggleFlag(point);
      } else if (_game.view(point) == MineCellView.revealed) {
        _game.chord(point);
      } else {
        _game.reveal(point);
      }
    });
    _persist();
  }

  void _restart() {
    setState(() {
      _game = _create(_seed());
      _flagMode = false;
    });
    _persist();
  }

  Widget _cell(int x, int y) {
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
        dimension: 48,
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
                      fontSize: 22,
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

  @override
  Widget build(BuildContext context) => Scaffold(
    body: NeonBg(
      child: SafeArea(
        child: Column(
          children: [
            NeonAppBar(title: 'mine_title'.tr, onBack: Get.back),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'mine_help'.tr,
                      style: TextStyle(color: NeonTheme.ink),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'mine_remaining'.trParams({
                        'count': '${_game.minesRemaining}',
                      }),
                      key: const Key('mineRemaining'),
                      style: TextStyle(color: NeonTheme.ink),
                    ),
                    if (_game.status != MinesweeperStatus.playing)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _game.status == MinesweeperStatus.won
                              ? 'mine_won'.tr
                              : 'mine_lost'.tr,
                          key: const Key('mineResult'),
                          style: TextStyle(color: NeonTheme.ink, fontSize: 24),
                        ),
                      ),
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
                            label:
                                (_flagMode
                                        ? 'mine_mode_flag'
                                        : 'mine_mode_open')
                                    .tr,
                            color: _flagMode
                                ? NeonTheme.orange
                                : NeonTheme.cyan,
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
                    const SizedBox(height: 16),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Column(
                          key: const Key('mineBoard'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var y = 0; y < 9; y++)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var x = 0; x < 9; x++) _cell(x, y),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
