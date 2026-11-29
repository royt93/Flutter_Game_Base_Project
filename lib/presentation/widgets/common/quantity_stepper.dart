import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import '../../../core/utils/format.dart';

/// Controlled `-` / value / `+` quantity picker for shop, crafting and
/// inventory rows. Tap steps once; holding a button repeats and speeds up to a
/// floor, and always stops on release, cancel, disable or dispose.
///
/// The value never leaves `[min, max]`. A [value] outside that range (e.g. a
/// stock count that shrank) is shown clamped instead of throwing, and the next
/// step starts from the clamped value. Screen readers get one adjustable node
/// (increase/decrease) instead of two tiny buttons.
class QuantityStepper extends StatefulWidget {
  QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.min,
    required this.max,
    this.step = 1,
    this.enabled = true,
    this.semanticLabel,
    this.initialRepeatDelay = const Duration(milliseconds: 400),
  }) {
    if (min > max) {
      throw ArgumentError.value(min, 'min', 'must be <= max ($max)');
    }
    if (step <= 0) {
      throw ArgumentError.value(step, 'step', 'must be positive');
    }
    if (initialRepeatDelay < Duration.zero) {
      throw ArgumentError.value(
        initialRepeatDelay,
        'initialRepeatDelay',
        'must not be negative',
      );
    }
  }

  final int value;
  final ValueChanged<int>? onChanged;
  final int min;
  final int max;
  final int step;
  final bool enabled;

  /// Names what is being counted ("Quantity", "Gems"); read with the value.
  final String? semanticLabel;

  /// Pause between the first step and the first repeat while held.
  final Duration initialRepeatDelay;

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  static const _startIntervalMs = 160;
  static const _minIntervalMs = 40;
  static const _accelerationMs = 12;

  Timer? _timer;
  int? _pointer;
  int _direction = 0;
  int _ticks = 0;

  bool get _canChange => widget.enabled && widget.onChanged != null;
  int get _current => widget.value.clamp(widget.min, widget.max);

  /// Applies one step; returns false when nothing changed (at a bound).
  bool _stepOnce(int direction) {
    if (!_canChange) return false;
    final next = (_current + direction * widget.step).clamp(
      widget.min,
      widget.max,
    );
    if (next == _current) return false;
    widget.onChanged!(next);
    return true;
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _pointer = null;
    _direction = 0;
    _ticks = 0;
  }

  void _down(int pointer, int direction) {
    if (_pointer != null) return;
    _pointer = pointer;
    _direction = direction;
    _ticks = 0;
    if (!_stepOnce(direction)) {
      _pointer = null;
      return;
    }
    _timer = Timer(widget.initialRepeatDelay, _repeat);
  }

  void _repeat() {
    if (!mounted || !_stepOnce(_direction)) {
      _stop();
      return;
    }
    _ticks++;
    final ms = math.max(
      _minIntervalMs,
      _startIntervalMs - _ticks * _accelerationMs,
    );
    _timer = Timer(Duration(milliseconds: ms), _repeat);
  }

  @override
  void didUpdateWidget(QuantityStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canChange) _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = _current;
    final canDec = _canChange && value > widget.min;
    final canInc = _canChange && value < widget.max;
    final text = fmtNum(value);
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: text,
      enabled: _canChange,
      increasedValue: canInc
          ? fmtNum((value + widget.step).clamp(widget.min, widget.max))
          : null,
      decreasedValue: canDec
          ? fmtNum((value - widget.step).clamp(widget.min, widget.max))
          : null,
      onIncrease: canInc ? () => _stepOnce(1) : null,
      onDecrease: canDec ? () => _stepOnce(-1) : null,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StepButton(
              icon: Icons.remove_rounded,
              enabled: canDec,
              onDown: (p) => _down(p, -1),
              onEnd: (p) {
                if (p == _pointer) _stop();
              },
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: NeonTheme.s8),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _canChange ? NeonTheme.ink : NeonTheme.muted,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            _StepButton(
              icon: Icons.add_rounded,
              enabled: canInc,
              onDown: (p) => _down(p, 1),
              onEnd: (p) {
                if (p == _pointer) _stop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onDown,
    required this.onEnd,
  });

  final IconData icon;
  final bool enabled;
  final ValueChanged<int> onDown;
  final ValueChanged<int> onEnd;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: enabled ? (e) => onDown(e.pointer) : null,
      onPointerUp: (e) => onEnd(e.pointer),
      onPointerCancel: (e) => onEnd(e.pointer),
      child: SizedBox(
        width: 48,
        height: 48,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: NeonTheme.card,
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled ? NeonTheme.purple : NeonTheme.muted,
              width: 2,
            ),
            boxShadow: enabled ? NeonTheme.drop(y: 2, blur: 4) : null,
          ),
          child: Icon(
            icon,
            color: enabled ? NeonTheme.purple : NeonTheme.muted,
          ),
        ),
      ),
    );
  }
}
