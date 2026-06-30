import 'package:flutter/material.dart';

import '../../common/presentation/app_ui.dart';
import '../domain/app_settings.dart';

class OtherSettingsScreen extends StatefulWidget {
  const OtherSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<OtherSettingsScreen> createState() => _OtherSettingsScreenState();
}

class _OtherSettingsScreenState extends State<OtherSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late final List<int> _arrowColorValues = List<int>.of(
    _normalizedArrowColors(widget.initialSettings.arrowColorValues),
  );
  late var _multipv = widget.initialSettings.multipv;
  late var _soundEffectsEnabled = widget.initialSettings.soundEffectsEnabled;
  late var _restoreLastPositionOnStartup =
      widget.initialSettings.restoreLastPositionOnStartup;
  late var _moveHintDisplayMode = widget.initialSettings.moveHintDisplayMode;
  late var _hideScore = widget.initialSettings.hideScore;
  late var _hideThinkingDetails = widget.initialSettings.hideThinkingDetails;
  late final TextEditingController _maxThinkingMoveCountController =
      TextEditingController(
        text: widget.initialSettings.maxThinkingMoveCount.toString(),
      );

  @override
  void dispose() {
    _maxThinkingMoveCountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('\u5176\u4ed6\u8bbe\u7f6e')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 240),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MaxThinkingDetailsRow(
                  selectedValue: _multipv,
                  onSelected: (value) => setState(() => _multipv = value),
                ),
                const SizedBox(height: 16),
                _MaxThinkingMoveCountField(
                  controller: _maxThinkingMoveCountController,
                ),
                const SizedBox(height: 20),
                _SwitchSettingRow(
                  title: '\u5f00\u542f\u97f3\u6548',
                  value: _soundEffectsEnabled,
                  settingKey: 'settings_sound_enabled',
                  onChanged: (value) =>
                      setState(() => _soundEffectsEnabled = value),
                ),
                _SwitchSettingRow(
                  title:
                      '\u7a0b\u5e8f\u542f\u52a8\u540e\uff0c\u81ea\u52a8\u6062\u590d\u4e0a\u6b21\u5c40\u9762',
                  value: _restoreLastPositionOnStartup,
                  settingKey: 'settings_restore_last_position',
                  onChanged: (value) =>
                      setState(() => _restoreLastPositionOnStartup = value),
                ),
                const SizedBox(height: 16),
                _MoveHintDisplayRow(
                  selectedValue: _moveHintDisplayMode,
                  onSelected: (value) =>
                      setState(() => _moveHintDisplayMode = value),
                ),
                const SizedBox(height: 20),
                _SwitchSettingRow(
                  title: '\u9690\u85cf\u5206\u6570',
                  value: _hideScore,
                  settingKey: 'settings_hide_score',
                  onChanged: (value) => setState(() => _hideScore = value),
                ),
                _SwitchSettingRow(
                  title: '\u9690\u85cf\u601d\u8003\u7ec6\u8282',
                  value: _hideThinkingDetails,
                  settingKey: 'settings_hide_thinking_details',
                  onChanged: (value) =>
                      setState(() => _hideThinkingDetails = value),
                ),
                const SizedBox(height: 24),
                _ColorSettingRow(
                  label: '\u5df1\u65b9\u7bad\u5934\u989c\u8272',
                  settingKey: 'own',
                  selectedValue: _arrowColorValues[0],
                  onSelected: (value) => setState(() {
                    _arrowColorValues[0] = value;
                  }),
                ),
                const SizedBox(height: 18),
                _ColorSettingRow(
                  label: '\u5bf9\u65b9\u7bad\u5934\u989c\u8272',
                  settingKey: 'opponent',
                  selectedValue: _arrowColorValues[1],
                  onSelected: (value) => setState(() {
                    _arrowColorValues[1] = value;
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: _save,
                child: const Text('\u4fdd\u5b58\u8bbe\u7f6e'),
              ),
              const SizedBox(width: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('\u53d6\u6d88\u8bbe\u7f6e'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final maxThinkingMoveCount = int.parse(
      _maxThinkingMoveCountController.text.trim(),
    );
    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        multipv: _multipv,
        arrowColorValues: List<int>.unmodifiable(_arrowColorValues),
        soundEffectsEnabled: _soundEffectsEnabled,
        restoreLastPositionOnStartup: _restoreLastPositionOnStartup,
        moveHintDisplayMode: _moveHintDisplayMode,
        hideScore: _hideScore,
        hideThinkingDetails: _hideThinkingDetails,
        maxThinkingMoveCount: maxThinkingMoveCount,
      ),
    );
  }
}

class _MaxThinkingDetailsRow extends StatelessWidget {
  const _MaxThinkingDetailsRow({
    required this.selectedValue,
    required this.onSelected,
  });

  final int selectedValue;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('\u6700\u5927\u601d\u8003\u7ec6\u8282'),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          key: const ValueKey('max_thinking_details_dropdown'),
          initialValue: selectedValue.clamp(1, 6),
          items: [
            for (var value = 1; value <= 6; value += 1)
              DropdownMenuItem(value: value, child: Text('$value')),
          ],
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (value) {
            if (value != null) {
              onSelected(value);
            }
          },
        ),
        const SizedBox(height: 8),
        Text(
          '\u63a7\u5236\u5206\u6790\u65f6\u5f15\u64ce MultiPV \u8f93\u51fa 1-6 \u6761\u601d\u8003\u7ec6\u8282\u3002',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SwitchSettingRow extends StatelessWidget {
  const _SwitchSettingRow({
    required this.title,
    required this.value,
    required this.settingKey,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final String settingKey;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      key: ValueKey(settingKey),
      value: value,
      onChanged: (next) => onChanged(next ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(title),
    );
  }
}

class _MoveHintDisplayRow extends StatelessWidget {
  const _MoveHintDisplayRow({
    required this.selectedValue,
    required this.onSelected,
  });

  final MoveHintDisplayMode selectedValue;
  final ValueChanged<MoveHintDisplayMode> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('\u663e\u793a\u68cb\u6b65\u63d0\u793a'),
        const SizedBox(height: 10),
        DropdownButtonFormField<MoveHintDisplayMode>(
          key: const ValueKey('move_hint_display_dropdown'),
          initialValue: selectedValue,
          items: [
            for (final mode in MoveHintDisplayMode.values)
              DropdownMenuItem(value: mode, child: Text(_moveHintLabel(mode))),
          ],
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (value) {
            if (value != null) {
              onSelected(value);
            }
          },
        ),
      ],
    );
  }
}

class _MaxThinkingMoveCountField extends StatelessWidget {
  const _MaxThinkingMoveCountField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle(
          '\u6700\u5927\u601d\u8003\u7ec6\u8282\u663e\u793a\u62db\u6cd5',
        ),
        const SizedBox(height: 10),
        TextFormField(
          key: const ValueKey('max_thinking_move_count_field'),
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            helperText:
                '\u5141\u8bb8 1-16 \u4e2a\u62db\u6cd5\uff0c\u9ed8\u8ba4 8 \u4e2a\u3002',
          ),
          validator: (value) {
            final parsed = int.tryParse(value?.trim() ?? '');
            if (parsed == null || parsed < 1 || parsed > 16) {
              return '\u8bf7\u8f93\u5165 1-16 \u4e4b\u95f4\u7684\u6574\u6570';
            }
            return null;
          },
        ),
      ],
    );
  }
}

class _ColorSettingRow extends StatelessWidget {
  const _ColorSettingRow({
    required this.label,
    required this.settingKey,
    required this.selectedValue,
    required this.onSelected,
  });

  final String label;
  final String settingKey;
  final int selectedValue;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionTitle(label),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in _arrowColorOptions)
              _ColorSwatchButton(
                settingKey: settingKey,
                value: option.value,
                label: option.label,
                selected: selectedValue == option.value,
                onTap: () => onSelected(option.value),
              ),
          ],
        ),
      ],
    );
  }
}

String _moveHintLabel(MoveHintDisplayMode mode) {
  return switch (mode) {
    MoveHintDisplayMode.always => '\u603b\u662f\u663e\u793a',
    MoveHintDisplayMode.analysisOnly =>
      '\u5206\u6790\u6a21\u5f0f\u65f6\u663e\u793a',
    MoveHintDisplayMode.never => '\u4e0d\u663e\u793a',
  };
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.settingKey,
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String settingKey;
  final int value;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(_opaqueColorValue(value));

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: ValueKey('${settingKey}_arrow_color_${_hex(value)}'),
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const SizedBox.square(dimension: 24),
                ),
                const SizedBox(width: 8),
                Text(label),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowColorOption {
  const _ArrowColorOption(this.label, this.value);

  final String label;
  final int value;
}

const _arrowColorOptions = [
  _ArrowColorOption('\u7eff\u8272', 0xFF2E7D32),
  _ArrowColorOption('\u84dd\u8272', 0xFF1D4ED8),
  _ArrowColorOption('\u6a59\u8272', 0xFFF59E0B),
  _ArrowColorOption('\u7ea2\u8272', 0xFFEF4444),
  _ArrowColorOption('\u7d2b\u8272', 0xFF7C3AED),
  _ArrowColorOption('\u9752\u8272', 0xFF0891B2),
];

String _hex(int value) {
  return '0x${value.toRadixString(16).padLeft(8, '0')}';
}

int _opaqueColorValue(int value) {
  return 0xFF000000 | (value & 0x00FFFFFF);
}

List<int> _normalizedArrowColors(List<int> values) {
  final normalized = [
    for (final value in values.take(2)) _opaqueColorValue(value),
  ];
  while (normalized.length < 2) {
    normalized.add(defaultArrowColorValues[normalized.length]);
  }
  return normalized;
}
