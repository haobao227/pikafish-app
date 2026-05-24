import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class ScoreTrendView extends StatelessWidget {
  const ScoreTrendView({super.key, required this.state});

  final AnalysisState state;

  @override
  Widget build(BuildContext context) {
    final points = state.scoreHistory;
    final visiblePoints = points.length <= 12
        ? points
        : points.sublist(points.length - 12);

    return AnalysisSection(
      title: '\u5206\u6570\u8d8b\u52bf',
      child: points.isEmpty
          ? const MutedText('\u6682\u65e0\u5206\u6570\u8d8b\u52bf')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final point in visiblePoints)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _TrendPointRow(point: point),
                  ),
              ],
            ),
    );
  }
}

class _TrendPointRow extends StatelessWidget {
  const _TrendPointRow({required this.point});

  final ScoreHistoryPoint point;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = _scoreLabel(point);

    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            score,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: LinearProgressIndicator(
            value: _trendValue(point.scoreCp),
            minHeight: 8,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '\u6df1 ${point.depth}  ${formatSeconds(point.elapsedMs)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

double _trendValue(int scoreCp) {
  final clamped = scoreCp.clamp(-300, 300);
  return (clamped + 300) / 600;
}

String _scoreLabel(ScoreHistoryPoint point) {
  if (point.mate case final mate?) {
    final sign = mate > 0 ? '+' : '';
    return 'Mate $sign$mate';
  }
  return formatScoreCp(point.scoreCp);
}
