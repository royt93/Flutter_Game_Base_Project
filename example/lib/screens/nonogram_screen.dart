import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'nonogram_save_v1';

// Three fixed 5 x 5 pictures ('#' is filled). The clues are read from them with
// [NonogramClues.fromGrid]; the checker accepts any picture that fits the clues.
const _pictures = <List<String>>[
  ['.#.#.', '#####', '#####', '.###.', '..#..'],
  ['..#..', '..#..', '#####', '..#..', '..#..'],
  ['..#..', '.##..', '#####', '.##..', '..#..'],
];

const _empty = 0, _filled = 1, _marked = 2;

/// A small nonogram on [NonogramClues] and [NonogramChecker]: fill the cells
/// the clues call for, mark the ones you know are blank, then press Check. The
/// screen only draws and routes taps; the clues and the verdict come from the
/// kit.
class NonogramScreen extends StatefulWidget {
  const NonogramScreen({super.key, this.seed});

  /// Seed for the first "random puzzle" press; null draws a fresh one each time.
  final int? seed;

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  late final VersionedJsonStore<Map<String, Object?>> _save;
  int _picture = 0;
  int? _seed; // set while a generated puzzle is shown, else a fixed picture
  NonogramPuzzle? _generated;
  late List<int> _cells;
  bool _markMode = false;
  int? _wrong; // lines to fix after the last Check; null before any Check

  NonogramClues get _clues => _generated?.clues ?? _cluesOf(_picture);

  static NonogramClues _cluesOf(int picture) {
    final rows = _pictures[picture];
    return (NonogramClues.fromGrid(
              Grid<bool>.generate(5, 5, (p) => rows[p.y][p.x] == '#'),
            )
            as SdkSuccess<NonogramClues>)
        .value;
  }

  // The first seed from [from] on that gives a puzzle line logic can finish.
  static (int, NonogramPuzzle) _generate(int from) {
    for (var s = from; ; s++) {
      final r = NonogramGenerator.generate(width: 5, height: 5, seed: s);
      if (r is SdkSuccess<NonogramPuzzle>) return (s, r.value);
    }
  }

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
    _cells = List.filled(25, _empty);
    final saved = _save.load();
    final picture = saved?['picture'];
    final cells = saved?['cells'];
    if (picture is int &&
        picture >= 0 &&
        picture < _pictures.length &&
        cells is List &&
        cells.length == 25 &&
        cells.every((v) => v is int && v >= _empty && v <= _marked)) {
      _picture = picture;
      _cells = cells.cast<int>().toList();
      final seed = saved?['seed'];
      if (seed is int) {
        final (used, puzzle) = _generate(seed);
        // Only a save of exactly this puzzle is resumed as a generated one.
        if (used == seed) {
          _seed = seed;
          _generated = puzzle;
        } else {
          _cells = List.filled(25, _empty);
        }
      }
    }
  }

  // A failed write only loses the resume point, so it is not worth crashing for.
  void _persist() => unawaited(
    _save
        .save({'picture': _picture, 'seed': _seed, 'cells': _cells})
        .catchError((Object _) {}),
  );

  void _tapCell(int i) {
    final target = _markMode ? _marked : _filled;
    setState(() {
      _cells[i] = _cells[i] == target ? _empty : target;
      _wrong = null;
    });
    _persist();
  }

  void _check() {
    final r = NonogramChecker.check(
      _clues,
      Grid<bool>.generate(5, 5, (p) => _cells[p.y * 5 + p.x] == _filled),
    );
    final check = (r as SdkSuccess<NonogramCheck>).value;
    setState(() => _wrong = check.wrongRows.length + check.wrongColumns.length);
  }

  void _randomPuzzle() {
    final (seed, puzzle) = _generate(
      widget.seed ?? Random().nextInt(0x7fffffff),
    );
    setState(() {
      _seed = seed;
      _generated = puzzle;
      _cells = List.filled(25, _empty);
      _wrong = null;
    });
    _persist();
  }

  void _nextPicture() {
    setState(() {
      _seed = null;
      _generated = null;
      _picture = (_picture + 1) % _pictures.length;
      _cells = List.filled(25, _empty);
      _wrong = null;
    });
    _persist();
  }

  Widget _cell(int i, double size) {
    final v = _cells[i];
    final x = i % 5, y = i ~/ 5;
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state':
            (v == _filled
                    ? 'nono_filled'
                    : v == _marked
                    ? 'nono_marked'
                    : 'nono_empty')
                .tr,
      }),
      button: true,
      onTap: () => _tapCell(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            color: v == _filled ? NeonTheme.teal : NeonTheme.cardAlt,
            borderRadius: BorderRadius.circular(4),
            child: InkWell(
              key: Key('nonoCell$i'),
              borderRadius: BorderRadius.circular(4),
              onTap: () => _tapCell(i),
              child: Center(
                child: Text(
                  v == _marked ? '×' : '',
                  style: TextStyle(
                    fontSize: size * 0.6,
                    fontWeight: FontWeight.bold,
                    color: NeonTheme.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _clue(List<int> runs, double size, {required bool column}) {
    final style = TextStyle(
      fontSize: size * 0.42,
      fontWeight: FontWeight.bold,
      color: NeonTheme.ink,
    );
    // Scaled down, never wider than its slot, however large the text setting.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: column ? Alignment.bottomCenter : Alignment.centerRight,
      child: column
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [for (final r in runs) Text('$r', style: style)],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in runs)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text('$r', style: style),
                  ),
              ],
            ),
    );
  }

  Widget _message(String text, bool visible, Key? key) => Visibility(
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
    final clues = _clues;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'nono_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad) / 6.6)
                        .clamp(24.0, 56.0)
                        .floorToDouble();
                    final clueW = size * 1.6, clueH = size * 1.6;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'nono_help'.tr,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'nono_solved'.tr,
                                _wrong == 0,
                                const Key('nonoSolved'),
                              ),
                              _message(
                                'nono_wrong'.trParams({'n': '${_wrong ?? 0}'}),
                                (_wrong ?? 0) > 0,
                                const Key('nonoWrong'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Directionality(
                                textDirection: TextDirection.ltr,
                                child: Column(
                                  key: const Key('nonoBoard'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(width: clueW),
                                        for (var x = 0; x < 5; x++)
                                          SizedBox(
                                            width: size,
                                            height: clueH,
                                            child: _clue(
                                              clues.columns[x],
                                              size,
                                              column: true,
                                            ),
                                          ),
                                      ],
                                    ),
                                    for (var y = 0; y < 5; y++)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: clueW,
                                            height: size,
                                            child: _clue(
                                              clues.rows[y],
                                              size,
                                              column: false,
                                            ),
                                          ),
                                          for (var x = 0; x < 5; x++)
                                            _cell(y * 5 + x, size),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              Semantics(
                                toggled: _markMode,
                                child: CommonButton(
                                  key: const Key('nonoMode'),
                                  label:
                                      (_markMode
                                              ? 'nono_mode_mark'
                                              : 'nono_mode_fill')
                                          .tr,
                                  color: _markMode
                                      ? NeonTheme.orange
                                      : NeonTheme.cyan,
                                  onTap: () =>
                                      setState(() => _markMode = !_markMode),
                                ),
                              ),
                              CommonButton(
                                key: const Key('nonoCheck'),
                                label: 'nono_check'.tr,
                                color: NeonTheme.magenta,
                                onTap: _check,
                              ),
                              CommonButton(
                                key: const Key('nonoNext'),
                                label: 'nono_next'.tr,
                                color: NeonTheme.teal,
                                onTap: _nextPicture,
                              ),
                              CommonButton(
                                key: const Key('nonoRandom'),
                                label: 'nono_random'.tr,
                                color: NeonTheme.orange,
                                onTap: _randomPuzzle,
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
