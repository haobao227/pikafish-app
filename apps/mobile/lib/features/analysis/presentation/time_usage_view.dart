import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class TimeUsageView extends StatelessWidget {
  const TimeUsageView({super.key, required this.state});

  final AnalysisState state;

  @override
  Widget build(BuildContext context) {
    return AnalysisSection(
      title: '\u7528\u65f6\u7edf\u8ba1',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _StatPill(
            label: '\u6df1\u5ea6',
            value: formatNullableInt(state.depth),
          ),
          _StatPill(
            label: '\u8017\u65f6',
            value: formatSeconds(state.elapsedMs),
          ),
          _StatPill(label: 'NPS', value: formatNullableInt(state.nps)),
          _StatPill(
            label: '\u8282\u70b9',
            value: formatNullableInt(state.nodes),
          ),
          _StatPill(
            label: '\u5019\u9009',
            value: '${state.lines.length}/${state.multipv}',
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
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
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
