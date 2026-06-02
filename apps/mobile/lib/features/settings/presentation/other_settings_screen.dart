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
    _normalizedArrowColors(widget.initialSettings.arrowColorValues),
  );
  late var _multipv = widget.initialSettings.multipv;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('\u5176\u4ed6\u8bbe\u7f6e')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            _CandidateCountRow(
              selectedValue: _multipv,
              onSelected: (value) => setState(() => _multipv = value),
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
        multipv: _multipv,
        arrowColorValues: List<int>.unmodifiable(_arrowColorValues),
      ),
    );
  }
}

class _CandidateCountRow extends StatelessWidget {
  const _CandidateCountRow({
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
        Text(
          '\u5019\u9009\u62db\u6570\u91cf',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 1,
              label: Text('1', key: ValueKey('candidate_line_count_1')),
              icon: Icon(Icons.looks_one_outlined),
            ),
            ButtonSegment(
              value: 2,
              label: Text('2', key: ValueKey('candidate_line_count_2')),
              icon: Icon(Icons.looks_two_outlined),
            ),
            ButtonSegment(
              value: 3,
              label: Text('3', key: ValueKey('candidate_line_count_3')),
              icon: Icon(Icons.looks_3_outlined),
            ),
          ],
          selected: {selectedValue.clamp(1, 3)},
          onSelectionChanged: (selection) => onSelected(selection.single),
        ),
        const SizedBox(height: 8),
        Text(
          '\u63a7\u5236\u5206\u6790\u65f6\u670d\u52a1\u7aef MultiPV \u8f93\u51fa 1-3 \u6761\u5019\u9009\u62db\u3002',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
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
