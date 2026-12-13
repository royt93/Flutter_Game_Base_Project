import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';

import '../../../core/neon_theme.dart';
import '../../../core/onboarding_coordinator_service.dart';
import 'tooltip_bubble.dart';

/// Where a [CoachMark] sits relative to the widget it points at.
enum CoachMarkPlacement {
  /// Above the target when there is room, otherwise below.
  auto,

  /// Always above the target (the arrow points down at it).
  above,

  /// Always below the target (the arrow points up at it).
  below,
}

/// A small hint bubble that points at one widget on screen. Unlike a spotlight
/// it does NOT dim the screen or block the screen underneath: taps on the app
/// go straight through, and only the bubble itself catches a tap (which closes
/// it). Use it for "tip: tap here" nudges, not for a guided tutorial (see
/// `TutorialSequence` for that).
///
/// Show one with [CoachMark.show]. The bubble is placed in the root `Overlay`
/// (the same approach as `ToastBanner`, so it also works above a Flame
/// `GameWidget`), follows the target if it moves or the screen rotates, picks
/// the side with room, keeps itself inside the screen and aims its arrow at the
/// middle of the target. It closes when the player taps it, when [duration]
/// passes (if given), when the target leaves the tree, or when you call
/// [CoachMarkHandle.dismiss]. With reduced motion it appears and disappears
/// without fading. Screen readers hear [message] when it appears.
///
/// [CoachMark.showOnce] remembers, through `OnboardingCoordinatorService`, that
/// the player has seen the hint, so it appears once. Without that service
/// registered it shows every time.
///
/// There is no automatic hide by default: the player may not have read it yet.
class CoachMark {
  CoachMark._();

  /// Shows a hint for [target] and returns a handle to close it early, or
  /// `null` when nothing was shown (the target is not mounted).
  ///
  /// Throws [ArgumentError] for a blank [message] or a non-positive
  /// [duration].
  static CoachMarkHandle? show(
    BuildContext context, {
    required GlobalKey target,
    required String message,
    CoachMarkPlacement placement = CoachMarkPlacement.auto,
    Color? color,
    Duration? duration,
    VoidCallback? onDismissed,
  }) {
    if (message.trim().isEmpty) {
      throw ArgumentError.value(message, 'message', 'must not be blank');
    }
    if (duration != null && duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'must be positive');
    }
    if (target.currentContext == null) return null;
    final overlay = Overlay.of(context, rootOverlay: true);
    final handle = CoachMarkHandle._();
    final reduced = NeonTheme.reducedMotion(context);
    late OverlayEntry entry;
    var released = false;
    void release() {
      if (released) return;
      released = true;
      entry.remove();
      entry.dispose();
      onDismissed?.call();
    }

    handle._release = release;
    entry = OverlayEntry(
      builder: (_) => _CoachMarkOverlay(
        target: target,
        message: message,
        placement: placement,
        color: color ?? NeonTheme.purple,
        duration: duration,
        reducedMotion: reduced,
        onDismiss: release,
        onTornDown: () => scheduleMicrotask(release),
      ),
    );
    overlay.insert(entry);
    return handle;
  }

  /// Like [show], but only the first time for [id]: the player's "seen" state
  /// is saved with `OnboardingCoordinatorService` when the hint closes, at
  /// [version] (raise it to show an updated hint to people who saw the old
  /// one). Shows nothing, and returns `null`, when [id] was already seen at
  /// [version]. Without the service it behaves like [show].
  ///
  /// Throws [ArgumentError] for a blank [id] or a [version] below 1, as well as
  /// the errors of [show].
  static CoachMarkHandle? showOnce(
    BuildContext context, {
    required String id,
    required GlobalKey target,
    required String message,
    int version = 1,
    CoachMarkPlacement placement = CoachMarkPlacement.auto,
    Color? color,
    Duration? duration,
    VoidCallback? onDismissed,
  }) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be blank');
    }
    if (version < 1) {
      throw ArgumentError.value(version, 'version', 'must be >= 1');
    }
    final service = Get.isRegistered<OnboardingCoordinatorService>()
        ? Get.find<OnboardingCoordinatorService>()
        : null;
    final flow = 'coach_mark:$id';
    if (service != null && service.isFlowSeen(flow, version: version)) {
      return null;
    }
    return show(
      context,
      target: target,
      message: message,
      placement: placement,
      color: color,
      duration: duration,
      onDismissed: () {
        service?.markFlowSeen(flow, version: version);
        onDismissed?.call();
      },
    );
  }
}

/// Lets the caller close a [CoachMark] before the player does.
class CoachMarkHandle {
  CoachMarkHandle._();

  VoidCallback? _release;

  /// Closes the hint now. Safe to call more than once or after it already
  /// closed.
  void dismiss() => _release?.call();
}

class _CoachMarkOverlay extends StatefulWidget {
  const _CoachMarkOverlay({
    required this.target,
    required this.message,
    required this.placement,
    required this.color,
    required this.duration,
    required this.reducedMotion,
    required this.onDismiss,
    required this.onTornDown,
  });

  final GlobalKey target;
  final String message;
  final CoachMarkPlacement placement;
  final Color color;
  final Duration? duration;
  final bool reducedMotion;
  final VoidCallback onDismiss;

  /// The Overlay went away without the hint being dismissed: release the
  /// entry (after the current frame, since removing during teardown asserts).
  final VoidCallback onTornDown;

  @override
  State<_CoachMarkOverlay> createState() => _CoachMarkOverlayState();
}

class _CoachMarkOverlayState extends State<_CoachMarkOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: widget.reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 180),
  );
  Rect? _targetRect;
  bool _closing = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fade.forward();
    final d = widget.duration;
    if (d != null) {
      _timer = Timer(d, _dismiss);
    }
    SchedulerBinding.instance.addPostFrameCallback(_track);
  }

  // Re-read the target's position after every frame that happens anyway (a
  // scroll, a rebuild, a rotation). It never asks for extra frames, so an idle
  // hint costs nothing.
  void _track(Duration _) {
    if (!mounted || _closing) return;
    final ctx = widget.target.currentContext;
    final box = ctx?.findRenderObject();
    if (ctx == null || box is! RenderBox || !box.attached || !box.hasSize) {
      _dismiss();
      return;
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (rect != _targetRect) setState(() => _targetRect = rect);
    SchedulerBinding.instance.addPostFrameCallback(_track);
  }

  Future<void> _dismiss() async {
    if (_closing || !mounted) return;
    _closing = true;
    await _fade.reverse();
    if (mounted) widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fade.dispose();
    widget.onTornDown();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rect = _targetRect;
    if (rect == null ||
        !(Offset.zero & MediaQuery.of(context).size).overlaps(rect)) {
      return const SizedBox.shrink();
    }
    final media = MediaQuery.of(context);
    final screen = media.size;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const margin = NeonTheme.s8;
    const gap = 6.0;
    const maxWidth = 260.0;
    final width = (screen.width - 2 * margin).clamp(0.0, maxWidth).toDouble();

    final roomAbove = rect.top - media.padding.top;
    final roomBelow = screen.height - media.padding.bottom - rect.bottom;
    final above = switch (widget.placement) {
      CoachMarkPlacement.above => true,
      CoachMarkPlacement.below => false,
      CoachMarkPlacement.auto => roomAbove >= roomBelow,
    };

    // Bubble sits horizontally centred on the target, kept inside the screen.
    var left = rect.center.dx - width / 2;
    left = left.clamp(
      margin,
      (screen.width - width - margin).clamp(margin, screen.width),
    );
    // Where the arrow points, as a fraction of the bubble (clamped by the
    // painter). Mirrored for RTL because `nubAlign` is reading-relative.
    final physical = ((rect.center.dx - left) / width).clamp(0.0, 1.0);
    final nubAlign = rtl ? 1 - physical : physical;

    final bubble = Positioned(
      left: left,
      width: width,
      top: above ? null : rect.bottom + gap,
      bottom: above ? screen.height - rect.top + gap : null,
      child: FadeTransition(
        opacity: _fade,
        child: Semantics(
          liveRegion: true,
          container: true,
          label: widget.message,
          onTap: _dismiss,
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismiss,
              // An Overlay entry has no Material above it, so without this the
              // text falls back to the framework's yellow double-underline style.
              child: Material(
                type: MaterialType.transparency,
                child: TooltipBubble.text(
                  widget.message,
                  color: widget.color,
                  direction: above
                      ? TooltipPointerDirection.down
                      : TooltipPointerDirection.up,
                  nubAlign: nubAlign,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Positioned.fill(
      child: Stack(
        children: [
          // Translucent: a touch anywhere closes the hint AND still reaches
          // whatever is underneath, so the hint never gets in the way.
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) => _dismiss(),
            ),
          ),
          bubble,
        ],
      ),
    );
  }
}
