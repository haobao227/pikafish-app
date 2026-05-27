import 'package:flutter/material.dart';

import '../domain/app_settings.dart';

class OtherSettingsScreen extends StatefulWidget {
  const OtherSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<OtherSettingsScreen> createState() => _OtherSettingsScreenState();
}

class _OtherSettingsScreenState extends State<OtherSettingsScreen> {
  late final List<int> _arrowColorValues = List<int>.of(
    widget.initialSettings.arrowColorValues,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('\u5176\u4ed6\u8bbe\u7f6e')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            _ColorSettingRow(
              label: '\u4e00\u9009\u7bad\u5934\u989c\u8272',
              rank: 1,
              selectedValue: _arrowColorValues[0],
              onSelected: (value) => setState(() {
                _arrowColorValues[0] = value;
              }),
            ),
            const SizedBox(height: 18),
            _ColorSettingRow(
              label: '\u4e8c\u9009\u7bad\u5934\u989c\u8272',
              rank: 2,
              selectedValue: _arrowColorValues[1],
              onSelected: (value) => setState(() {
                _arrowColorValues[1] = value;
              }),
            ),
            const SizedBox(height: 18),
            _ColorSettingRow(
              label: '\u4e09\u9009\u7bad\u5934\u989c\u8272',
              rank: 3,
              selectedValue: _arrowColorValues[2],
              onSelected: (value) => setState(() {
                _arrowColorValues[2] = value;
              }),
            ),
          ],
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
    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        arrowColorValues: List<int>.unmodifiable(_arrowColorValues),
      ),
    );
  }
}

class _ColorSettingRow extends StatelessWidget {
  const _ColorSettingRow({
    required this.label,
    required this.rank,
    required this.selectedValue,
    required this.onSelected,
  });

  final String label;
  final int rank;
  final int selectedValue;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in _arrowColorOptions)
              _ColorSwatchButton(
                rank: rank,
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

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.rank,
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int rank;
  final int value;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(value);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: ValueKey('arrow_color_${rank}_${_hex(value)}'),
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
  _ArrowColorOption('\u7eff\u8272', 0xAA2E7D32),
  _ArrowColorOption('\u84dd\u8272', 0xAA1D4ED8),
  _ArrowColorOption('\u6a59\u8272', 0xAAF59E0B),
  _ArrowColorOption('\u7ea2\u8272', 0xAAEF4444),
  _ArrowColorOption('\u7d2b\u8272', 0xAA7C3AED),
  _ArrowColorOption('\u9752\u8272', 0xAA0891B2),
];

String _hex(int value) {
  return '0x${value.toRadixString(16).padLeft(8, '0')}';
}
