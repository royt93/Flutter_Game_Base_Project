import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import 'common_button.dart';
import 'paginated_dots_indicator.dart';

/// A short swipeable intro: 1 to 6 pages the app supplies, page dots, and
/// Skip / Next / Done buttons.
///
/// The kit holds no page content: each entry of [pages] is any widget. [onFinished]
/// fires once when the player taps Done on the last page, and [onSkipped] fires
/// when they tap Skip (hidden on the last page); if [onSkipped] is null, Skip
/// calls [onFinished]. Neither callback is called twice for the same
/// carousel, even on a double tap. The carousel never reads storage: to show it
/// only once, have the app check and record "seen" itself, for example with
/// `OnboardingCoordinatorService.isFlowSeen` before building it and
/// `markFlowSeen` inside [onFinished].
///
/// Parallax: each page's content drifts slower than the swipe while it slides
/// (a depth effect). [parallax] sets how strongly (0 = none, default 0.35,
/// at most 1); an optional [background] is drawn behind the pages and moves
/// even slower, at [backgroundParallax] times the swipe. Parallax is skipped
/// when reduced motion is on, so those players see plain sliding pages.
///
/// Swiping follows the reading direction, so in a right-to-left layout the next
/// page is to the left. With reduced motion on, pages change without sliding.
/// A screen reader hears "Page N of M" and the buttons are labelled; each page
/// scrolls when its content is taller than the screen (large text).
///
/// The constructor throws [ArgumentError] for fewer than 1 or more than 6 pages
/// or an [initialPage] outside the list. Button text comes from [skipLabel],
/// [nextLabel] and [doneLabel] so the app can translate them.
class OnboardingCarousel extends StatefulWidget {
  OnboardingCarousel({
    super.key,
    required this.pages,
    required this.onFinished,
    this.onSkipped,
    this.initialPage = 0,
    this.skipLabel = 'Skip',
    this.nextLabel = 'Next',
    this.doneLabel = 'Done',
    this.pageLabelBuilder,
    this.onPageChanged,
    this.parallax = 0.35,
    this.background,
    this.backgroundParallax = 0.15,
  }) {
    if (pages.isEmpty || pages.length > 6) {
      throw ArgumentError.value(
        pages.length,
        'pages.length',
        'OnboardingCarousel supports 1-6 pages',
      );
    }
    if (initialPage < 0 || initialPage >= pages.length) {
      throw ArgumentError.value(
        initialPage,
        'initialPage',
        'must be within 0..${pages.length - 1}',
      );
    }
    for (final entry in {
      'parallax': parallax,
      'backgroundParallax': backgroundParallax,
    }.entries) {
      if (!entry.value.isFinite || entry.value < 0 || entry.value > 1) {
        throw ArgumentError.value(entry.value, entry.key, 'must be in 0..1');
      }
    }
  }

  final List<Widget> pages;
  final VoidCallback onFinished;
  final VoidCallback? onSkipped;
  final ValueChanged<int>? onPageChanged;
  final int initialPage;
  final String skipLabel;
  final String nextLabel;
  final String doneLabel;

  /// How much the page content lags behind the swipe, 0..1.
  final double parallax;

  /// Drawn behind the pages and moved at [backgroundParallax] of the swipe.
  final Widget? background;
  final double backgroundParallax;

  /// Builds the "Page N of M" text a screen reader hears; defaults to English.
  final String Function(int page, int total)? pageLabelBuilder;

  @override
  State<OnboardingCarousel> createState() => _OnboardingCarouselState();
}

class _OnboardingCarouselState extends State<OnboardingCarousel> {
  late final PageController _controller = PageController(
    initialPage: widget.initialPage,
  );
  late int _page = widget.initialPage;
  bool _closed = false;

  bool get _last => _page == widget.pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close(VoidCallback callback) {
    if (_closed) return;
    _closed = true;
    callback();
  }

  void _next() {
    if (_closed) return;
    if (_last) {
      _close(widget.onFinished);
      return;
    }
    final target = _page + 1;
    if (NeonTheme.reducedMotion(context)) {
      _controller.jumpToPage(target);
    } else {
      _controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// Horizontal offset in logical pixels. For page [index] it is how far that
  /// page is from the centre times [factor] of the page width, pointing the way
  /// the page is travelling (reading direction aware); for the background
  /// ([index] null) it is the whole scroll position times [factor], negated so
  /// it trails the swipe. Zero when reduced motion is on or the controller has
  /// no size yet.
  double _shift(BuildContext context, double factor, int? index) {
    if (factor == 0 || NeonTheme.reducedMotion(context)) return 0;
    if (!_controller.hasClients ||
        !_controller.position.haveDimensions ||
        _controller.position.viewportDimension == 0) {
      return 0;
    }
    final width = _controller.position.viewportDimension;
    final position = _controller.page ?? widget.initialPage.toDouble();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    if (index == null) {
      return sign * (position * width * factor);
    }
    return sign * ((position - index) * width * factor);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.pages.length;
    final pageLabel =
        widget.pageLabelBuilder?.call(_page, total) ??
        'Page ${_page + 1} of $total';
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              if (widget.background != null)
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => Transform.translate(
                      key: const ValueKey('onboardingBackground'),
                      offset: Offset(
                        _shift(context, widget.backgroundParallax, null),
                        0,
                      ),
                      child: child,
                    ),
                    child: widget.background,
                  ),
                ),
              PageView(
                controller: _controller,
                onPageChanged: (i) {
                  setState(() => _page = i);
                  widget.onPageChanged?.call(i);
                },
                children: [
                  for (var i = 0; i < widget.pages.length; i++)
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(_shift(context, widget.parallax, i), 0),
                        child: child,
                      ),
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: Center(child: widget.pages[i]),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: NeonTheme.s16),
          child: PaginatedDotsIndicator(
            count: total,
            currentIndex: _page,
            semanticLabel: pageLabel,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            NeonTheme.s16,
            0,
            NeonTheme.s16,
            NeonTheme.s16,
          ),
          child: Row(
            children: [
              Expanded(
                child: _last
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          key: const ValueKey('onboardingSkip'),
                          onPressed: () =>
                              _close(widget.onSkipped ?? widget.onFinished),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          child: Text(
                            widget.skipLabel,
                            style: TextStyle(
                              color: NeonTheme.inkSoft,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
              ),
              CommonButton(
                key: const ValueKey('onboardingNext'),
                label: _last ? widget.doneLabel : widget.nextLabel,
                onTap: _next,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
