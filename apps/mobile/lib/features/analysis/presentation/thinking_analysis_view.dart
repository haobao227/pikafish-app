import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'move_line_tile.dart';

class ThinkingAnalysisView extends StatelessWidget {
  const ThinkingAnalysisView({
    super.key,
    required this.state,
    this.hideScore = false,
    this.hideThinkingDetails = false,
    this.maxThinkingMoveCount = 8,
  });

  final AnalysisState state;
  final bool hideScore;
  final bool hideThinkingDetails;
  final int maxThinkingMoveCount;

  @override
  Widget build(BuildContext context) {
    final lineHeight = hideThinkingDetails ? 34.0 : 74.0;
    final listHeight = math.min(230.0, state.lines.length * lineHeight);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (state.lines.isEmpty)
          const _EmptyAnalysis()
        else
          SizedBox(
            height: listHeight,
            child: ListView.builder(
              key: const ValueKey('analysis_move_list'),
              itemCount: state.lines.length,
              itemBuilder: (context, index) {
                return MoveLineTile(
                  index: index,
                  line: state.lines[index],
                  elapsedMs: state.elapsedMs,
                  nps: state.nps,
                  hideScore: hideScore,
                  hideThinkingDetails: hideThinkingDetails,
                  maxMoveCount: maxThinkingMoveCount,
                );
              },
            ),
          ),
      ],
    );
  }
}

class _EmptyAnalysis extends StatelessWidget {
  const _EmptyAnalysis();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Text(
            '\u6682\u65e0\u5206\u6790',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
