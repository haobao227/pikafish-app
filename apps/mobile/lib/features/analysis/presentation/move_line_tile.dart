import 'package:flutter/material.dart';

import '../domain/move_line.dart';
import 'analysis_view_common.dart';

class MoveLineTile extends StatelessWidget {
  const MoveLineTile({
    super.key,
    required this.index,
    required this.line,
    this.elapsedMs,
    this.nps,
    this.hideScore = false,
    this.hideThinkingDetails = false,
    this.maxMoveCount = 8,
  });

  final int index;
  final MoveLine line;
  final int? elapsedMs;
  final int? nps;
  final bool hideScore;
  final bool hideThinkingDetails;
  final int maxMoveCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moves = _moveItems(line, maxMoveCount);

    return Container(
      key: ValueKey('analysis_log_line_$index'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _summaryLabel(
              line,
              elapsedMs: elapsedMs,
              nps: nps,
              hideScore: hideScore,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: analysisScoreColor(scoreCp: line.scoreCp, mate: line.mate),
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          if (!hideThinkingDetails) ...[
            const SizedBox(height: 5),
            GridView.builder(
              key: ValueKey('analysis_move_grid_$index'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisExtent: 19,
                crossAxisSpacing: 8,
                mainAxisSpacing: 1,
              ),
              itemCount: moves.length,
              itemBuilder: (context, moveIndex) {
                return Text(
                  moves[moveIndex],
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.black,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.05,
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  static String _summaryLabel(
    MoveLine line, {
    int? elapsedMs,
    int? nps,
    bool hideScore = false,
  }) {
    final scorePart = hideScore ? '' : '\u5206\u6570: ${_scoreLabel(line)}  ';
    return '\u6df1\u5ea6: ${line.depth}  '
        '$scorePart'
        '${formatSecondsCn(elapsedMs)}  '
        'nps: ${formatNps(nps)}';
  }

  static String _scoreLabel(MoveLine line) {
    if (line.mate case final mate?) {
      final sign = mate > 0 ? '+' : '';
      return 'Mate $sign$mate';
    }
    if (line.scoreCp case final scoreCp?) {
      return formatScoreCp(scoreCp);
    }
    return '--';
  }

  static List<String> _moveItems(MoveLine line, int maxMoveCount) {
    final moves = line.pvCn.isNotEmpty ? line.pvCn : line.pv;
    if (moves.isEmpty) {
      return const ['\u6682\u65e0\u62db\u6cd5'];
    }
    return moves.take(maxMoveCount.clamp(1, 16)).toList(growable: false);
  }
}
