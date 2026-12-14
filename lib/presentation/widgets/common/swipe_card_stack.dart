import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/neon_theme.dart';
import 'common_button.dart';

/// What the player decided about a card in a [SwipeCardStack].
///
/// [skip] is the START side (left in left-to-right text, right in right-to-left)
/// and [pick] is the END side, so the stack mirrors with the reading direction.
enum SwipeDecision { skip, pick }

/// Lets code swipe the top card of a [SwipeCardStack] or undo the last swipe.
/// Create it in a `State`, pass it to the stack, and `dispose` nothing: the
/// stack detaches itself. Before it is attached, or after the stack is gone,
/// every method returns `false`.
class SwipeCardController {
  _SwipeHost? _host;

  /// Swipes the top card to the end side, like dragging it there. `false` when
  /// there is no card, a card is already flying away, or nothing is attached.
  bool swipePick() => _host?.commit(SwipeDecision.pick) ?? false;

  /// Swipes the top card to the start side.
  bool swipeSkip() => _host?.commit(SwipeDecision.skip) ?? false;

  /// Brings the last swiped card back on top. `false` unless the stack was
  /// built with `allowUndoLast` and a card was swiped since the last undo.
  bool undoLast() => _host?.undo() ?? false;

  /// Whether [undoLast] would do something right now.
  bool get canUndo => _host?.canUndo ?? false;
}

abstract interface class _SwipeHost {
  bool commit(SwipeDecision decision);
  bool undo();
  bool get canUndo;
}

/// A stack of cards the player drags left or right to decide on each one
/// (a quick-pick screen: choose a skin, keep or drop a card, answer yes or no).
///
/// The top card follows the finger and tilts a little. Let go past
/// [thresholdFraction] of the width, or flick faster than [flingVelocity], and
/// it flies away and [onSwiped] is called; otherwise it slides back. Up to
/// [maxVisible] cards show, the ones below slightly smaller. The content of a
/// card is entirely [cardBuilder]; nothing is loaded here.
///
/// [items] are never removed by the widget. The stack shows `items[i]` from the
/// first one not yet swiped, so to add more cards put them at the END of the
/// list you pass in. Give the stack a new `key` to start over from the first
/// card. If the list becomes shorter than the number swiped, no card shows and
/// the swiped count drops to the new length (undo is then no longer offered), so
/// a later longer list continues from there.
///
/// Without dragging: two buttons ([skipLabel] at the start, [pickLabel] at the
/// end) are shown when [showButtons] is true, and ALWAYS while a screen reader
/// or switch access is on. The top card also offers both choices as screen
/// reader actions, so a decision never needs a swipe. With
/// [allowUndoLast] there is an undo button (and [SwipeCardController.undoLast])
/// that takes back the last swipe once; [onUndone] tells the app to revert it.
///
/// Reduced motion (`MediaQuery.disableAnimations`): no tilt, no fly-away and no
/// slide back; the card still follows the finger while dragging, then the
/// decision is applied (or the card snaps back) at once. [onSwiped] is called
/// either way, the moment the card is let go past the threshold, so a decision
/// is never lost if the screen closes during the animation. While a card is
/// flying away (about a fifth of a second) further swipes are ignored.
///
/// Only horizontal drags are used, so a scroll view around the stack keeps
/// scrolling vertically. There is no up or down swipe. The constructor throws
/// [ArgumentError] for a bad [maxVisible], [thresholdFraction] or
/// [flingVelocity], or for [allowUndoLast] without an [undoLabel].
class SwipeCardStack<T> extends StatefulWidget {
  SwipeCardStack({
    super.key,
    required this.items,
    required this.cardBuilder,
    required this.onSwiped,
    required this.pickLabel,
    required this.skipLabel,
    this.undoLabel,
    this.onUndone,
    this.controller,
    this.emptyBuilder,
    this.maxVisible = 3,
    this.allowUndoLast = false,
    this.showButtons = true,
    this.thresholdFraction = 0.3,
    this.flingVelocity = 700,
  }) {
    if (maxVisible < 1 || maxVisible > 10) {
      throw ArgumentError.value(maxVisible, 'maxVisible', 'must be 1..10');
    }
    if (!(thresholdFraction > 0 && thresholdFraction <= 1)) {
      throw ArgumentError.value(
        thresholdFraction,
        'thresholdFraction',
        'must be above 0 and at most 1',
      );
    }
    if (!(flingVelocity > 0) || flingVelocity.isInfinite) {
      throw ArgumentError.value(
        flingVelocity,
        'flingVelocity',
        'must be a positive finite number',
      );
    }
    if (allowUndoLast && (undoLabel == null || undoLabel!.trim().isEmpty)) {
      throw ArgumentError.value(
        undoLabel,
        'undoLabel',
        'is required when allowUndoLast is true',
      );
    }
  }

  /// All the cards, in order; the first not yet swiped is on top.
  final List<T> items;

  /// Builds the face of one card; it is given the whole card area to fill.
  final Widget Function(BuildContext context, T item) cardBuilder;

  /// Called once per swipe with the card and the decision.
  final void Function(T item, SwipeDecision decision) onSwiped;

  /// Names the end-side choice (button text and screen reader action).
  final String pickLabel;

  /// Names the start-side choice.
  final String skipLabel;

  /// Names the undo button; required with [allowUndoLast].
  final String? undoLabel;

  /// Called after the last swipe is taken back, with the card that returned.
  final void Function(T item)? onUndone;

  final SwipeCardController? controller;

  /// What to show when every card has been swiped. Default: nothing.
  final WidgetBuilder? emptyBuilder;

  /// How many cards show at once, 1 to 10.
  final int maxVisible;

  /// Whether the last swipe can be taken back once.
  final bool allowUndoLast;

  /// Whether to show the skip / pick buttons (always shown for screen readers).
  final bool showButtons;

  /// How far, as a fraction of the width, a drag must go to count.
  final double thresholdFraction;

  /// A flick faster than this many logical pixels per second counts even from
  /// a short drag.
  final double flingVelocity;

  @override
  State<SwipeCardStack<T>> createState() => _SwipeCardStackState<T>();
}

enum _Mode { idle, returning, leaving }

class _SwipeCardStackState<T> extends State<SwipeCardStack<T>>
    with SingleTickerProviderStateMixin
    implements _SwipeHost {
  static const _flyDuration = Duration(milliseconds: 220);
  static const _maxTilt = 0.25; // radians at one full width of drag
  static const _peekShrink = 0.04;
  static const _peek = 12.0;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: _flyDuration,
  )..addStatusListener(_onStatus);

  int _index = 0;
  double _dx = 0;
  double _returnFrom = 0;
  bool _undoable = false;
  _Mode _mode = _Mode.idle;
  T? _leavingItem;
  double _leaveFrom = 0;
  double _leaveTo = 0;
  double _width = 0;
  double _height = 0;
  // A cancelled touch (system takeover, palm rejection) must never decide.
  bool _touchCancelled = false;

  bool get _hasCard => _index < widget.items.length;

  @override
  bool get canUndo =>
      widget.allowUndoLast && _undoable && _mode != _Mode.leaving;

  bool get _reduced => NeonTheme.reducedMotion(context);

  @override
  void initState() {
    super.initState();
    widget.controller?._host = this;
  }

  @override
  void didUpdateWidget(SwipeCardStack<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (identical(old.controller?._host, this)) old.controller!._host = null;
      widget.controller?._host = this;
    }
    if (_index > widget.items.length) {
      _index = widget.items.length;
      _undoable = false;
      _settleNow();
    }
    if (!widget.allowUndoLast) _undoable = false;
  }

  @override
  void dispose() {
    if (identical(widget.controller?._host, this)) {
      widget.controller!._host = null;
    }
    _anim.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    setState(() {
      if (_mode == _Mode.returning) _dx = 0;
      _mode = _Mode.idle;
      _leavingItem = null;
    });
  }

  double get _animValue => Curves.easeOut.transform(_anim.value);

  double get _topDx =>
      _mode == _Mode.returning ? _returnFrom * (1 - _animValue) : _dx;

  void _settleNow() {
    _anim.stop();
    _mode = _Mode.idle;
    _dx = 0;
    _leavingItem = null;
  }

  // ---- decisions -------------------------------------------------------

  double _signFor(SwipeDecision d) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final towardStart = d == SwipeDecision.skip;
    return towardStart != rtl ? -1 : 1;
  }

  @override
  bool commit(SwipeDecision decision) {
    if (_mode == _Mode.leaving || !_hasCard) return false;
    final from = _topDx;
    final item = widget.items[_index];
    final reduced = _reduced;
    final sign = _signFor(decision);
    setState(() {
      _index++;
      _undoable = true;
      _anim.stop();
      _dx = 0;
      if (reduced) {
        _mode = _Mode.idle;
        _leavingItem = null;
      } else {
        _mode = _Mode.leaving;
        _leavingItem = item;
        _leaveFrom = from;
        _leaveTo = sign * (math.max(_width, 200) * 1.3 + 40);
        _anim.forward(from: 0);
      }
    });
    widget.onSwiped(item, decision);
    return true;
  }

  @override
  bool undo() {
    if (!canUndo || _index == 0) return false;
    setState(() {
      _index--;
      _undoable = false;
      _settleNow();
    });
    widget.onUndone?.call(widget.items[_index]);
    return true;
  }

  // ---- dragging --------------------------------------------------------

  void _dragStart(DragStartDetails _) {
    if (_mode == _Mode.leaving || !_hasCard) return;
    setState(() {
      _dx = _topDx;
      _anim.stop();
      _mode = _Mode.idle;
    });
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_mode != _Mode.idle || !_hasCard) return;
    setState(() => _dx += d.delta.dx);
  }

  void _dragEnd(DragEndDetails d) {
    if (_mode != _Mode.idle || !_hasCard) return;
    if (_touchCancelled) {
      _snapBack();
      return;
    }
    final vx = d.velocity.pixelsPerSecond.dx;
    double? direction;
    if (vx.abs() >= widget.flingVelocity) {
      direction = vx.sign;
    } else if (_dx.abs() >= _width * widget.thresholdFraction) {
      direction = _dx.sign;
    }
    if (direction == null) {
      _snapBack();
      return;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final towardStart = (direction < 0) != rtl;
    commit(towardStart ? SwipeDecision.skip : SwipeDecision.pick);
  }

  void _dragCancel() {
    if (_mode != _Mode.idle) return;
    _snapBack();
  }

  void _snapBack() {
    if (_dx == 0) return;
    if (_reduced) {
      setState(() => _dx = 0);
      return;
    }
    setState(() {
      _returnFrom = _dx;
      _mode = _Mode.returning;
      _anim.forward(from: 0);
    });
  }

  // ---- build -----------------------------------------------------------

  Widget _card(BuildContext context, T item) => Padding(
    padding: const EdgeInsets.all(16),
    child: widget.cardBuilder(context, item),
  );

  @override
  Widget build(BuildContext context) {
    final showButtons =
        widget.showButtons || MediaQuery.accessibleNavigationOf(context);
    final reduced = _reduced;
    return Column(
      children: [
        Expanded(
          // Room for the slivers of the lower cards, so they never reach the
          // buttons however large maxVisible is.
          child: Padding(
            padding: EdgeInsets.only(bottom: _peek * (widget.maxVisible - 1)),
            child: LayoutBuilder(
              builder: (context, c) {
                _width = c.maxWidth;
                _height = c.maxHeight.isFinite ? c.maxHeight : 0;
                return AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => _stack(context, reduced),
                );
              },
            ),
          ),
        ),
        if (showButtons) _buttons(),
      ],
    );
  }

  Widget _stack(BuildContext context, bool reduced) {
    final children = <Widget>[];
    final last = math.min(widget.items.length, _index + widget.maxVisible);
    for (var i = last - 1; i > _index; i--) {
      final depth = i - _index;
      children.add(
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Transform.translate(
                // Shrinking about the top edge pulls the bottom edge up by
                // 4% of the height per level; the offset puts that back and
                // adds a 12 px sliver, so lower cards always peek out below.
                offset: Offset(0, depth * (_peekShrink * _height + _peek)),
                child: Transform.scale(
                  alignment: Alignment.topCenter,
                  scale: 1 - _peekShrink * depth,
                  child: _card(context, widget.items[i]),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (_hasCard) {
      final dx = _topDx;
      final angle = reduced || _width <= 0
          ? 0.0
          : (dx / _width).clamp(-1.0, 1.0) * _maxTilt;
      children.add(
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _touchCancelled = false,
            onPointerCancel: (_) => _touchCancelled = true,
            child: GestureDetector(
              key: const ValueKey('swipe-card-top'),
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _dragStart,
              onHorizontalDragUpdate: _dragUpdate,
              onHorizontalDragEnd: _dragEnd,
              onHorizontalDragCancel: _dragCancel,
              child: Semantics(
                key: const ValueKey('swipe-card-semantics'),
                container: true,
                customSemanticsActions: {
                  CustomSemanticsAction(label: widget.pickLabel): () =>
                      commit(SwipeDecision.pick),
                  CustomSemanticsAction(label: widget.skipLabel): () =>
                      commit(SwipeDecision.skip),
                },
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.rotate(
                    angle: angle,
                    child: _card(context, widget.items[_index]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } else if (_mode != _Mode.leaving) {
      final empty = widget.emptyBuilder;
      if (empty != null) children.add(Positioned.fill(child: empty(context)));
    }
    if (_mode == _Mode.leaving && _leavingItem is T) {
      final x = _leaveFrom + (_leaveTo - _leaveFrom) * _animValue;
      final angle = (x / math.max(_width, 1)).clamp(-1.0, 1.0) * _maxTilt;
      children.add(
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: (1 - _animValue * 0.6).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(x, 0),
                  child: Transform.rotate(
                    angle: angle,
                    child: _card(context, _leavingItem as T),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Stack(clipBehavior: Clip.none, children: children);
  }

  Widget _buttons() {
    final busy = _mode == _Mode.leaving || !_hasCard;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: CommonButton(
              key: const ValueKey('swipe-card-skip'),
              label: widget.skipLabel,
              variant: CommonButtonVariant.secondary,
              onTap: busy ? null : () => commit(SwipeDecision.skip),
            ),
          ),
          if (widget.allowUndoLast) ...[
            const SizedBox(width: 8),
            CommonButton(
              key: const ValueKey('swipe-card-undo'),
              icon: Icons.undo_rounded,
              variant: CommonButtonVariant.icon,
              semanticLabel: widget.undoLabel,
              onTap: canUndo ? undo : null,
            ),
            const SizedBox(width: 8),
          ] else
            const SizedBox(width: 12),
          Expanded(
            child: CommonButton(
              key: const ValueKey('swipe-card-pick'),
              label: widget.pickLabel,
              onTap: busy ? null : () => commit(SwipeDecision.pick),
            ),
          ),
        ],
      ),
    );
  }
}
