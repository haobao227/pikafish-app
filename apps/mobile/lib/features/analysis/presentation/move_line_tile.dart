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
  });

  final int index;
  final MoveLine line;
  final int? elapsedMs;
  final int? nps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moves = _moveItems(line);

    return Container(
      key: ValueKey('analysis_log_line_$index'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _summaryLabel(line, elapsedMs: elapsedMs, nps: nps),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: const Color(0xFF0611A8),
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 4),
          GridView.builder(
            key: ValueKey('analysis_move_grid_$index'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent: 20,
              crossAxisSpacing: 10,
              mainAxisSpacing: 0,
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
                  height: 1.15,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static String _summaryLabel(MoveLine line, {int? elapsedMs, int? nps}) {
    return '\u6df1\u5ea6: ${line.depth}  '
        '\u5206\u6570: ${_scoreLabel(line)}  '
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

  static List<String> _moveItems(MoveLine line) {
    final moves = line.pvCn.isNotEmpty ? line.pvCn : line.pv;
    if (moves.isEmpty) {
      return const ['\u6682\u65e0\u62db\u6cd5'];
    }
    return moves.take(8).toList(growable: false);
  }
}
