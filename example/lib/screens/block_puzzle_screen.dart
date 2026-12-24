import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'block_puzzle_save_v1';
const _side = 8;

List<GridPoint> _shape(List<(int, int)> cells) => [
  for (final (x, y) in cells) GridPoint(x, y),
];

final _pieces = <List<GridPoint>>[
  _shape([(0, 0)]),
  _shape([(0, 0), (1, 0)]),
  _shape([(0, 0), (0, 1)]),
  _shape([(0, 0), (1, 0), (2, 0)]),
  _shape([(0, 0), (0, 1), (0, 2)]),
  _shape([(0, 0), (1, 0), (0, 1), (1, 1)]),
  _shape([(0, 0), (0, 1), (1, 1)]),
];

/// A small block puzzle on [BlockPuzzleEngine]: pick a piece, tap the board
/// cell where its top-left corner goes. Full rows and columns clear. The
/// screen only draws and routes taps; the rules live in the engine.
class BlockPuzzleScreen extends StatefulWidget {
  const BlockPuzzleScreen({super.key, this.seed});

  final int? seed;

  @override
  State<BlockPuzzleScreen> createState() => _BlockPuzzleScreenState();
}

class _BlockPuzzleScreenState extends State<BlockPuzzleScreen> {
  late BlockPuzzleEngine _game;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int? _selected;

  BlockPuzzleEngine _create(int seed) =>
      (BlockPuzzleEngine.create(
                width: _side,
                height: _side,
                pieces: _pieces,
                seed: seed,
              )
              as SdkSuccess<BlockPuzzleEngine>)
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

  void _place(int x, int y) {
    final slot = _selected;
    if (slot == null || !_game.canPlace(slot, GridPoint(x, y))) return;
    setState(() {
      _game.place(slot, GridPoint(x, y));
      if (_game.handPiece(slot) == null) _selected = null;
    });
    _persist();
  }

  void _restart() {
    setState(() {
      _game = _create(_seed());
      _selected = null;
    });
    _persist();
  }

  Widget _preview(int piece, double cell, bool on) {
    final shape = _pieces[piece];
    final w = shape.map((c) => c.x).reduce(max) + 1;
    final h = shape.map((c) => c.y).reduce(max) + 1;
    final filled = shape.toSet();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var y = 0; y < h; y++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var x = 0; x < w; x++)
                Container(
                  width: cell,
                  height: cell,
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    color: filled.contains(GridPoint(x, y))
                        ? (on ? NeonTheme.orange : NeonTheme.teal)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _slot(int slot) {
    final piece = _game.handPiece(slot);
    final selected = _selected == slot;
    return Semantics(
      label: 'block_piece'.trParams({'n': '${slot + 1}'}),
      button: true,
      enabled: piece != null,
      selected: selected,
      onTap: piece == null ? null : () => setState(() => _selected = slot),
      excludeSemantics: true,
      child: SizedBox(
        width: 88,
        height: 88,
        child: Material(
          color: selected ? NeonTheme.card : NeonTheme.cardAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: selected ? NeonTheme.orange : Colors.transparent,
              width: 3,
            ),
          ),
          child: InkWell(
            key: Key('blockSlot$slot'),
            borderRadius: BorderRadius.circular(10),
            onTap: piece == null
                ? null
                : () => setState(() => _selected = slot),
            child: Center(
              child: piece == null
                  ? const SizedBox.shrink()
                  : _preview(piece, 16, selected),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(int x, int y, double size) {
    final filled = _game.isFilled(GridPoint(x, y));
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': (filled ? 'block_filled' : 'block_empty').tr,
      }),
      button: true,
      onTap: () => _place(x, y),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            color: filled ? NeonTheme.teal : NeonTheme.cardAlt,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              key: Key('blockCell${y * _side + x}'),
              borderRadius: BorderRadius.circular(6),
              onTap: () => _place(x, y),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lost = _game.status == BlockPuzzleStatus.lost;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'block_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad) / _side)
                        .clamp(24.0, 48.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'block_help'.tr,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'block_streak'.trParams({'n': '${_game.streak}'}),
                            key: const Key('blockStreak'),
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          // The message is always laid out, only hidden until the
                          // game ends, so the board never jumps (it can wrap to
                          // several lines, so a placeholder of one line is not
                          // enough).
                          Visibility(
                            visible: lost,
                            maintainSize: true,
                            maintainAnimation: true,
                            maintainState: true,
                            child: Text(
                              'block_lost'.tr,
                              key: lost ? const Key('blockResult') : null,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: NeonTheme.ink,
                                fontSize: 24,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [for (var s = 0; s < 3; s++) _slot(s)],
                          ),
                          const SizedBox(height: 12),
                          CommonButton(
                            key: const Key('blockRestart'),
                            label: 'merge_new_game'.tr,
                            color: NeonTheme.teal,
                            onTap: _restart,
                          ),
                          const SizedBox(height: 16),
                          Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Column(
                                  key: const Key('blockBoard'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (var y = 0; y < _side; y++)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var x = 0; x < _side; x++)
                                            _cell(x, y, size),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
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
}
