import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'akari_save_v1';
const _size = 5;

/// A small Akari (Light Up) on [AkariGenerator] and [Akari.check]: tap a white
/// cell to place or remove a bulb, then press Check.
class AkariScreen extends StatefulWidget {
  const AkariScreen({super.key, this.seed});

  final int? seed;

  @override
  State<AkariScreen> createState() => _AkariScreenState();
}

class _AkariScreenState extends State<AkariScreen> {
  late int _seed;
  late AkariPuzzle _puzzle;
  late List<bool> _bulbs;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  AkariCheck? _report;

  (int, AkariPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = AkariGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<AkariPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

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
    final (seed0, puzzle0) = _generate(_newSeed());
    _seed = seed0;
    _puzzle = puzzle0;
    _bulbs = List<bool>.filled(_size * _size, false);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['bulbs'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v == 0 || v == 1)) {
      final (used, puzzle) = _generate(seed);
      final cells = [for (final v in board) v == 1];
      if (used == seed &&
          [
            for (var i = 0; i < cells.length; i++)
              if (cells[i] && _wall(puzzle, i)) i,
          ].isEmpty) {
        _seed = seed;
        _puzzle = puzzle;
        _bulbs = cells;
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save
        .save({
          'seed': _seed,
          'bulbs': [for (final b in _bulbs) b ? 1 : 0],
        })
        .catchError((Object _) {}),
  );

  static bool _wall(AkariPuzzle p, int i) =>
      p.black[GridPoint(i % _size, i ~/ _size)];

  AkariCheck _verdict() =>
      (Akari.check(
                size: _size,
                black: _puzzle.black,
                clues: _puzzle.clues,
                lights: Grid<bool>.generate(
                  _size,
                  _size,
                  (p) => _bulbs[p.y * _size + p.x],
                ),
              )
              as SdkSuccess<AkariCheck>)
          .value;

  void _toggle(int i) {
    if (_wall(_puzzle, i)) return;
    setState(() {
      _bulbs[i] = !_bulbs[i];
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _bulbs = List<bool>.filled(_size * _size, false);
      _report = null;
    });
    _persist();
  }

  Widget _cell(int i, double size, Set<int> unlit, Set<int> bad) {
    final x = i % _size, y = i ~/ _size;
    final p = GridPoint(x, y);
    final wall = _puzzle.black[p];
    final clue = _puzzle.clues[p];
    final bulb = _bulbs[i];
    final flagged = bad.contains(i);
    final lit = !wall && !unlit.contains(i);
    final state = wall
        ? (clue >= 0 ? '$clue' : 'akari_wall'.tr)
        : (bulb ? 'akari_bulb'.tr : (lit ? 'akari_lit'.tr : 'akari_dark'.tr));
    final color = wall
        ? NeonTheme.ink
        : (flagged
              ? NeonTheme.orange
              : (lit ? NeonTheme.cardAlt : NeonTheme.card));
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: !wall,
      selected: bulb,
      onTap: wall ? null : () => _toggle(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: flagged ? NeonTheme.magenta : NeonTheme.inkSoft,
              width: flagged ? 2.5 : 1.5,
            ),
          ),
          child: InkWell(
            key: Key('akariCell$i'),
            onTap: wall ? null : () => _toggle(i),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: wall
                    ? Text(
                        clue >= 0 ? '$clue' : '',
                        style: TextStyle(
                          fontSize: size * 0.5,
                          fontWeight: FontWeight.bold,
                          color: NeonTheme.card,
                        ),
                      )
                    : (bulb
                          ? Icon(
                              Icons.lightbulb,
                              size: size * 0.6,
                              color: NeonTheme.orange,
                            )
                          : const SizedBox.shrink()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(String text, bool visible, Key key) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: Text(
      text,
      key: visible ? key : null,
      textAlign: TextAlign.center,
      style: TextStyle(color: NeonTheme.ink, fontSize: 22),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final live = _verdict();
    final unlit = {for (final p in live.unlit) p.y * _size + p.x};
    final report = _report;
    final bad = <int>{
      for (final p in [...?report?.conflicts, ...?report?.wrongClues])
        p.y * _size + p.x,
    };
    final problems = report == null
        ? 0
        : report.conflicts.length +
              report.wrongClues.length +
              report.unlit.length;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'akari_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit =
                        ((box.maxWidth - 2 * pad - (_size - 1) * 4) / _size)
                            .clamp(36.0, 64.0)
                            .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'akari_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'akari_solved'.tr,
                                report?.isSolved == true,
                                const Key('akariSolved'),
                              ),
                              _message(
                                'akari_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('akariIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('akariBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var y = 0; y < _size; y++) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var x = 0; x < _size; x++) ...[
                                          _cell(
                                            y * _size + x,
                                            unit,
                                            unlit,
                                            bad,
                                          ),
                                          if (x + 1 < _size)
                                            const SizedBox(width: 4),
                                        ],
                                      ],
                                    ),
                                    if (y + 1 < _size)
                                      const SizedBox(height: 4),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('akariCheck'),
                                label: 'akari_check'.tr,
                                semanticLabel: 'akari_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('akariNew'),
                                label: 'akari_new'.tr,
                                semanticLabel: 'akari_new'.tr,
                                color: NeonTheme.magenta,
                                onTap: _restart,
                              ),
                            ],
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
