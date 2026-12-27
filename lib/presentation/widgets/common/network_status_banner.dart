import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';

/// Thin banner pinned to the top of the screen, shown while [connected] is
/// false (e.g. so a silent cloud-save failure isn't a confusing "why didn't
/// my progress save?" moment).
///
/// Pure presentation: it takes network state from the caller — either a
/// plain [connected] bool (caller flips it, same "caller owns the state"
/// convention as [LoadingOverlay]) or, via [NetworkStatusBanner.stream], a
/// `Stream<bool>` — and never reaches for a connectivity package itself, so
/// the kit gains no new dependency and the app decides its own signal
/// source.
///
/// Uses implicit animations ([AnimatedSize]/[AnimatedOpacity]) when motion is
/// enabled and renders statically for reduced motion or a zero [duration].
class NetworkStatusBanner extends StatelessWidget {
  const NetworkStatusBanner({
    super.key,
    required this.connected,
    this.offlineMessage = 'No internet connection',
    this.duration = const Duration(milliseconds: 250),
    this.color,
  });

  final bool connected;
  final String offlineMessage;
  final Duration duration;

  /// Banner background color. Defaults to [NeonTheme.red] (ENH-49).
  final Color? color;

  /// Same widget, driven by a `Stream<bool>` instead of a plain bool.
  static Widget stream({
    Key? key,
    required Stream<bool> connected,
    bool initialConnected = true,
    String offlineMessage = 'No internet connection',
    Duration duration = const Duration(milliseconds: 250),
    Color? color,
  }) {
    return StreamBuilder<bool>(
      initialData: initialConnected,
      stream: connected,
      builder: (context, snapshot) => NetworkStatusBanner(
        key: key,
        connected: snapshot.data ?? initialConnected,
        offlineMessage: offlineMessage,
        duration: duration,
        color: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final show = !connected;
    final banner = !show
        ? const SizedBox(width: double.infinity)
        : Semantics(
            liveRegion: true,
            label: offlineMessage,
            excludeSemantics: true,
            child: Container(
              width: double.infinity,
              color: color ?? NeonTheme.red,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: NeonTheme.s8,
                    horizontal: NeonTheme.s16,
                  ),
                  child: Text(
                    offlineMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          );
    // AnimatedSize with zero duration can dirty itself during layout.
    if (NeonTheme.reducedMotion(context) || duration == Duration.zero) {
      return banner;
    }
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        duration: duration,
        curve: Curves.easeOut,
        opacity: show ? 1 : 0,
        child: banner,
      ),
    );
  }
}
