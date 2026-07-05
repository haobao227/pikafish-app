import 'package:flutter/material.dart';

import '../domain/analysis_score.dart';
import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class AnalysisStatusBar extends StatelessWidget {
  const AnalysisStatusBar({
    super.key,
    required this.state,
    this.compact = false,
    this.hideScore = false,
    this.scorePerspective = AnalysisScorePerspective.red,
  });

  final AnalysisState state;
  final bool compact;
  final bool hideScore;
  final AnalysisScorePerspective scorePerspective;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      final metricColor = _scoreColor(state, scorePerspective);

      return SizedBox(
        height: 24,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _InlineMetric(
                label: '\u6df1\u5ea6',
                value: _formatInt(state.depth),
                valueColor: metricColor,
              ),
              if (!hideScore)
                _InlineMetric(
                  label: '\u5206\u6570',
                  value: _scoreLabel(state, scorePerspective),
                  valueColor: metricColor,
                ),
              _InlineMetric(
                label: '\u8017\u65f6',
                value: formatSecondsCn(state.elapsedMs),
                valueColor: metricColor,
                isLast: true,
              ),
            ],
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _MetricTile(label: '\u6df1\u5ea6', value: _formatInt(state.depth)),
        _MetricTile(
          label: '\u8017\u65f6',
          value: formatSeconds(state.elapsedMs),
        ),
        _MetricTile(label: 'NPS', value: _formatInt(state.nps)),
        _MetricTile(
          label: '\u5019\u9009',
          value: '${state.lines.length}/${state.multipv}',
        ),
        _MetricTile(
          label: '\u72b6\u6001',
          value: _connectionLabel(state.connection),
        ),
      ],
    );
  }

  static String _formatInt(int? value) => value == null ? '--' : '$value';

  static String _scoreLabel(
    AnalysisState state,
    AnalysisScorePerspective perspective,
  ) {
    if (state.terminalScoreCp case final terminalScoreCp?) {
      return formatAnalysisScore(
        scoreCp: terminalScoreCp,
        perspective: perspective,
      );
    }
    if (state.lines.isEmpty) {
      return '--';
    }
    final bestLine = state.lines.first;
    return formatAnalysisScore(
      scoreCp: bestLine.scoreCp,
      mate: bestLine.mate,
      perspective: perspective,
    );
  }

  static Color _scoreColor(
    AnalysisState state,
    AnalysisScorePerspective perspective,
  ) {
    if (state.terminalScoreCp case final terminalScoreCp?) {
      return analysisScoreColor(
        scoreCp: terminalScoreCp,
        perspective: perspective,
      );
    }
    if (state.lines.isEmpty) {
      return analysisMetricBlue;
    }
    final bestLine = state.lines.first;
    return analysisScoreColor(
      scoreCp: bestLine.scoreCp,
      mate: bestLine.mate,
      perspective: perspective,
    );
  }

  static String _connectionLabel(AnalysisConnectionState connection) {
    return switch (connection) {
      AnalysisConnectionState.disconnected => '\u672a\u8fde\u63a5',
      AnalysisConnectionState.connecting => '\u8fde\u63a5\u4e2d',
      AnalysisConnectionState.ready => '\u5c31\u7eea',
      AnalysisConnectionState.queued => '\u6392\u961f\u4e2d',
      AnalysisConnectionState.analyzing => '\u5206\u6790\u4e2d',
      AnalysisConnectionState.error => '\u9519\u8bef',
    };
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.label,
    required this.value,
    this.valueColor = analysisMetricBlue,
    this.isLast = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(right: isLast ? 0 : 14),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: '),
            TextSpan(
              text: value,
              style: TextStyle(color: valueColor, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurface,
          height: 1.05,
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 76),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
