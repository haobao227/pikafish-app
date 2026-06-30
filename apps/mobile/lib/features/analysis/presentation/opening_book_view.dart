import 'package:flutter/material.dart';

import '../../opening_book/data/cloud_opening_book_repository.dart';
import '../../opening_book/domain/opening_book_candidate.dart';
import '../../opening_book/domain/opening_book_settings.dart';
import '../data/chinese_move_notation.dart';
import '../domain/analysis_state.dart';
import 'analysis_view_common.dart';

class OpeningBookView extends StatefulWidget {
  const OpeningBookView({
    super.key,
    required this.state,
    required this.settings,
    this.repository,
    this.currentPly = 0,
    this.compact = false,
    this.onPreviewMoveChanged,
  });

  final AnalysisState state;
  final OpeningBookSettings settings;
  final CloudOpeningBookRepository? repository;
  final int currentPly;
  final bool compact;
  final ValueChanged<String?>? onPreviewMoveChanged;

  @override
  State<OpeningBookView> createState() => _OpeningBookViewState();
}

class _OpeningBookViewState extends State<OpeningBookView> {
  Future<CloudBookQueryResult>? _future;
  String? _loadedFen;
  String? _loadedUrl;
  int? _loadedTimeoutSeconds;
  bool? _loadedUseKnownMoves;
  bool? _loadedUseEndgameBook;
  int? _loadedOutOfBookPlyLimit;
  int? _loadedCurrentPly;
  String? _selectedPreviewMove;

  @override
  void initState() {
    super.initState();
    _refreshIfNeeded();
  }

  @override
  void didUpdateWidget(OpeningBookView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.currentFen != widget.state.currentFen ||
        oldWidget.settings != widget.settings) {
      _clearPreviewSelection();
    }
    if (oldWidget.repository != widget.repository) {
      _future = null;
      _loadedFen = null;
      _loadedUrl = null;
      _loadedTimeoutSeconds = null;
      _loadedUseKnownMoves = null;
      _loadedUseEndgameBook = null;
      _loadedOutOfBookPlyLimit = null;
      _loadedCurrentPly = null;
    }
    _refreshIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    if (!_enabled) {
      return const AnalysisSection(title: '开局库候选', child: MutedText('开局库未启用'));
    }

    final fen = widget.state.currentFen;
    if (fen == null || fen.trim().isEmpty) {
      return const AnalysisSection(title: '开局库候选', child: MutedText('暂无局面'));
    }

    final future = _future;
    if (future == null) {
      return const AnalysisSection(title: '开局库候选', child: MutedText('暂无开局库匹配'));
    }

    return AnalysisSection(
      title: '开局库候选',
      child: FutureBuilder<CloudBookQueryResult>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _OpeningBookLoading();
          }
          if (snapshot.hasError) {
            return _OpeningBookError(
              message: snapshot.error.toString(),
              onRetry: _forceRefresh,
            );
          }
          return _OpeningBookResultView(
            fen: fen,
            result:
                snapshot.data ??
                const CloudBookQueryResult.status(CloudBookResultKind.unknown),
            compact: widget.compact,
            knownMovesStoppedByPly: _knownMovesStoppedByPly,
            selectedMove: _selectedPreviewMove,
            onCandidateSelected: _selectPreviewMove,
          );
        },
      ),
    );
  }

  bool get _enabled {
    return widget.settings.useCloudEngineOpeningBook &&
        widget.settings.useCloudBook &&
        (widget.settings.useKnownMoves || widget.settings.useEndgameBook);
  }

  void _refreshIfNeeded() {
    final fen = widget.state.currentFen;
    final settings = widget.settings;
    if (!_enabled || fen == null || fen.trim().isEmpty) {
      _clearPreviewSelection();
      _future = null;
      _loadedFen = null;
      _loadedUrl = null;
      _loadedTimeoutSeconds = null;
      _loadedUseKnownMoves = null;
      _loadedUseEndgameBook = null;
      _loadedOutOfBookPlyLimit = null;
      _loadedCurrentPly = null;
      return;
    }
    if (_loadedFen == fen &&
        _loadedUrl == settings.cloudBookUrl &&
        _loadedTimeoutSeconds == settings.timeoutSeconds &&
        _loadedUseKnownMoves == settings.useKnownMoves &&
        _loadedUseEndgameBook == settings.useEndgameBook &&
        _loadedOutOfBookPlyLimit == settings.outOfBookPlyLimit &&
        _loadedCurrentPly == widget.currentPly) {
      return;
    }
    _loadedFen = fen;
    _loadedUrl = settings.cloudBookUrl;
    _loadedTimeoutSeconds = settings.timeoutSeconds;
    _loadedUseKnownMoves = settings.useKnownMoves;
    _loadedUseEndgameBook = settings.useEndgameBook;
    _loadedOutOfBookPlyLimit = settings.outOfBookPlyLimit;
    _loadedCurrentPly = widget.currentPly;
    _clearPreviewSelection();
    if (!_hasActiveQuerySource) {
      _future = Future<CloudBookQueryResult>.value(
        const CloudBookQueryResult.status(CloudBookResultKind.unknown),
      );
      return;
    }
    _future = _repository().queryCandidates(
      fen,
      includeKnownMoves: _includeKnownMoves,
      includeEndgameBook: settings.useEndgameBook,
    );
  }

  void _forceRefresh() {
    final fen = widget.state.currentFen;
    if (fen == null || fen.trim().isEmpty || !_enabled) {
      return;
    }
    setState(() {
      if (!_hasActiveQuerySource) {
        _future = Future<CloudBookQueryResult>.value(
          const CloudBookQueryResult.status(CloudBookResultKind.unknown),
        );
        return;
      }
      _future = _repository().queryCandidates(
        fen,
        includeKnownMoves: _includeKnownMoves,
        includeEndgameBook: widget.settings.useEndgameBook,
      );
    });
  }

  CloudOpeningBookRepository _repository() {
    return widget.repository ??
        CloudOpeningBookRepository(
          endpoint: Uri.parse(widget.settings.cloudBookUrl),
          timeout: Duration(seconds: widget.settings.timeoutSeconds),
        );
  }

  void _selectPreviewMove(String move) {
    final nextMove = _selectedPreviewMove == move ? null : move;
    setState(() => _selectedPreviewMove = nextMove);
    widget.onPreviewMoveChanged?.call(nextMove);
  }

  void _clearPreviewSelection() {
    if (_selectedPreviewMove == null) {
      return;
    }
    _selectedPreviewMove = null;
    widget.onPreviewMoveChanged?.call(null);
  }

  bool get _knownMovesStoppedByPly {
    return widget.settings.useKnownMoves &&
        widget.currentPly >= widget.settings.outOfBookPlyLimit;
  }

  bool get _includeKnownMoves {
    return widget.settings.useKnownMoves && !_knownMovesStoppedByPly;
  }

  bool get _hasActiveQuerySource {
    return _includeKnownMoves || widget.settings.useEndgameBook;
  }
}

class _OpeningBookLoading extends StatelessWidget {
  const _OpeningBookLoading();

  @override
  Widget build(BuildContext context) {
    return const _OpeningBookStateMessage(
      messageKey: ValueKey('opening_book_loading_state'),
      icon: Icons.cloud_sync_outlined,
      title: '正在查询云库候选',
      message: '正在读取当前局面的云库招法。',
      busy: true,
    );
  }
}

class _OpeningBookError extends StatelessWidget {
  const _OpeningBookError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _OpeningBookStateMessage(
      messageKey: const ValueKey('opening_book_error_state'),
      icon: Icons.cloud_off_outlined,
      title: '云库查询失败',
      message: message,
      action: OutlinedButton(
        key: const ValueKey('opening_book_retry_button'),
        onPressed: onRetry,
        child: const Text('重试'),
      ),
    );
  }
}

class _OpeningBookStateMessage extends StatelessWidget {
  const _OpeningBookStateMessage({
    required this.messageKey,
    required this.icon,
    required this.title,
    required this.message,
    this.busy = false,
    this.action,
  });

  final Key messageKey;
  final IconData icon;
  final String title;
  final String message;
  final bool busy;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      key: messageKey,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: 22,
              child: busy
                  ? const CircularProgressIndicator(strokeWidth: 2)
                  : Icon(icon, size: 22, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (action != null) ...[const SizedBox(height: 8), action!],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpeningBookResultView extends StatelessWidget {
  const _OpeningBookResultView({
    required this.fen,
    required this.result,
    required this.compact,
    required this.knownMovesStoppedByPly,
    required this.selectedMove,
    required this.onCandidateSelected,
  });

  final String fen;
  final CloudBookQueryResult result;
  final bool compact;
  final bool knownMovesStoppedByPly;
  final String? selectedMove;
  final ValueChanged<String> onCandidateSelected;

  @override
  Widget build(BuildContext context) {
    if (result.kind != CloudBookResultKind.moves) {
      if (knownMovesStoppedByPly) {
        return const _OpeningBookStateMessage(
          messageKey: ValueKey('opening_book_empty_state'),
          icon: Icons.not_interested_outlined,
          title: '已超过脱谱步数',
          message: '常规云库已停止查询，当前只使用引擎分析。',
        );
      }
      return _OpeningBookStateMessage(
        messageKey: const ValueKey('opening_book_empty_state'),
        icon: Icons.cloud_queue,
        title: _statusText(result.kind),
        message: '当前局面没有可展示的云库候选。',
      );
    }
    final candidates = _visibleCandidates();
    if (candidates.isEmpty) {
      if (knownMovesStoppedByPly) {
        return const _OpeningBookStateMessage(
          messageKey: ValueKey('opening_book_empty_state'),
          icon: Icons.not_interested_outlined,
          title: '已超过脱谱步数',
          message: '常规云库已停止查询，当前只使用引擎分析。',
        );
      }
      return const _OpeningBookStateMessage(
        messageKey: ValueKey('opening_book_empty_state'),
        icon: Icons.inbox_outlined,
        title: '暂无有效开局库候选',
        message: '云库返回的候选缺少有效分数或统计，已自动隐藏。',
      );
    }

    return SizedBox(
      key: const ValueKey('opening_book_candidate_list'),
      height: compact ? 220 : 320,
      child: Scrollbar(
        thumbVisibility: candidates.length > 6,
        child: ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: candidates.length,
          itemBuilder: (context, index) {
            final candidate = candidates[index];
            return _CandidateRow(
              fen: fen,
              candidate: candidate,
              selected: candidate.move == selectedMove,
              onTap: () => onCandidateSelected(candidate.move),
            );
          },
          separatorBuilder: (context, index) => const SizedBox(height: 8),
        ),
      ),
    );
  }

  List<OpeningBookCandidate> _visibleCandidates() {
    return result.candidates.where(_hasUsefulBookData).toList(growable: false);
  }

  bool _hasUsefulBookData(OpeningBookCandidate candidate) {
    if (candidate.isEndgameRecommendation) {
      return true;
    }
    if (candidate.scoreCp != null || candidate.winrate != null) {
      return true;
    }
    final rawScore = candidate.rawScore?.trim();
    if (rawScore != null && rawScore.isNotEmpty && rawScore != '??') {
      return true;
    }
    final note = candidate.note?.trim();
    return note != null &&
        note.isNotEmpty &&
        note != '?' &&
        !note.contains('??');
  }

  String _statusText(CloudBookResultKind kind) {
    return switch (kind) {
      CloudBookResultKind.moves => '',
      CloudBookResultKind.unknown => '暂无开局库匹配',
      CloudBookResultKind.noBestMove => '暂无残局库推荐',
      CloudBookResultKind.invalidBoard => '当前局面无法查询云库',
      CloudBookResultKind.checkmate => '当前局面已将死',
      CloudBookResultKind.stalemate => '当前局面已困毙',
    };
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.fen,
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  final String fen;
  final OpeningBookCandidate candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = selected
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.42)
        : Colors.transparent;
    final borderColor = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;
    return Material(
      color: background,
      child: InkWell(
        key: ValueKey('opening_book_candidate_${candidate.move}'),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: borderColor)),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8, top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selected)
                  SizedBox.shrink(
                    key: ValueKey(
                      'opening_book_candidate_selected_${candidate.move}',
                    ),
                  ),
                SizedBox(
                  width: 92,
                  child: Text(
                    _moveLabel(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    _detailText(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _moveLabel() {
    try {
      return pvToChineseMoves(fen, [candidate.move]).firstOrNull ??
          candidate.move;
    } on Object {
      return candidate.move;
    }
  }

  String _detailText() {
    final parts = <String>[];
    if (candidate.isEndgameRecommendation) {
      final metric = candidate.endgameMetric?.trim().toUpperCase();
      parts.add(metric == null || metric.isEmpty ? '残局库推荐' : '残局库推荐 $metric');
    }
    if (candidate.rawScore case final rawScore?
        when rawScore.trim().isNotEmpty && rawScore.trim() != '??') {
      parts.add('分数 $rawScore');
    }
    if (candidate.winrate case final winrate?) {
      parts.add('胜率 ${winrate.toStringAsFixed(2)}%');
    }
    if (candidate.rank case final rank?) {
      parts.add('排序 $rank');
    }
    if (candidate.note case final note?
        when note.isNotEmpty && !note.contains('??')) {
      parts.add(note);
    }
    return parts.isEmpty ? '云库候选招' : parts.join(' · ');
  }
}
