import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';

/// Small candy-styled toast banner + a static [ToastBanner.show] helper.
///
/// This repo's Dialog pattern convention (see `neon_dialog.dart` /
/// CLAUDE.md) is that `Get.dialog`/`showDialog`/a `Scaffold`'s
/// `ScaffoldMessenger` are unreliable once a Flame `GameWidget` is on
/// screen — routes/snackbars can no-op over it. So this toast is inserted
/// directly as an [OverlayEntry] via `Overlay.of(context)`, which sits
/// above whatever is on screen (game or normal route) and self-removes
/// after [duration]. No `Scaffold`/`ScaffoldMessenger` dependency at all.
class ToastBanner extends StatelessWidget {
  const ToastBanner({super.key, required this.message, this.color});

  final String message;

  /// Defaults to [NeonTheme.purple] — nullable because a `NeonTheme` color
  /// field is no longer a compile-time constant.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? NeonTheme.purple;
    // ENH-37: liveRegion so a screen reader announces the toast the moment
    // it appears, without the user needing to manually move focus to it —
    // the whole point of a toast is a message nobody explicitly navigated
    // to. `message` itself is already the ideal label; no separate
    // semanticLabel override needed for a widget whose only content IS
    // that string.
    return Semantics(
      liveRegion: true,
      label: message,
      // The child Text's own automatic semantics label would otherwise
      // merge with (duplicate) the explicit label above.
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: NeonTheme.s24),
          padding: const EdgeInsets.symmetric(
            horizontal: NeonTheme.s16,
            vertical: NeonTheme.s16,
          ),
          decoration: BoxDecoration(
            color: NeonTheme.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color, width: 3),
            boxShadow: [
              ...NeonTheme.glow(color, blur: 16, spread: 1),
              ...NeonTheme.drop(y: 4, blur: 12),
            ],
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: NeonTheme.ink,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  /// Inserts a self-removing toast at the top of [context]'s [Overlay].
  /// Slides + fades in from the top, holds for [duration], then removes
  /// itself. Without [queue] there is no ambient state: every call shows its
  /// toast at once, so calls made close together stack on the same spot.
  ///
  /// With [queue] set, toasts shown on the same [Overlay] appear one after
  /// another: a toast that arrives while another is visible waits until it has
  /// slid out. At most [maxQueued] toasts wait; when more arrive, the oldest
  /// waiting one is dropped. With [dedupe] also set, a message equal to the
  /// one on screen or to one already waiting is ignored. [dedupe] and
  /// [maxQueued] do nothing without [queue]. If the Overlay goes away the
  /// waiting toasts are discarded.
  ///
  /// Throws [ArgumentError] when [maxQueued] is below 1.
  static void show(
    BuildContext context, {
    required String message,
    Color? color,
    Duration duration = const Duration(seconds: 2),
    bool queue = false,
    bool dedupe = false,
    int maxQueued = 5,
  }) {
    if (maxQueued < 1) {
      throw ArgumentError.value(maxQueued, 'maxQueued', 'must be >= 1');
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    final request = _ToastRequest(
      message: message,
      color: color ?? NeonTheme.purple,
      duration: duration,
      reducedMotion: NeonTheme.reducedMotion(context),
    );
    if (!queue) {
      _insert(overlay, request);
      return;
    }
    (_queues[overlay] ??= _ToastQueue(
      overlay,
    )).add(request, dedupe: dedupe, maxQueued: maxQueued);
  }

  static final Expando<_ToastQueue> _queues = Expando<_ToastQueue>(
    'ToastBanner queues',
  );

  static void _insert(
    OverlayState overlay,
    _ToastRequest request, {
    VoidCallback? onReleased,
  }) {
    late OverlayEntry entry;
    var released = false;
    // Once only: OverlayEntry.remove() and dispose() each assert against a
    // second call. remove() is called unconditionally (not guarded by
    // entry.mounted): when the Overlay itself was torn down it returns early,
    // and dispose() requires the entry to have been removed first.
    void release() {
      if (released) return;
      released = true;
      entry.remove();
      entry.dispose();
      onReleased?.call();
    }

    entry = OverlayEntry(
      builder: (context) => _ToastBannerOverlay(
        message: request.message,
        color: request.color,
        duration: request.duration,
        reducedMotion: request.reducedMotion,
        onDismissed: release,
        onDisposed: () => scheduleMicrotask(release),
      ),
    );
    overlay.insert(entry);
  }
}

class _ToastRequest {
  const _ToastRequest({
    required this.message,
    required this.color,
    required this.duration,
    required this.reducedMotion,
  });

  final String message;
  final Color color;
  final Duration duration;
  final bool reducedMotion;
}

/// Toasts waiting their turn on one [Overlay], plus the one now showing.
class _ToastQueue {
  _ToastQueue(this.overlay);

  final OverlayState overlay;
  final List<_ToastRequest> _waiting = [];
  _ToastRequest? _showing;

  void add(_ToastRequest r, {required bool dedupe, required int maxQueued}) {
    if (dedupe &&
        (_showing?.message == r.message ||
            _waiting.any((w) => w.message == r.message))) {
      return;
    }
    if (_showing == null) {
      _start(r);
      return;
    }
    _waiting.add(r);
    while (_waiting.length > maxQueued) {
      _waiting.removeAt(0);
    }
  }

  void _start(_ToastRequest r) {
    _showing = r;
    ToastBanner._insert(overlay, r, onReleased: _next);
  }

  void _next() {
    _showing = null;
    if (!overlay.mounted) {
      _waiting.clear();
      return;
    }
    if (_waiting.isNotEmpty) _start(_waiting.removeAt(0));
  }
}

class _ToastBannerOverlay extends StatefulWidget {
  const _ToastBannerOverlay({
    required this.message,
    required this.color,
    required this.duration,
    required this.reducedMotion,
    required this.onDismissed,
    required this.onDisposed,
  });

  final String message;
  final Color color;
  final Duration duration;
  final bool reducedMotion;
  final VoidCallback onDismissed;

  /// Called when this widget is torn down WITHOUT having been dismissed (the
  /// whole Overlay went away while the toast was visible), so the owner can
  /// still release the OverlayEntry.
  final VoidCallback onDisposed;

  @override
  State<_ToastBannerOverlay> createState() => _ToastBannerOverlayState();
}

class _ToastBannerOverlayState extends State<_ToastBannerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _slide;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      reverseDuration: widget.reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeIn,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.3),
      end: Offset.zero,
    ).animate(_curve);
    _controller.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted) return;
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _curve.dispose();
    _controller.dispose();
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    top: MediaQuery.of(context).padding.top + NeonTheme.s16,
    left: 0,
    right: 0,
    child: FadeTransition(
      opacity: _controller,
      child: SlideTransition(
        position: _slide,
        child: ToastBanner(message: widget.message, color: widget.color),
      ),
    ),
  );
}
