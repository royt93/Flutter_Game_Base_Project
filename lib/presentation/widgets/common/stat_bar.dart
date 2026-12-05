import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import '../../../core/utils/format.dart';

/// Horizontal stat bar for HP, mana, XP and similar: an optional [label], a
/// bar filled to `value / max`, and the numbers (`value / max`) when
/// [showValue] is true.
///
/// When [value] drops, a lighter "lag" strip stays at the old level and then
/// shrinks to the new one, so the player sees how much was just lost; when it
/// rises, the bar grows. With reduced motion on, the bar jumps straight to the
/// new value. [value] outside `[0, max]` is drawn clamped (a stat that briefly
/// overshoots must not throw). The bar fills from the leading edge, so in a
/// right-to-left layout it fills from the right.
///
/// A screen reader hears the label and then "value of max" once, not every animation
/// step. The constructor throws [ArgumentError] when [max] is not a positive
/// number or [value] is NaN.
class StatBar extends StatefulWidget {
  StatBar({
    super.key,
    required this.value,
    required this.max,
    this.label,
    this.color,
    this.showValue = true,
    this.height = 14,
    this.lagDuration = const Duration(milliseconds: 700),
    this.lagDelay = const Duration(milliseconds: 350),
    this.semanticLabel,
  }) {
    if (!max.isFinite || max <= 0) {
      throw ArgumentError.value(max, 'max', 'must be finite and > 0');
    }
    if (value.isNaN) {
      throw ArgumentError.value(value, 'value', 'must not be NaN');
    }
    if (!height.isFinite || height <= 0) {
      throw ArgumentError.value(height, 'height', 'must be finite and > 0');
    }
    if (lagDuration < Duration.zero || lagDelay < Duration.zero) {
      throw ArgumentError('lagDuration and lagDelay must not be negative');
    }
  }

  final double value;
  final double max;
  final String? label;
  final Color? color;
  final bool showValue;
  final double height;

  /// How long the lag strip takes to catch up after a drop.
  final Duration lagDuration;

  /// How long the lag strip waits before it starts to shrink.
  final Duration lagDelay;

  /// Overrides what a screen reader says; defaults to [label].
  final String? semanticLabel;

  @override
  State<StatBar> createState() => _StatBarState();
}

class _StatBarState extends State<StatBar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  Timer? _delay;
  late double _lag = _fraction;
  double _lagFrom = 0;
  double _lagTo = 0;

  double get _fraction => (widget.value / widget.max).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTick);
  }

  void _onTick() {
    setState(() {
      _lag =
          _lagFrom +
          (_lagTo - _lagFrom) * Curves.easeOut.transform(_controller.value);
    });
  }

  void _cancelLag() {
    _delay?.cancel();
    _delay = null;
    _controller.stop();
  }

  @override
  void didUpdateWidget(StatBar old) {
    super.didUpdateWidget(old);
    final next = _fraction;
    final before = (old.value / old.max).clamp(0.0, 1.0);
    if (next == before && old.max == widget.max) return;
    _cancelLag();
    if (NeonTheme.reducedMotion(context) || next >= _lag) {
      // A gain, or reduced motion: show the new level at once.
      _lag = next;
      return;
    }
    // A loss: the lag strip waits at its current level, then shrinks.
    _lagFrom = _lag;
    _lagTo = next;
    _delay = Timer(widget.lagDelay, () {
      _delay = null;
      if (!mounted) return;
      _controller.duration = widget.lagDuration;
      _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? NeonTheme.lime;
    final clamped = widget.value.clamp(0.0, widget.max);
    final shown = clamped.round();
    final maxShown = widget.max.round();
    final spoken = widget.semanticLabel ?? widget.label;
    final numbers = '${fmtNum(shown)} / ${fmtNum(maxShown)}';
    final valueMaxWidth = MediaQuery.sizeOf(context).width * 0.5;
    return Semantics(
      container: true,
      label: spoken,
      value: '${fmtNum(shown)} of ${fmtNum(maxShown)}',
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.label != null || widget.showValue)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.label ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: NeonTheme.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (widget.showValue)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: NeonTheme.s8,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: valueMaxWidth),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              numbers,
                              maxLines: 1,
                              style: TextStyle(
                                color: NeonTheme.inkSoft,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(widget.height / 2),
                  child: SizedBox(
                    height: widget.height,
                    child: Stack(
                      alignment: AlignmentDirectional.centerStart,
                      children: [
                        Positioned.fill(
                          child: ColoredBox(color: NeonTheme.cardAlt),
                        ),
                        PositionedDirectional(
                          key: const ValueKey('stat_bar_lag'),
                          start: 0,
                          top: 0,
                          bottom: 0,
                          width: width * _lag.clamp(0.0, 1.0),
                          child: ColoredBox(
                            color: color.withValues(alpha: 0.35),
                          ),
                        ),
                        PositionedDirectional(
                          key: const ValueKey('stat_bar_fill'),
                          start: 0,
                          top: 0,
                          bottom: 0,
                          width: width * _fraction,
                          child: ColoredBox(color: color),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
