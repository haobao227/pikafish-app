import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../board/domain/board_theme.dart';
import '../../common/presentation/app_ui.dart';
import '../../engine_play/domain/engine_play_settings.dart';

const _toolbarButtonSize = 34.0;
const _toolbarIconSize = 24.0;
const _toolbarSelectedGray = Color(0xFFD6D6D6);
const _toolbarSelectedBlue = Color(0xFF8785E9);
const _toolbarSelectedBorder = Color(0xFFB9B9B9);

enum AnalysisToolbarMenuAction {
  connectionSettings,
  connectionDiagnostics,
  onlineRegistration,
  photoRecognition,
  settingsMenu,
  engineSettings,
  localEngineDiagnostics,
  openingBookSettings,
  otherSettings,
  editPosition,
  gameRecordMenu,
  copyPosition,
  copyGame,
  pastePositionOrGame,
  exportAnimatedGif,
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
  checkUpdates,
  toggleBackgroundThinking,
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
    required this.backgroundThinkingActive,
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
  final bool backgroundThinkingActive;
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
    final buttons = [
      _SettingsMenuButton(
        analysisEnabled: analysisEnabled,
        isConnecting: isConnecting,
        canGoBack: canGoBack,
        canGoForward: canGoForward,
        boardFlipped: boardFlipped,
        boardThemeId: boardThemeId,
        enginePlaySide: enginePlaySide,
        backgroundThinkingActive: backgroundThinkingActive,
        onSelected: onMenuAction,
        onBoardThemeSelected: onBoardThemeSelected,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_new_position',
        tooltip: '\u65b0\u5efa\u5c40\u9762',
        assetName: 'new_position',
        onPressed: onResetPosition,
      ),
      _ColorToolButton(
        buttonKey: 'toolbar_engine_red',
        tooltip: '\u5f15\u64ce\u6301\u7ea2\uff08\u4e0b\u4e00\u6b65\uff09',
        assetName: 'engine_red',
        selected: enginePlaySide == EnginePlaySide.red,
        onPressed: () => onEnginePlaySideChanged(EnginePlaySide.red),
      ),
      _ColorToolButton(
        buttonKey: 'toolbar_engine_black',
        tooltip: '\u5f15\u64ce\u6301\u9ed1\uff08\u4e0b\u4e00\u6b65\uff09',
        assetName: 'engine_black',
        selected: enginePlaySide == EnginePlaySide.black,
        onPressed: () => onEnginePlaySideChanged(EnginePlaySide.black),
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_analysis',
        tooltip: analysisEnabled
            ? '\u505c\u6b62\u5206\u6790'
            : '\u5f00\u59cb\u5206\u6790',
        assetName: 'analysis',
        selected: analysisEnabled,
        selectedColor: _toolbarSelectedBlue,
        onPressed: isConnecting ? null : onToggleAnalysis,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_previous',
        tooltip: '\u4e0a\u4e00\u6b65',
        assetName: 'previous',
        onPressed: canGoBack ? onPrevious : null,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_next',
        tooltip: '\u4e0b\u4e00\u6b65',
        assetName: 'next',
        onPressed: canGoForward ? onNext : null,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_quick_move',
        tooltip: '\u5feb\u901f\u51fa\u62db',
        assetName: 'fast_move',
        onPressed: onQuickMove,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_variation',
        tooltip: '\u53d8\u62db',
        assetName: 'variation',
        onPressed: onVariationMove,
      ),
      _ToolbarIconButton(
        buttonKey: 'toolbar_flip_board',
        tooltip: '\u6362\u4f4d\u7f6e',
        assetName: 'flip_board',
        selected: boardFlipped,
        onPressed: onToggleBoardSide,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedWidth &&
            constraints.maxWidth >= _toolbarButtonSize * buttons.length) {
          return SizedBox(
            width: constraints.maxWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: buttons,
            ),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
        );
      },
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
    required this.backgroundThinkingActive,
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
  final bool backgroundThinkingActive;
  final ValueChanged<AnalysisToolbarMenuAction> onSelected;
  final ValueChanged<String> onBoardThemeSelected;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('connection_diagnostics'),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.connectionDiagnostics),
          child: const Text('\u8fde\u63a5\u8bca\u65ad'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('photo_recognition'),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.photoRecognition),
          child: const Text('\u62cd\u7167\u8bc6\u522b'),
        ),
        SubmenuButton(
          leadingIcon: const _MenuSvgIcon('board_theme'),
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
          child: const Text('\u68cb\u76d8\u68cb\u5b50\u6837\u5f0f'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('settings'),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.settingsMenu),
          child: const Text('\u8bbe\u7f6e'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('position_editor'),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.editPosition),
          child: const Text('\u7f16\u8f91\u5c40\u9762'),
        ),
        SubmenuButton(
          leadingIcon: const _MenuSvgIcon('toolbar'),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const _ToolbarMenuSvgIcon('new_position'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarResetPosition),
              child: const Text('\u91cd\u65b0\u5f00\u59cb'),
            ),
            MenuItemButton(
              leadingIcon: const _ToolbarMenuSvgIcon('engine_red'),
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
              leadingIcon: const _ToolbarMenuSvgIcon('engine_black'),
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
              leadingIcon: _ToolbarMenuSvgIcon(
                'analysis',
                enabled: !isConnecting,
              ),
              onPressed: isConnecting
                  ? null
                  : () => onSelected(
                      AnalysisToolbarMenuAction.toolbarToggleAnalysis,
                    ),
              child: const Text('\u5206\u6790\u6a21\u5f0f'),
            ),
            MenuItemButton(
              leadingIcon: _ToolbarMenuSvgIcon('previous', enabled: canGoBack),
              onPressed: canGoBack
                  ? () => onSelected(AnalysisToolbarMenuAction.toolbarPrevious)
                  : null,
              child: const Text('\u540e\u9000'),
            ),
            MenuItemButton(
              leadingIcon: _ToolbarMenuSvgIcon('next', enabled: canGoForward),
              onPressed: canGoForward
                  ? () => onSelected(AnalysisToolbarMenuAction.toolbarNext)
                  : null,
              child: const Text('\u524d\u8fdb'),
            ),
            MenuItemButton(
              leadingIcon: const _ToolbarMenuSvgIcon('fast_move'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarQuickMove),
              child: const Text('\u7acb\u523b\u51fa\u62db'),
            ),
            MenuItemButton(
              leadingIcon: const _ToolbarMenuSvgIcon('variation'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarVariationMove),
              child: const Text('\u53d8\u62db'),
            ),
            MenuItemButton(
              leadingIcon: const _ToolbarMenuSvgIcon('flip_board'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.toolbarToggleBoardSide),
              child: const Text('\u4e0a\u4e0b\u7ffb\u8f6c\u68cb\u76d8'),
            ),
          ],
          child: const Text('\u5de5\u5177\u680f'),
        ),
        SubmenuButton(
          leadingIcon: const _MenuSvgIcon('record_library'),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('position_editor'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.editPosition),
              child: const Text('\u7f16\u8f91\u5c40\u9762'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('copy1'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.copyPosition),
              child: const Text('\u590d\u5236\u5c40\u9762'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('copy2'),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.copyGame),
              child: const Text('\u590d\u5236\u68cb\u8c31'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('paste'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.pastePositionOrGame),
              child: const Text('\u7c98\u8d34 \u5c40\u9762/\u68cb\u8c31'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('save'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.exportAnimatedGif),
              child: const Text('\u5bfc\u51fa\u52a8\u56fe'),
            ),
            const Divider(height: 1),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('record_library'),
              onPressed: () =>
                  onSelected(AnalysisToolbarMenuAction.gameRecords),
              child: const Text('\u5bf9\u5c40\u8bb0\u5f55'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('file'),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.openGame),
              child: const Text('\u6253\u5f00\u68cb\u8c31'),
            ),
            MenuItemButton(
              leadingIcon: const _MenuSvgIcon('save'),
              onPressed: () => onSelected(AnalysisToolbarMenuAction.saveGame),
              child: const Text('\u4fdd\u5b58\u68cb\u8c31'),
            ),
          ],
          child: const Text('\u5c40\u9762 & \u68cb\u8c31'),
        ),
        const Divider(height: 1),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('new_position'),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.resetPosition),
          child: const Text('\u91cd\u65b0\u5f00\u59cb'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('online_subscription'),
          onPressed: () => onSelected(AnalysisToolbarMenuAction.checkUpdates),
          child: const Text('检查更新'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('online_subscription'),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.onlineSubscriptions),
          child: const Text('线上订阅'),
        ),
        MenuItemButton(
          leadingIcon: const _MenuSvgIcon('network_register'),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.onlineRegistration),
          child: const Text('\u8054\u7f51\u6ce8\u518c'),
        ),
        MenuItemButton(
          leadingIcon: _MenuSvgIcon(
            'ponder',
            enabled: backgroundThinkingActive,
          ),
          onPressed: () =>
              onSelected(AnalysisToolbarMenuAction.toggleBackgroundThinking),
          child: Text(
            backgroundThinkingActive
                ? '\u5173\u95ed\u540e\u53f0\u601d\u8003'
                : '\u542f\u7528\u540e\u53f0\u601d\u8003',
          ),
        ),
        _disabledSvgItem('about', '\u5173\u4e8e'),
      ],
      builder: (context, controller, child) {
        return Tooltip(
          message: '\u8bbe\u7f6e',
          child: InkWell(
            key: const ValueKey('toolbar_menu'),
            borderRadius: BorderRadius.circular(4),
            onTap: () {
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            child: const SizedBox.square(
              dimension: _toolbarButtonSize,
              child: Center(child: _ToolbarSvgIcon('menu')),
            ),
          ),
        );
      },
    );
  }

  MenuItemButton _disabledSvgItem(String assetName, String label) {
    return MenuItemButton(
      leadingIcon: _MenuSvgIcon(assetName, enabled: false),
      onPressed: null,
      child: Text(label),
    );
  }
}

class _MenuSvgIcon extends AppMenuSvgIcon {
  const _MenuSvgIcon(super.assetName, {super.enabled});
}

class _ToolbarMenuSvgIcon extends StatelessWidget {
  const _ToolbarMenuSvgIcon(this.assetName, {this.enabled = true});

  final String assetName;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.42,
      child: SvgPicture.asset(
        'assets/ui/toolbar/$assetName.svg',
        width: 24,
        height: 24,
        fit: BoxFit.contain,
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.assetName,
    required this.onPressed,
    required this.buttonKey,
    this.selected = false,
    this.selectedColor = _toolbarSelectedGray,
  });

  final String tooltip;
  final String assetName;
  final VoidCallback? onPressed;
  final String buttonKey;
  final bool selected;
  final Color selectedColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: ValueKey(buttonKey),
          borderRadius: BorderRadius.circular(4),
          onTap: onPressed,
          child: Opacity(
            opacity: onPressed == null ? 0.42 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? selectedColor : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
                border: selected
                    ? Border.all(color: _toolbarSelectedBorder)
                    : null,
              ),
              child: SizedBox.square(
                dimension: _toolbarButtonSize,
                child: Center(child: _ToolbarSvgIcon(assetName)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorToolButton extends StatelessWidget {
  const _ColorToolButton({
    required this.tooltip,
    required this.assetName,
    required this.selected,
    required this.onPressed,
    required this.buttonKey,
  });

  final String tooltip;
  final String assetName;
  final bool selected;
  final VoidCallback onPressed;
  final String buttonKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: ValueKey(buttonKey),
          borderRadius: BorderRadius.circular(4),
          onTap: onPressed,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? _toolbarSelectedGray : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected ? _toolbarSelectedBorder : Colors.transparent,
              ),
            ),
            child: SizedBox.square(
              dimension: _toolbarButtonSize,
              child: Center(child: _ToolbarSvgIcon(assetName)),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarSvgIcon extends StatelessWidget {
  const _ToolbarSvgIcon(this.assetName);

  final String assetName;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/ui/toolbar/$assetName.svg',
      width: _toolbarIconSize,
      height: _toolbarIconSize,
      fit: BoxFit.contain,
    );
  }
}
