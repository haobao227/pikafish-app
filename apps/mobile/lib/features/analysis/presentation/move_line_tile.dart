import 'package:flutter/material.dart';

import '../domain/move_line.dart';
import 'analysis_view_common.dart';

class MoveLineTile extends StatelessWidget {
  const MoveLineTile({super.key, required this.line});

  final MoveLine line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final principalVariation = _principalVariation(line);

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
                    Row(
                      children: [
                        Text(
                          _scoreLabel(line),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '\u6df1 ${line.depth}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      principalVariation.lead,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (principalVariation.continuation.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          principalVariation.continuation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (line.raw.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          line.raw,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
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

  static _PrincipalVariation _principalVariation(MoveLine line) {
    if (line.pvCn.isNotEmpty) {
      return _PrincipalVariation(
        lead: line.pvCn.first,
        continuation: line.pvCn.skip(1).join(' '),
      );
    }
    if (line.pv.isNotEmpty) {
      return _PrincipalVariation(
        lead: line.pv.first,
        continuation: line.pv.skip(1).join(' '),
      );
    }
    return const _PrincipalVariation(
      lead: '\u6682\u65e0\u62db\u6cd5',
      continuation: '',
    );
  }
}

class _PrincipalVariation {
  const _PrincipalVariation({required this.lead, required this.continuation});

  final String lead;
  final String continuation;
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
