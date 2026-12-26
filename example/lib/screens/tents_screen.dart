import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'tents_save_v1';
const _size = 5;

/// A small Tents and Trees on [TentsAndTreesGenerator] and
/// [TentsAndTrees.check]: tap an empty cell to place or remove a tent, then
/// press Check.
class TentsScreen extends StatefulWidget {
  const TentsScreen({super.key, this.seed});

  final int? seed;

  @override
  State<TentsScreen> createState() => _TentsScreenState();
}

class _TentsScreenState extends State<TentsScreen> {
  late int _seed;
  late TentsAndTreesPuzzle _puzzle;
  late List<bool> _tents;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  TentsAndTreesCheck? _report;

  (int, TentsAndTreesPuzzle) _generate(int seed) {
    for (var s = seed; ; s++) {
      final r = TentsAndTreesGenerator.generate(size: _size, seed: s);
      if (r is SdkSuccess<TentsAndTreesPuzzle>) return (s, r.value);
    }
  }

  int _newSeed() => widget.seed ?? Random().nextInt(0x7fffffff);

  static bool _tree(TentsAndTreesPuzzle p, int i) =>
      p.trees[GridPoint(i % _size, i ~/ _size)];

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
    _tents = List<bool>.filled(_size * _size, false);
    final saved = _save.load();
    final seed = saved?['seed'];
    final board = saved?['tents'];
    if (seed is int &&
        board is List &&
        board.length == _size * _size &&
        board.every((v) => v == 0 || v == 1)) {
      final (used, puzzle) = _generate(seed);
      final cells = [for (final v in board) v == 1];
      if (used == seed &&
          [
            for (var i = 0; i < cells.length; i++)
              if (cells[i] && _tree(puzzle, i)) i,
          ].isEmpty) {
        _seed = seed;
        _puzzle = puzzle;
        _tents = cells;
      }
    }
  }

  // Only the resume point would be lost on write failure.
  void _persist() => unawaited(
    _save
        .save({
          'seed': _seed,
          'tents': [for (final t in _tents) t ? 1 : 0],
        })
        .catchError((Object _) {}),
  );

  TentsAndTreesCheck _verdict() =>
      (TentsAndTrees.check(
                size: _size,
                trees: _puzzle.trees,
                rowCounts: _puzzle.rowCounts,
                columnCounts: _puzzle.columnCounts,
                tents: Grid<bool>.generate(
                  _size,
                  _size,
                  (p) => _tents[p.y * _size + p.x],
                ),
              )
              as SdkSuccess<TentsAndTreesCheck>)
          .value;

  void _toggle(int i) {
    if (_tree(_puzzle, i)) return;
    setState(() {
      _tents[i] = !_tents[i];
      _report = null;
    });
    _persist();
  }

  void _restart() {
    final (seed, puzzle) = _generate(_newSeed());
    setState(() {
      _seed = seed;
      _puzzle = puzzle;
      _tents = List<bool>.filled(_size * _size, false);
      _report = null;
    });
    _persist();
  }

  Widget _count(int n, double size, bool wrong) => SizedBox(
    width: size,
    height: size,
    child: Semantics(
      label: 'tents_count'.trParams({'n': '$n'}),
      excludeSemantics: true,
      child: Center(
        child: Text(
          '$n',
          style: TextStyle(
            fontSize: size * 0.45,
            fontWeight: FontWeight.bold,
            color: wrong ? NeonTheme.magenta : NeonTheme.ink,
          ),
        ),
      ),
    ),
  );

  Widget _cell(int i, double size, Set<int> touching, Set<int> unmatched) {
    final x = i % _size, y = i ~/ _size;
    final tree = _tree(_puzzle, i);
    final tent = _tents[i];
    final flagged = touching.contains(i) || unmatched.contains(i);
    final state = tree
        ? 'tents_tree'.tr
        : (tent ? 'tents_tent'.tr : 'tents_empty'.tr);
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: !tree,
      selected: tent,
      onTap: tree ? null : () => _toggle(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Material(
          color: flagged
              ? NeonTheme.orange
              : (tree ? NeonTheme.card : NeonTheme.cardAlt),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: flagged ? NeonTheme.magenta : NeonTheme.inkSoft,
              width: flagged ? 2.5 : 1.5,
            ),
          ),
          child: InkWell(
            key: Key('tentsCell$i'),
            onTap: tree ? null : () => _toggle(i),
            child: Center(
              child: tree
                  ? Icon(Icons.park, size: size * 0.6, color: NeonTheme.teal)
                  : (tent
                        ? Icon(
                            Icons.holiday_village,
                            size: size * 0.6,
                            color: NeonTheme.ink,
                          )
                        : const SizedBox.shrink()),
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
    final report = _report;
    final touching = {
      for (final p in [...?report?.touching]) p.y * _size + p.x,
    };
    final unmatched = {
      for (final p in [...?report?.unmatchedTrees, ...?report?.unmatchedTents])
        p.y * _size + p.x,
    };
    final problems = report == null
        ? 0
        : report.touching.length +
              report.wrongRows.length +
              report.wrongColumns.length +
              report.unmatchedTrees.length +
              report.unmatchedTents.length;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'tents_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final unit =
                        ((box.maxWidth - 2 * pad - _size * 4) / (_size + 1))
                            .clamp(34.0, 60.0)
                            .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'tents_help'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'tents_solved'.tr,
                                report?.isSolved == true,
                                const Key('tentsSolved'),
                              ),
                              _message(
                                'tents_issues'.trParams({'n': '$problems'}),
                                report != null && !report.isSolved,
                                const Key('tentsIssues'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('tentsBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(width: unit + 4),
                                      for (var x = 0; x < _size; x++) ...[
                                        _count(
                                          _puzzle.columnCounts[x],
                                          unit,
                                          report?.wrongColumns.contains(x) ==
                                              true,
                                        ),
                                        if (x + 1 < _size)
                                          const SizedBox(width: 4),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  for (var y = 0; y < _size; y++) ...[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _count(
                                          _puzzle.rowCounts[y],
                                          unit,
                                          report?.wrongRows.contains(y) == true,
                                        ),
                                        const SizedBox(width: 4),
                                        for (var x = 0; x < _size; x++) ...[
                                          _cell(
                                            y * _size + x,
                                            unit,
                                            touching,
                                            unmatched,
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
                                key: const Key('tentsCheck'),
                                label: 'tents_check'.tr,
                                semanticLabel: 'tents_check'.tr,
                                color: NeonTheme.teal,
                                onTap: () =>
                                    setState(() => _report = _verdict()),
                              ),
                              CommonButton(
                                key: const Key('tentsNew'),
                                label: 'tents_new'.tr,
                                semanticLabel: 'tents_new'.tr,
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
