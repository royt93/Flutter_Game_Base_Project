import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import 'common_button.dart';
import 'panel_card.dart';

/// A speech box for an NPC or a guided tutorial: the [text] types itself out,
/// one tap shows the whole line, the next tap calls [onNext].
///
/// Controlled by the app: the script, branching and speakers all come from the
/// caller. Pass a new [text] (or a different `key`) to show the next line; the
/// reveal restarts when [text] changes.
///
/// [charactersPerSecond] sets the typing speed (default 40); `0` shows the
/// whole line at once, and so does the device's reduced-motion setting.
/// Text is cut by user-perceived character, so emoji and combined letters are
/// never split in half.
///
/// With 1-4 [choices] the box ends on buttons: tapping the box itself after the
/// line is complete does nothing, and only a choice moves on, so a stray tap
/// cannot skip a question. Tapping the box while typing still shows the full
/// line. Screen readers hear the speaker and the whole line once (not letter by
/// letter); the box announces nothing else while typing.
///
/// The constructor throws [ArgumentError] for blank [text], more than four
/// [choices], a blank or duplicated choice label, or a negative
/// [charactersPerSecond]. A tall line scrolls inside the box instead of
/// overflowing.
class DialogueBox extends StatefulWidget {
  DialogueBox({
    super.key,
    this.speaker,
    required this.text,
    required this.onNext,
    this.choices = const [],
    this.onChoice,
    this.charactersPerSecond = 40,
  }) {
    if (text.trim().isEmpty) {
      throw ArgumentError.value(text, 'text', 'must not be blank');
    }
    if (charactersPerSecond < 0) {
      throw ArgumentError.value(
        charactersPerSecond,
        'charactersPerSecond',
        'must not be negative',
      );
    }
    if (choices.length > 4) {
      throw ArgumentError.value(
        choices.length,
        'choices.length',
        'must be at most 4',
      );
    }
    final seen = <String>{};
    for (final c in choices) {
      if (c.trim().isEmpty) {
        throw ArgumentError.value(c, 'choices', 'labels must not be blank');
      }
      if (!seen.add(c)) {
        throw ArgumentError.value(c, 'choices', 'labels must be unique');
      }
    }
    if (choices.isNotEmpty && onChoice == null) {
      throw ArgumentError.value(
        onChoice,
        'onChoice',
        'is required when choices are given',
      );
    }
  }

  /// Optional name shown above the line.
  final String? speaker;

  /// The line to show.
  final String text;

  /// Called on the tap that follows a fully shown line, when there are no
  /// [choices].
  final VoidCallback onNext;

  /// 0-4 answer labels shown once the line is complete.
  final List<String> choices;

  /// Called with the index of the chosen entry in [choices].
  final ValueChanged<int>? onChoice;

  /// Typing speed; `0` shows the full line immediately.
  final double charactersPerSecond;

  @override
  State<DialogueBox> createState() => _DialogueBoxState();
}

class _DialogueBoxState extends State<DialogueBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _typing = AnimationController(vsync: this)
    ..addListener(_onTick);
  late Characters _chars = widget.text.characters;
  int _shown = 0;
  bool _started = false;

  bool get _complete => _shown >= _chars.length;

  bool get _instant =>
      widget.charactersPerSecond == 0 || NeonTheme.reducedMotion(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _restart();
    } else if (_instant && !_complete) {
      _finish();
    }
  }

  @override
  void didUpdateWidget(DialogueBox old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _chars = widget.text.characters;
      _restart();
    } else if (old.charactersPerSecond != widget.charactersPerSecond) {
      _restart();
    }
  }

  void _restart() {
    _typing.stop();
    if (_instant) {
      _shown = _chars.length;
      return;
    }
    _shown = 0;
    _typing.duration = Duration(
      microseconds:
          (_chars.length /
                  widget.charactersPerSecond *
                  Duration.microsecondsPerSecond)
              .ceil(),
    );
    _typing.forward(from: 0);
  }

  void _onTick() {
    final next = (_typing.value * _chars.length).floor();
    if (next != _shown) setState(() => _shown = next);
  }

  void _finish() {
    _typing.stop();
    setState(() => _shown = _chars.length);
  }

  void _onBoxTap() {
    if (!_complete) {
      _finish();
    } else if (widget.choices.isEmpty) {
      widget.onNext();
    }
  }

  @override
  void dispose() {
    _typing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final speaker = widget.speaker;
    final visible = _chars.take(_shown).toString();
    final showChoices = _complete && widget.choices.isNotEmpty;
    final heard = speaker == null || speaker.trim().isEmpty
        ? widget.text
        : '$speaker: ${widget.text}';
    return Semantics(
      container: true,
      label: heard,
      onTap: _onBoxTap,
      child: ExcludeSemantics(
        excluding: !showChoices,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onBoxTap,
          child: PanelCard(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 96),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (speaker != null && speaker.trim().isNotEmpty) ...[
                    ExcludeSemantics(
                      child: Text(
                        speaker,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: NeonTheme.purple,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: NeonTheme.s8),
                  ],
                  Flexible(
                    child: SingleChildScrollView(
                      child: ExcludeSemantics(
                        child: Text(
                          visible,
                          key: const ValueKey('dialogueText'),
                          style: TextStyle(
                            color: NeonTheme.ink,
                            fontSize: 16,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showChoices) ...[
                    const SizedBox(height: 12),
                    for (var i = 0; i < widget.choices.length; i++) ...[
                      if (i > 0) const SizedBox(height: NeonTheme.s8),
                      CommonButton(
                        key: ValueKey('dialogueChoice$i'),
                        label: widget.choices[i],
                        variant: CommonButtonVariant.secondary,
                        onTap: () => widget.onChoice!(i),
                      ),
                    ],
                  ] else if (_complete) ...[
                    const SizedBox(height: NeonTheme.s8),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.arrow_drop_down_rounded,
                          color: NeonTheme.inkSoft,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
