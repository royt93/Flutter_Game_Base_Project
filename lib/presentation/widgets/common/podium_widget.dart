import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/neon_theme.dart';
import 'avatar_frame.dart';
import 'leaderboard_list.dart';

/// A top-3 podium: three columns of different heights, rank 1 in the middle
/// (the classic 2-1-3 order), each with an avatar, name and score. Reuses
/// [LeaderboardEntry] so the same data feeds [LeaderboardList] below it.
///
/// Only the first three [entries] are shown, in the order given; this widget
/// never sorts or re-ranks them. The first entry stands on the first-place
/// block, the second on the left, the third on the right (mirrored in RTL).
/// Fewer than three entries leave the remaining blocks empty (a dash instead
/// of a name), never an error. Equal scores keep the input order.
///
/// On first build the blocks rise from the ground and rank 1 gives a little
/// bounce with a golden glow. Reduced motion shows the finished podium at once
/// with no bounce. Long names truncate to one line. Screen readers hear one
/// item per filled place in rank order (1, 2, 3), not in the visual 2-1-3
/// order, as "Rank 1, Mia, 900".
class PodiumWidget extends StatefulWidget {
  const PodiumWidget({super.key, required this.entries});

  /// Candidates, best first. Only the first three are shown.
  final List<LeaderboardEntry> entries;

  @override
  State<PodiumWidget> createState() => _PodiumWidgetState();
}

class _PodiumWidgetState extends State<PodiumWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (NeonTheme.reducedMotion(context)) {
      _rise.value = 1;
    } else {
      _rise.forward();
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = widget.entries;
    LeaderboardEntry? at(int i) => i < top.length ? top[i] : null;
    // Visual order left to right: 2nd, 1st, 3rd.
    return AnimatedBuilder(
      animation: _rise,
      builder: (context, _) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: _Place(place: 2, entry: at(1), t: _rise.value),
          ),
          const SizedBox(width: NeonTheme.s8),
          Expanded(
            child: _Place(place: 1, entry: at(0), t: _rise.value),
          ),
          const SizedBox(width: NeonTheme.s8),
          Expanded(
            child: _Place(place: 3, entry: at(2), t: _rise.value),
          ),
        ],
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({required this.place, required this.entry, required this.t});

  final int place;
  final LeaderboardEntry? entry;
  final double t;

  static const _blockHeights = {1: 96.0, 2: 72.0, 3: 56.0};

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final isFirst = place == 1;
    final color = switch (place) {
      1 => NeonTheme.gold,
      2 => NeonTheme.cyan,
      _ => NeonTheme.orange,
    };
    // Blocks rise first; the winner's bounce and glow come after.
    final rise = Curves.easeOutCubic.transform((t / 0.7).clamp(0.0, 1.0));
    final pop = isFirst && t > 0.7
        ? math.sin(((t - 0.7) / 0.3).clamp(0.0, 1.0) * math.pi) * 8
        : 0.0;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.translate(
          offset: Offset(0, -pop),
          child: e?.avatar == null
              ? SizedBox(height: isFirst ? 56 : 44, width: isFirst ? 56 : 44)
              : AvatarFrame(
                  size: isFirst ? 56 : 44,
                  ringWidth: 2,
                  color: color,
                  child: e!.avatar!,
                ),
        ),
        const SizedBox(height: 4),
        Text(
          e?.name ?? '-',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: NeonTheme.ink,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          e?.score ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: NeonTheme.inkSoft, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Container(
          height: _blockHeights[place]! * rise,
          alignment: Alignment.topCenter,
          decoration: BoxDecoration(
            color: e == null ? NeonTheme.cardAlt : color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            boxShadow: isFirst && e != null && t >= 1
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.6),
                      blurRadius: 16,
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.only(top: 6),
          child: rise > 0.5
              ? Text(
                  '$place',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : null,
        ),
      ],
    );
    if (e == null) return ExcludeSemantics(child: content);
    return Semantics(
      container: true,
      label: 'Rank $place, ${e.name}, ${e.score}',
      sortKey: OrdinalSortKey(place.toDouble()),
      child: ExcludeSemantics(child: content),
    );
  }
}
