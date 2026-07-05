import 'package:flutter/material.dart';

import '../domain/analysis_score.dart';
import '../domain/analysis_state.dart';
import '../domain/move_line.dart';
import 'analysis_view_common.dart';

class NavigationView extends StatelessWidget {
  const NavigationView({
    super.key,
    required this.state,
    this.scorePerspective = AnalysisScorePerspective.red,
  });

  final AnalysisState state;
  final AnalysisScorePerspective scorePerspective;

  @override
  Widget build(BuildContext context) {
    final bestLine = _bestLine(state.lines);
    final pv = _principalVariation(bestLine);

    return AnalysisSection(
      title: '\u6700\u4f73\u7ebf\u8def',
      child: pv.isEmpty
          ? const MutedText('\u6682\u65e0\u53ef\u5bfc\u822a\u7684\u7ebf\u8def')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (bestLine != null)
                  Text(
                    '${_scoreLabel(bestLine, scorePerspective)}  \u6df1 ${bestLine.depth}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(pv, style: Theme.of(context).textTheme.bodyLarge),
              ],
            ),
    );
  }
}

MoveLine? _bestLine(List<MoveLine> lines) {
  for (final line in lines) {
    if (line.multipv == 1) {
      return line;
    }
  }
  return lines.isEmpty ? null : lines.first;
}

String _principalVariation(MoveLine? line) {
  if (line == null) {
    return '';
  }
  if (line.pvCn.isNotEmpty) {
    return line.pvCn.join('  ');
  }
  return line.pv.join('  ');
}

String _scoreLabel(MoveLine line, AnalysisScorePerspective scorePerspective) {
  return formatAnalysisScore(
    scoreCp: line.scoreCp,
    mate: line.mate,
    perspective: scorePerspective,
  );
}
