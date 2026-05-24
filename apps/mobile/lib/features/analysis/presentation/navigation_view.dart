import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import '../domain/move_line.dart';
import 'analysis_view_common.dart';

class NavigationView extends StatelessWidget {
  const NavigationView({super.key, required this.state});

  final AnalysisState state;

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
                    '${_scoreLabel(bestLine)}  \u6df1 ${bestLine.depth}',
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

String _scoreLabel(MoveLine line) {
  if (line.mate case final mate?) {
    final sign = mate > 0 ? '+' : '';
    return 'Mate $sign$mate';
  }
  if (line.scoreCp case final scoreCp?) {
    return formatScoreCp(scoreCp);
  }
  return '--';
}
