import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class AnalysisStatusBar extends StatelessWidget {
  const AnalysisStatusBar({super.key, required this.state});

  final AnalysisState state;

  @override
  Widget build(BuildContext context) {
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
