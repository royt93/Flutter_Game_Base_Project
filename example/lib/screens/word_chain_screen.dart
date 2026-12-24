import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:roy_casual_kit/roy_casual_kit.dart';

const _saveKey = 'word_chain_save_v1';
const _side = 4;

// A fixed 4 x 4 board (25 of the words below can be built on it) and a small
// English word list. The engine has no dictionary of its own; a real game
// would load a proper list.
const _board = 'htrecsactenribae';
const _words = <String>{
  'ant',
  'arc',
  'are',
  'art',
  'ate',
  'bold',
  'bone',
  'cane',
  'car',
  'care',
  'cat',
  'code',
  'cold',
  'cone',
  'core',
  'cure',
  'dog',
  'ear',
  'earth',
  'east',
  'eat',
  'era',
  'find',
  'fine',
  'gold',
  'hand',
  'hear',
  'heart',
  'hold',
  'ice',
  'kind',
  'land',
  'lane',
  'line',
  'meat',
  'mind',
  'mine',
  'mode',
  'more',
  'near',
  'nest',
  'net',
  'nice',
  'nine',
  'node',
  'not',
  'one',
  'pine',
  'race',
  'rat',
  'rest',
  'rice',
  'run',
  'sand',
  'sea',
  'seat',
  'smart',
  'son',
  'stare',
  'start',
  'stone',
  'store',
  'sun',
  'tar',
  'tea',
  'team',
  'tear',
  'ten',
  'test',
  'tin',
  'tone',
  'ton',
  'vest',
  'wand',
  'wind',
};

const _minLetters = 3;

/// A small word-chain game on [WordChainEngine]: tap touching letters, press
/// Submit. The screen only draws and routes taps; the chain rules, the word
/// list check and the save format come from the kit.
class WordChainScreen extends StatefulWidget {
  const WordChainScreen({super.key});

  @override
  State<WordChainScreen> createState() => _WordChainScreenState();
}

class _WordChainScreenState extends State<WordChainScreen> {
  late final WordChainEngine _engine;
  late final VersionedJsonStore<Map<String, Object?>> _save;
  WordSubmitResult? _last; // outcome of the last Submit; null after any edit

  @override
  void initState() {
    super.initState();
    _engine =
        (WordChainEngine.create(
                  board: Grid<String>.generate(
                    _side,
                    _side,
                    (p) => _board[p.y * _side + p.x],
                  ),
                  dictionary: _words,
                  minLength: _minLetters,
                  directions: 8,
                )
                as SdkSuccess<WordChainEngine>)
            .value;
    _save = VersionedJsonStore<Map<String, Object?>>(
      storage: StorageService.to,
      key: _saveKey,
      schemaVersion: 1,
      toJson: (json) => json,
      fromJson: (json) => json,
      migrate: (_, json) => json,
    );
    final saved = _save.load();
    // A bad or foreign save is refused whole and the game starts empty.
    if (saved != null) _engine.restore(saved);
  }

  // A failed write only loses the resume point, so it is not worth crashing for.
  void _persist() =>
      unawaited(_save.save(_engine.toJson()).catchError((Object _) {}));

  void _tap(int i) {
    final r = _engine.select(GridPoint(i % _side, i ~/ _side));
    if (r is SdkSuccess<bool> && r.value) {
      setState(() => _last = null);
      _persist();
    }
  }

  void _submit() {
    final r = _engine.submit();
    setState(() => _last = r);
    if (r == WordSubmitResult.accepted) _persist();
  }

  void _clear() {
    _engine.clear();
    setState(() => _last = null);
    _persist();
  }

  Widget _cell(int i, double size) {
    final x = i % _side, y = i ~/ _side;
    final step = _engine.path.indexOf(GridPoint(x, y));
    final chosen = step >= 0;
    final letter = _board[i].toUpperCase();
    final state = chosen ? '$letter, ${'word_chosen'.tr}' : letter;
    return Semantics(
      label: 'mine_cell'.trParams({
        'row': '${y + 1}',
        'col': '${x + 1}',
        'state': state,
      }),
      button: true,
      selected: chosen,
      onTap: () => _tap(i),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: chosen ? NeonTheme.cyan : NeonTheme.cardAlt,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              key: Key('wordCell$i'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => _tap(i),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontSize: size * 0.5,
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
    final last = _last;
    final found = _engine.foundWords;
    return Scaffold(
      body: NeonBg(
        child: SafeArea(
          child: Column(
            children: [
              NeonAppBar(title: 'word_title'.tr, onBack: Get.back),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final size = ((box.maxWidth - 2 * pad) / _side)
                        .clamp(36.0, 76.0)
                        .floorToDouble();
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        children: [
                          Text(
                            'word_help'.tr,
                            style: TextStyle(color: NeonTheme.ink),
                          ),
                          const SizedBox(height: 12),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              _message(
                                'word_accepted'.tr,
                                last == WordSubmitResult.accepted,
                                const Key('wordAccepted'),
                              ),
                              _message(
                                'word_short'.trParams({'n': '$_minLetters'}),
                                last == WordSubmitResult.tooShort,
                                const Key('wordShort'),
                              ),
                              _message(
                                'word_unknown'.tr,
                                last == WordSubmitResult.notInDictionary,
                                const Key('wordUnknown'),
                              ),
                              _message(
                                'word_again'.tr,
                                last == WordSubmitResult.alreadyFound,
                                const Key('wordAgain'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _engine.word.toUpperCase(),
                            key: const Key('wordCurrent'),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: NeonTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Column(
                                key: const Key('wordBoard'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var y = 0; y < _side; y++)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var x = 0; x < _side; x++)
                                          _cell(y * _side + x, size),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              CommonButton(
                                key: const Key('wordSubmit'),
                                label: 'word_submit'.tr,
                                color: NeonTheme.magenta,
                                onTap: _submit,
                              ),
                              CommonButton(
                                key: const Key('wordClear'),
                                label: 'word_clear'.tr,
                                color: NeonTheme.cyan,
                                onTap: _clear,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'word_found'.trParams({'n': '${found.length}'}),
                            key: const Key('wordCount'),
                            style: TextStyle(
                              fontSize: 18,
                              color: NeonTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            key: const Key('wordFound'),
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final w in found)
                                Chip(label: Text(w.toUpperCase())),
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
