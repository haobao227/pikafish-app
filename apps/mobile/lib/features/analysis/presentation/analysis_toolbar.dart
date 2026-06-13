import 'package:flutter/material.dart';

import '../../board/domain/board_theme.dart';
import '../../engine_play/domain/engine_play_settings.dart';

enum AnalysisToolbarMenuAction {
  connectionSettings,
  connectionDiagnostics,
  photoRecognition,
  settingsMenu,
  engineSettings,
  localEngineDiagnostics,
  otherSettings,
  editPosition,
  gameRecordMenu,
  copyPosition,
  copyGame,
  pastePositionOrGame,
  gameRecords,
  openGame,
  saveGame,
  toolbarResetPosition,
  toolbarEnginePlayRed,
  toolbarEnginePlayBlack,
  toolbarToggleAnalysis,
  toolbarPrevious,
  toolbarNext,
  toolbarQuickMove,
  toolbarVariationMove,
  toolbarToggleBoardSide,
  resetPosition,
  onlineSubscriptions,
}

class AnalysisToolbar extends StatelessWidget {
  const AnalysisToolbar({
    super.key,
    required this.analysisEnabled,
    required this.isConnecting,
    required this.canGoBack,
    required this.canGoForward,
    required this.boardFlipped,
    required this.boardThemeId,
    required this.enginePlaySide,
    required this.onMenuAction,
    required this.onBoardThemeSelected,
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
  final String boardThemeId;
  final EnginePlaySide? enginePlaySide;
  final ValueChanged<AnalysisToolbarMenuAction> onMenuAction;
  final ValueChanged<String> onBoardThemeSelected;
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
          _SettingsMenuButton(
            analysisEnabled: analysisEnabled,
            isConnecting: isConnecting,
            canGoBack: canGoBack,
            canGoForward: canGoForward,
            boardFlipped: boardFlipped,
            boardThemeId: boardThemeId,
            enginePlaySide: enginePlaySide,
            onSelected: onMenuAction,
            onBoardThemeSelected: onBoardThemeSelected,
          ),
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
  const _SettingsMenuButton({
    required this.analysisEnabled,
    required this.isConnecting,
    required this.canGoBack,
    required this.canGoForward,
    required this.boardFlipped,
    required this.boardThemeId,
    required this.enginePlaySide,
    required this.onSelected,
    required this.onBoardThemeSelected,
  });

  final bool analysisEnabled;
  final bool isConnecting;
  final bool canGoBack;
  final bool canGoForward;
  final bool boardFlipped;
  final String boardThemeId;
  final EnginePlaySide? enginePlaySide;
  final ValueChanged<AnalysisToolbarMenuAction> onSelected;
  final ValueChanged<String> onBoardThemeSelected;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.link),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.connectionSettings),
          child: const Text('\u8fde\u63a5'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.network_check),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.connectionDiagnostics),
          child: const Text('\u8fde\u63a5\u8bca\u65ad'),
        ),
        _disabledItem(
          Icons.control_camera,
          '\u8fde\u63a5\u60ac\u6d6e\u5de5\u5177\u680f',
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.camera_alt_outlined),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.photoRecognition),
          child: const Text('\u62cd\u7167\u8bc6\u522b'),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.grid_on),
          menuChildren: [
            for (final theme in availableBoardThemes)
              MenuItemButton(
                leadingIcon: theme.id == boardThemeId
                    ? const Icon(Icons.check)
                    : const SizedBox(width: 24),
                onPressed: () => onBoardThemeSelected(theme.id),
                child: Text(theme.menuLabel),
              ),
          ],
          child: const Text('\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f >'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.settings_outlined),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.settingsMenu),
          child: const Text('\u8bbe\u7f6e >'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.edit_square),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.editPosition),
          child: const Text('\u7f16\u8f91\u5c40\u9762'),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.view_column_outlined),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.note_add_outlined),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarResetPosition),
              child: const Text('\u91cd\u65b0\u5f00\u59cb'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuColorIcon(color: Color(0xFFFF2A2A)),
              closeOnActivate: true,
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarEnginePlayRed),
              child: Text(
                enginePlaySide == EnginePlaySide.red
                    ? '\u7535\u8111\u6267\u7ea2 \u2713'
                    : '\u7535\u8111\u6267\u7ea2',
              ),
            ),
            MenuItemButton(
              leadingIcon: const _MenuColorIcon(color: Color(0xFF2B2B2B)),
              closeOnActivate: true,
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarEnginePlayBlack),
              child: Text(
                enginePlaySide == EnginePlaySide.black
                    ? '\u7535\u8111\u6267\u9ed1 \u2713'
                    : '\u7535\u8111\u6267\u9ed1',
              ),
            ),
            MenuItemButton(
              leadingIcon: Icon(
                Icons.search,
                color: analysisEnabled ? Theme.of(context).primaryColor : null,
              ),
              onPressed: isConnecting
                  ? null
                  : () => onSelected(
                      AnalysisToolbarMenuAction.toolbarToggleAnalysis,
                    ),
              child: const Text('\u5206\u6790\u6a21\u5f0f'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.chevron_left),
              onPressed: canGoBack
                  ? () => onSelected(AnalysisToolbarMenuAction.toolbarPrevious)
                  : null,
              child: const Text('\u540e\u9000'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.chevron_right),
              onPressed: canGoForward
                  ? () => onSelected(AnalysisToolbarMenuAction.toolbarNext)
                  : null,
              child: const Text('\u524d\u8fdb'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.flash_on),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarQuickMove),
              child: const Text('\u7acb\u523b\u51fa\u62db'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.call_split),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarVariationMove),
              child: const Text('\u53d8\u62db'),
            ),
            MenuItemButton(
              leadingIcon: Icon(
                Icons.swap_vert,
                color: boardFlipped ? Theme.of(context).primaryColor : null,
              ),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarToggleBoardSide),
              child: const Text('\u4e0a\u4e0b\u7ffb\u8f6c\u68cb\u76d8'),
            ),
          ],
          child: const Text('\u5de5\u5177\u680f >'),
        ),
        SubmenuButton(
          leadingIcon: const Icon(Icons.description_outlined),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.edit_square),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.editPosition),
              child: const Text('\u7f16\u8f91\u5c40\u9762'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.copy_outlined),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.copyPosition),
              child: const Text('\u590d\u5236\u5c40\u9762'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.copy_all_outlined),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.copyGame),
              child: const Text('\u590d\u5236\u68cb\u8c31'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.paste_outlined),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.pastePositionOrGame),
              child: const Text('\u7c98\u8d34 \u5c40\u9762/\u68cb\u8c31'),
            ),
            const Divider(height: 1),
            MenuItemButton(
              leadingIcon: const Icon(Icons.history),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.gameRecords),
              child: const Text('\u5bf9\u5c40\u8bb0\u5f55'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.folder_open_outlined),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.openGame),
              child: const Text('\u6253\u5f00\u68cb\u8c31'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.save_outlined),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.saveGame),
              child: const Text('\u4fdd\u5b58\u68cb\u8c31'),
            ),
          ],
          child: const Text('\u5c40\u9762 & \u68cb\u8c31 >'),
        ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const Icon(Icons.note_add_outlined),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.resetPosition),
          child: const Text('\u91cd\u65b0\u5f00\u59cb'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.cloud_download_outlined),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.onlineSubscriptions),
          child: const Text('线上订阅'),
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
      builder: (context, controller, child) {
        return IconButton(
          tooltip: '\u8bbe\u7f6e',
          icon: const Icon(Icons.menu),
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
        );
      },
    );
  }

  MenuItemButton _disabledItem(IconData icon, String label) {
    return MenuItemButton(
      leadingIcon: Icon(icon),
      onPressed: null,
      child: Text(label),
    );
  }
}

class _MenuColorIcon extends StatelessWidget {
  const _MenuColorIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: const SizedBox.square(dimension: 24),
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
