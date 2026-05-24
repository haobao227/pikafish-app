import 'package:flutter/material.dart';

import '../domain/analysis_state.dart';
import 'analysis_error_banner.dart';
import 'analysis_status_bar.dart';
import 'navigation_view.dart';
import 'opening_book_view.dart';
import 'score_trend_view.dart';
import 'thinking_analysis_view.dart';
import 'time_usage_view.dart';

class AnalysisPanel extends StatefulWidget {
  const AnalysisPanel({super.key, required this.state});

  final AnalysisState state;

  @override
  State<AnalysisPanel> createState() => _AnalysisPanelState();
}

class _AnalysisPanelState extends State<AnalysisPanel> {
  var _selectedTab = _AnalysisPanelTab.thinking;

  AnalysisState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnalysisStatusBar(state: state),
            const SizedBox(height: 12),
            if (state.errorText case final errorText?) ...[
              AnalysisErrorBanner(message: errorText),
              const SizedBox(height: 12),
            ],
            _AnalysisTabBar(
              selected: _selectedTab,
              onSelected: (tab) => setState(() => _selectedTab = tab),
            ),
            const SizedBox(height: 12),
            _buildSelectedView(),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedView() {
    return switch (_selectedTab) {
      _AnalysisPanelTab.thinking => ThinkingAnalysisView(state: state),
      _AnalysisPanelTab.book => OpeningBookView(state: state),
      _AnalysisPanelTab.navigation => NavigationView(state: state),
      _AnalysisPanelTab.trend => ScoreTrendView(state: state),
      _AnalysisPanelTab.time => TimeUsageView(state: state),
    };
  }
}

enum _AnalysisPanelTab { thinking, book, navigation, trend, time }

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
  const _AnalysisTabBar({required this.selected, required this.onSelected});

  final _AnalysisPanelTab selected;
  final ValueChanged<_AnalysisPanelTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final tab in _AnalysisPanelTab.values)
          ChoiceChip(
            label: Text(tab.label),
            selected: selected == tab,
            onSelected: (_) => onSelected(tab),
          ),
      ],
    );
  }
}
