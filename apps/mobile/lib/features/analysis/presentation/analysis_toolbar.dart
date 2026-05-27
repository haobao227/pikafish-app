import 'package:flutter/material.dart';

import '../../engine_play/domain/engine_play_settings.dart';

enum AnalysisToolbarMenuAction {
  connectionSettings,
  connectionDiagnostics,
  settingsMenu,
  engineSettings,
  otherSettings,
  editPosition,
  resetPosition,
}

class AnalysisToolbar extends StatelessWidget {
  const AnalysisToolbar({
    super.key,
    required this.analysisEnabled,
    required this.isConnecting,
    required this.canGoBack,
    required this.canGoForward,
    required this.boardFlipped,
    required this.enginePlaySide,
    required this.onMenuAction,
    required this.onResetPosition,
    required this.onEnginePlaySideChanged,
    required this.onToggleAnalysis,
    required this.onPrevious,
    required this.onNext,
    required this.onQuickMove,
    required this.onVariationMove,
    required this.onToggleBoardSide,
  });

  final bool analysisEnabled;
  final bool isConnecting;
  final bool canGoBack;
  final bool canGoForward;
  final bool boardFlipped;
  final EnginePlaySide? enginePlaySide;
  final ValueChanged<AnalysisToolbarMenuAction> onMenuAction;
  final VoidCallback onResetPosition;
  final ValueChanged<EnginePlaySide> onEnginePlaySideChanged;
  final VoidCallback onToggleAnalysis;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onQuickMove;
  final VoidCallback onVariationMove;
  final VoidCallback onToggleBoardSide;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SettingsMenuButton(onSelected: onMenuAction),
          _ToolbarIconButton(
            tooltip: '\u65b0\u5efa\u5c40\u9762',
            icon: Icons.note_add_outlined,
            onPressed: onResetPosition,
          ),
          _ColorToolButton(
            tooltip: '\u5f15\u64ce\u6301\u7ea2\uff08\u4e0b\u4e00\u6b65\uff09',
            color: const Color(0xFFFF2A2A),
            selected: enginePlaySide == EnginePlaySide.red,
            onPressed: () => onEnginePlaySideChanged(EnginePlaySide.red),
          ),
          _ColorToolButton(
            tooltip: '\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09',
            color: const Color(0xFF2B2B2B),
            selected: enginePlaySide == EnginePlaySide.black,
            onPressed: () => onEnginePlaySideChanged(EnginePlaySide.black),
          ),
          _ToolbarIconButton(
            tooltip: analysisEnabled
                ? '\u505c\u6b62\u5206\u6790'
                : '\u5f00\u59cb\u5206\u6790',
            icon: Icons.search,
            selected: analysisEnabled,
            onPressed: isConnecting ? null : onToggleAnalysis,
          ),
          _ToolbarIconButton(
            tooltip: '\u4e0a\u4e00\u6b65',
            icon: Icons.chevron_left,
            onPressed: canGoBack ? onPrevious : null,
          ),
          _ToolbarIconButton(
            tooltip: '\u4e0b\u4e00\u6b65',
            icon: Icons.chevron_right,
            onPressed: canGoForward ? onNext : null,
          ),
          _ToolbarIconButton(
            tooltip: '\u5feb\u901f\u51fa\u62db',
            icon: Icons.flash_on,
            onPressed: onQuickMove,
          ),
          _ToolbarIconButton(
            tooltip: '\u53d8\u62db',
            icon: Icons.call_split,
            onPressed: onVariationMove,
          ),
          _ToolbarIconButton(
            tooltip: '\u6362\u4f4d\u7f6e',
            icon: Icons.swap_vert,
            selected: boardFlipped,
            onPressed: onToggleBoardSide,
          ),
        ],
      ),
    );
  }
}

class _SettingsMenuButton extends StatelessWidget {
  const _SettingsMenuButton({required this.onSelected});

  final ValueChanged<AnalysisToolbarMenuAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<AnalysisToolbarMenuAction>(
      tooltip: '\u8bbe\u7f6e',
      icon: const Icon(Icons.menu),
      constraints: const BoxConstraints(minWidth: 220),
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: AnalysisToolbarMenuAction.connectionSettings,
          child: _MenuRow(icon: Icons.link, label: '\u8fde\u63a5'),
        ),
        const PopupMenuItem(
          value: AnalysisToolbarMenuAction.connectionDiagnostics,
          child: _MenuRow(
            icon: Icons.network_check,
            label: '\u8fde\u63a5\u8bca\u65ad',
          ),
        ),
        _disabledItem(
          Icons.control_camera,
          '\u8fde\u63a5\u60ac\u6d6e\u5de5\u5177\u680f',
        ),
        _disabledItem(Icons.camera_alt_outlined, '\u62cd\u7167\u8bc6\u522b'),
        _disabledItem(Icons.grid_on, '\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f'),
        const PopupMenuItem(
          value: AnalysisToolbarMenuAction.settingsMenu,
          child: _MenuRow(
            icon: Icons.settings_outlined,
            label: '\u8bbe\u7f6e >',
          ),
        ),
        const PopupMenuItem(
          value: AnalysisToolbarMenuAction.editPosition,
          child: _MenuRow(
            icon: Icons.edit_square,
            label: '\u7f16\u8f91\u5c40\u9762',
          ),
        ),
        _disabledItem(Icons.view_column_outlined, '\u5de5\u5177\u680f'),
        _disabledItem(
          Icons.description_outlined,
          '\u5c40\u9762 & \u68cb\u8c31',
        ),
        const PopupMenuDivider(),
        _disabledItem(Icons.copy_outlined, '\u590d\u5236\u5c40\u9762'),
        _disabledItem(Icons.copy_all_outlined, '\u590d\u5236\u68cb\u8c31'),
        _disabledItem(
          Icons.paste_outlined,
          '\u7c98\u8d34 \u5c40\u9762/\u68cb\u8c31',
        ),
        _disabledItem(Icons.history, '\u5bf9\u5c40\u8bb0\u5f55'),
        _disabledItem(Icons.folder_open_outlined, '\u6253\u5f00\u68cb\u8c31'),
        _disabledItem(Icons.save_outlined, '\u4fdd\u5b58\u68cb\u8c31'),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: AnalysisToolbarMenuAction.resetPosition,
          child: _MenuRow(
            icon: Icons.note_add_outlined,
            label: '\u91cd\u65b0\u5f00\u59cb',
          ),
        ),
        _disabledItem(
          Icons.lightbulb_outline,
          '\u542f\u7528\u540e\u53f0\u601d\u8003',
        ),
        _disabledItem(Icons.near_me_outlined, '\u6d4f\u89c8\u672c\u5c40'),
        _disabledItem(Icons.app_registration, '\u8054\u7f51\u6ce8\u518c'),
        _disabledItem(Icons.info_outline, '\u5173\u4e8e'),
        _disabledItem(Icons.language, 'Language'),
        _disabledItem(Icons.school_outlined, '\u5b66\u6821'),
      ],
      onSelected: onSelected,
    );
  }

  PopupMenuItem<AnalysisToolbarMenuAction> _disabledItem(
    IconData icon,
    String label,
  ) {
    return PopupMenuItem<AnalysisToolbarMenuAction>(
      enabled: false,
      child: _MenuRow(icon: icon, label: label),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.selected = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        style: IconButton.styleFrom(
          backgroundColor: selected ? theme.colorScheme.primaryContainer : null,
          foregroundColor: selected
              ? theme.colorScheme.onPrimaryContainer
              : null,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
  }
}

class _ColorToolButton extends StatelessWidget {
  const _ColorToolButton({
    required this.tooltip,
    required this.color,
    required this.selected,
    required this.onPressed,
  });

  final String tooltip;
  final Color color;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onPressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected
                  ? theme.colorScheme.primaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: SizedBox.square(
              dimension: 40,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const SizedBox.square(dimension: 28),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Flexible(child: Text(label)),
      ],
    );
  }
}
