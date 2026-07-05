import 'package:flutter/material.dart';

import '../../game_record/application/game_record_state.dart';
import '../../game_record/presentation/game_record_navigation_view.dart';
import '../../opening_book/data/cloud_opening_book_repository.dart';
import '../../opening_book/domain/opening_book_settings.dart';
import '../domain/analysis_score.dart';
import '../domain/analysis_state.dart';
import 'analysis_error_banner.dart';
import 'analysis_status_bar.dart';
import 'navigation_view.dart';
import 'opening_book_view.dart';
import 'score_trend_view.dart';
import 'thinking_analysis_view.dart';
import 'time_usage_view.dart';

class AnalysisPanel extends StatefulWidget {
  const AnalysisPanel({
    super.key,
    required this.state,
    this.recordState,
    this.onRecordNodeSelected,
    this.onRecordBranchSelected,
    this.onRecordCommentChanged,
    this.recordPlaybackActive = false,
    this.onRecordPlaybackToggled,
    this.onRecordGoFirst,
    this.onRecordGoPrevious,
    this.onRecordGoNext,
    this.onRecordGoLast,
    this.onErrorDismissed,
    this.hideScore = false,
    this.hideThinkingDetails = false,
    this.maxThinkingMoveCount = 8,
    this.scorePerspective = AnalysisScorePerspective.red,
    this.openingBookSettings = const OpeningBookSettings.defaults(),
    this.openingBookRepository,
    this.onOpeningBookPreviewMoveChanged,
    this.compact = false,
  });

  final AnalysisState state;
  final GameRecordState? recordState;
  final ValueChanged<String>? onRecordNodeSelected;
  final ValueChanged<String>? onRecordBranchSelected;
  final ValueChanged<String>? onRecordCommentChanged;
  final bool recordPlaybackActive;
  final VoidCallback? onRecordPlaybackToggled;
  final VoidCallback? onRecordGoFirst;
  final VoidCallback? onRecordGoPrevious;
  final VoidCallback? onRecordGoNext;
  final VoidCallback? onRecordGoLast;
  final VoidCallback? onErrorDismissed;
  final bool hideScore;
  final bool hideThinkingDetails;
  final int maxThinkingMoveCount;
  final AnalysisScorePerspective scorePerspective;
  final OpeningBookSettings openingBookSettings;
  final CloudOpeningBookRepository? openingBookRepository;
  final ValueChanged<String?>? onOpeningBookPreviewMoveChanged;
  final bool compact;

  @override
  State<AnalysisPanel> createState() => _AnalysisPanelState();
}

class _AnalysisPanelState extends State<AnalysisPanel> {
  var _selectedTab = _AnalysisPanelTab.thinking;

  AnalysisState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = widget.compact;
    final padding = compact
        ? const EdgeInsets.fromLTRB(8, 2, 8, 6)
        : const EdgeInsets.fromLTRB(12, 12, 12, 16);
    final gap = compact ? 4.0 : 12.0;

    return DecoratedBox(
      decoration: BoxDecoration(color: theme.colorScheme.surface),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnalysisStatusBar(
              state: state,
              compact: compact,
              hideScore: widget.hideScore,
              scorePerspective: widget.scorePerspective,
            ),
            SizedBox(height: gap),
            if (state.errorText case final errorText?) ...[
              AnalysisErrorBanner(
                message: errorText,
                onDismiss: widget.onErrorDismissed,
              ),
              SizedBox(height: gap),
            ],
            _AnalysisTabBar(
              selected: _selectedTab,
              compact: compact,
              onSelected: _selectTab,
            ),
            SizedBox(height: gap),
            _buildSelectedView(),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedView() {
    return switch (_selectedTab) {
      _AnalysisPanelTab.thinking => ThinkingAnalysisView(
        state: state,
        hideScore: widget.hideScore,
        hideThinkingDetails: widget.hideThinkingDetails,
        maxThinkingMoveCount: widget.maxThinkingMoveCount,
        scorePerspective: widget.scorePerspective,
      ),
      _AnalysisPanelTab.book => OpeningBookView(
        state: state,
        settings: widget.openingBookSettings,
        repository: widget.openingBookRepository,
        currentPly: widget.recordState?.currentNode.ply ?? 0,
        compact: widget.compact,
        onPreviewMoveChanged: widget.onOpeningBookPreviewMoveChanged,
      ),
      _AnalysisPanelTab.navigation => _buildNavigationView(),
      _AnalysisPanelTab.trend => ScoreTrendView(state: state),
      _AnalysisPanelTab.time => TimeUsageView(state: state),
    };
  }

  Widget _buildNavigationView() {
    final recordState = widget.recordState;
    if (recordState == null) {
      return NavigationView(
        state: state,
        scorePerspective: widget.scorePerspective,
      );
    }
    return GameRecordNavigationView(
      tree: recordState.tree,
      isPlaying: widget.recordPlaybackActive,
      onSelectNode: widget.onRecordNodeSelected ?? (_) {},
      onSelectBranch: widget.onRecordBranchSelected ?? (_) {},
      onCommentChanged: widget.onRecordCommentChanged ?? (_) {},
      onTogglePlayback: widget.onRecordPlaybackToggled,
      onGoFirst: widget.onRecordGoFirst,
      onGoPrevious: widget.onRecordGoPrevious,
      onGoNext: widget.onRecordGoNext,
      onGoLast: widget.onRecordGoLast,
    );
  }

  void _selectTab(_AnalysisPanelTab tab) {
    if (tab != _AnalysisPanelTab.book) {
      widget.onOpeningBookPreviewMoveChanged?.call(null);
    }
    setState(() => _selectedTab = tab);
  }
}

enum _AnalysisPanelTab { thinking, book, navigation, trend, time }

const _visibleAnalysisPanelTabs = [
  _AnalysisPanelTab.thinking,
  _AnalysisPanelTab.book,
  _AnalysisPanelTab.navigation,
];

extension on _AnalysisPanelTab {
  String get label {
    return switch (this) {
      _AnalysisPanelTab.thinking => '\u601d\u8003',
      _AnalysisPanelTab.book => '\u5f00\u5c40\u5e93',
      _AnalysisPanelTab.navigation => '\u5bfc\u822a',
      _AnalysisPanelTab.trend => '\u8d8b\u52bf\u56fe',
      _AnalysisPanelTab.time => '\u7528\u65f6',
    };
  }
}

class _AnalysisTabBar extends StatelessWidget {
  const _AnalysisTabBar({
    required this.selected,
    required this.compact,
    required this.onSelected,
  });

  final _AnalysisPanelTab selected;
  final bool compact;
  final ValueChanged<_AnalysisPanelTab> onSelected;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _visibleAnalysisPanelTabs.length,
          separatorBuilder: (context, index) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final tab = _visibleAnalysisPanelTabs[index];
            return _DenseAnalysisTab(
              label: tab.label,
              selected: selected == tab,
              onTap: () => onSelected(tab),
            );
          },
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final tab in _visibleAnalysisPanelTabs)
          ChoiceChip(
            label: Text(tab.label),
            selected: selected == tab,
            onSelected: (_) => onSelected(tab),
          ),
      ],
    );
  }
}

class _DenseAnalysisTab extends StatelessWidget {
  const _DenseAnalysisTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const color = Colors.black;

    return Semantics(
      button: true,
      selected: selected,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(58, 34),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: color,
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: theme.textTheme.titleSmall?.copyWith(
            color: color,
            fontSize: 16,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected
                    ? theme.colorScheme.primary
                    : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: color, fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}
