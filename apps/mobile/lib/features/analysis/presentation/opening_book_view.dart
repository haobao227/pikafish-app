import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class OpeningBookView extends StatelessWidget {
  const OpeningBookView({super.key, required this.state});

  final AnalysisState state;

  @override
  Widget build(BuildContext context) {
    final candidates = _OpeningBookCandidate.forFen(state.currentFen);

    return AnalysisSection(
      title: '\u5f00\u5c40\u5e93\u5019\u9009',
      child: candidates.isEmpty
          ? const MutedText('\u6682\u65e0\u5f00\u5c40\u5e93\u5339\u914d')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final candidate in candidates)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _CandidateRow(candidate: candidate),
                  ),
              ],
            ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.candidate});

  final _OpeningBookCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        SizedBox(
          width: 86,
          child: Text(
            candidate.moveCn,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: Text(
            candidate.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _OpeningBookCandidate {
  const _OpeningBookCandidate({required this.moveCn, required this.label});

  static const _startingBoard =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR';

  static List<_OpeningBookCandidate> forFen(String? fen) {
    final parts = fen?.trim().split(RegExp(r'\s+'));
    if (parts == null ||
        parts.length < 2 ||
        parts.first != _startingBoard ||
        parts[1] != 'w') {
      return const [];
    }
    return const [
      _OpeningBookCandidate(
        moveCn: '\u70ae\u4e8c\u5e73\u4e94',
        label: '\u4e2d\u70ae\u5e03\u5c40',
      ),
      _OpeningBookCandidate(
        moveCn: '\u5175\u4e03\u8fdb\u4e00',
        label: '\u4ed9\u4eba\u6307\u8def',
      ),
      _OpeningBookCandidate(
        moveCn: '\u9a6c\u4e8c\u8fdb\u4e09',
        label: '\u8d77\u9a6c\u5c40',
      ),
    ];
  }

  final String moveCn;
  final String label;
}
