import 'package:flutter/material.dart';

import '../../../core/neon_theme.dart';
import 'paginated_dots_indicator.dart';

/// A horizontal, labeled progress track for a wizard or checkout: each step is
/// complete, current, or still to come. Unlike [PaginatedDotsIndicator], it
/// says what each step means, not just which page is open.
///
/// [steps] contains 2–7 short labels. [currentIndex] is 0-based: steps before
/// it are complete, the step at it is current, and later ones are upcoming.
/// Set [currentIndex] to `steps.length` when all steps are done. The layout is
/// deliberately horizontal; long labels are truncated to one line. In RTL the
/// first step appears on the right. Transitions are immediate (there is no
/// moving animation).
///
/// Screen readers hear each step's label, position, and state as one item.
/// The constructor throws [ArgumentError] for fewer than 2 or more than 7
/// labels, a blank label, duplicate labels, or a [currentIndex] outside
/// `0..steps.length`.
class StepProgressIndicator extends StatelessWidget {
  StepProgressIndicator({
    super.key,
    required this.steps,
    required this.currentIndex,
    this.activeColor,
  }) {
    if (steps.length < 2 || steps.length > 7) {
      throw ArgumentError.value(
        steps.length,
        'steps.length',
        'must be between 2 and 7',
      );
    }
    if (currentIndex < 0 || currentIndex > steps.length) {
      throw ArgumentError.value(
        currentIndex,
        'currentIndex',
        'must be in 0..${steps.length}',
      );
    }
    final seen = <String>{};
    for (final step in steps) {
      if (step.trim().isEmpty) {
        throw ArgumentError.value(step, 'steps', 'labels must not be blank');
      }
      if (!seen.add(step)) {
        throw ArgumentError.value(step, 'steps', 'labels must be unique');
      }
    }
  }

  final List<String> steps;
  final int currentIndex;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final active = activeColor ?? NeonTheme.purple;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: _Step(
              state: i < currentIndex
                  ? _StepState.done
                  : i == currentIndex
                  ? _StepState.current
                  : _StepState.upcoming,
              label: steps[i],
              number: i + 1,
              total: steps.length,
              activeColor: active,
            ),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 15),
                child: Container(
                  height: 3,
                  color: i < currentIndex ? active : NeonTheme.cardAlt,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

enum _StepState { done, current, upcoming }

class _Step extends StatelessWidget {
  const _Step({
    required this.state,
    required this.label,
    required this.number,
    required this.total,
    required this.activeColor,
  });

  final _StepState state;
  final String label;
  final int number;
  final int total;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final isDone = state == _StepState.done;
    final isCurrent = state == _StepState.current;
    final color = isDone || isCurrent ? activeColor : NeonTheme.muted;
    final spoken = state == _StepState.done
        ? 'completed'
        : state == _StepState.current
        ? 'current'
        : 'upcoming';
    return Semantics(
      container: true,
      label: '$label, step $number of $total, $spoken',
      selected: isCurrent,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isDone || isCurrent ? color : NeonTheme.cardAlt,
                shape: BoxShape.circle,
                border: isCurrent ? Border.all(color: color, width: 2) : null,
              ),
              child: Icon(
                isDone ? Icons.check_rounded : null,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
