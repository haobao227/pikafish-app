import 'package:flutter/material.dart';

import '../domain/move_line.dart';
import 'analysis_view_common.dart';

class MoveLineTile extends StatelessWidget {
  const MoveLineTile({super.key, required this.line, this.elapsedMs, this.nps});

  final MoveLine line;
  final int? elapsedMs;
  final int? nps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moveText = _moveText(line);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RankBadge(rank: line.multipv),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _summaryLabel(line, elapsedMs: elapsedMs, nps: nps),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      moveText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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

  static String _moveText(MoveLine line) {
    final moves = line.pvCn.isNotEmpty ? line.pvCn : line.pv;
    if (moves.isEmpty) {
      return '\u6682\u65e0\u62db\u6cd5';
    }
    return moves.take(8).join('    ');
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox.square(
      dimension: 32,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            '$rank',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}
