import 'package:flutter/material.dart';

import '../domain/engine_play_settings.dart';

class EngineOnlineSettingsSection extends StatelessWidget {
  const EngineOnlineSettingsSection({
    super.key,
    required this.difficultyType,
    required this.onDifficultyTypeChanged,
    required this.maxMoveTimeController,
    required this.useOpeningMoveTime,
    required this.onUseOpeningMoveTimeChanged,
    required this.openingMoveCountController,
    required this.openingMoveTimeController,
    required this.useLateMoveTime,
    required this.onUseLateMoveTimeChanged,
    required this.lateMoveAfterMinutesController,
    required this.lateMoveTimeController,
    required this.backgroundThinking,
    required this.onBackgroundThinkingChanged,
    required this.backgroundThinkingAfterBookOnly,
    required this.onBackgroundThinkingAfterBookOnlyChanged,
    required this.engineStartupWaitController,
  });

  final EngineDifficultyType difficultyType;
  final ValueChanged<EngineDifficultyType> onDifficultyTypeChanged;
  final TextEditingController maxMoveTimeController;
  final bool useOpeningMoveTime;
  final ValueChanged<bool> onUseOpeningMoveTimeChanged;
  final TextEditingController openingMoveCountController;
  final TextEditingController openingMoveTimeController;
  final bool useLateMoveTime;
  final ValueChanged<bool> onUseLateMoveTimeChanged;
  final TextEditingController lateMoveAfterMinutesController;
  final TextEditingController lateMoveTimeController;
  final bool backgroundThinking;
  final ValueChanged<bool> onBackgroundThinkingChanged;
  final bool backgroundThinkingAfterBookOnly;
  final ValueChanged<bool> onBackgroundThinkingAfterBookOnlyChanged;
  final TextEditingController engineStartupWaitController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(text: '线上引擎设置'),
        const SizedBox(height: 12),
        DropdownButtonFormField<EngineDifficultyType>(
          key: const ValueKey('engine_difficulty_type'),
          initialValue: difficultyType,
          decoration: const InputDecoration(
            labelText: '难度类型',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final type in EngineDifficultyType.values)
              DropdownMenuItem(
                value: type,
                child: Text(difficultyTypeLabel(type)),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              onDifficultyTypeChanged(value);
            }
          },
        ),
        const SizedBox(height: 12),
        _OutlinedGroup(
          child: Row(
            children: [
              const Expanded(child: Text('每步最长思考时间')),
              SizedBox(
                width: 88,
                child: SecondsField(
                  key: const ValueKey('engine_max_move_time'),
                  controller: maxMoveTimeController,
                  label: '',
                ),
              ),
              const SizedBox(width: 8),
              const Text('秒'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _InlineTimingRow(
          enabled: useOpeningMoveTime,
          onChanged: onUseOpeningMoveTimeChanged,
          prefix: '前',
          countController: openingMoveCountController,
          middle: '回合使用步时',
          secondsController: openingMoveTimeController,
        ),
        const SizedBox(height: 8),
        _InlineTimingRow(
          enabled: useLateMoveTime,
          onChanged: onUseLateMoveTimeChanged,
          prefix: '局时',
          countController: lateMoveAfterMinutesController,
          middle: '分钟后使用步时',
          secondsController: lateMoveTimeController,
        ),
        const SizedBox(height: 24),
        Text(
          '出招间隔用来模拟纯人走棋，但可能会降低棋力。\n（尤其是下快棋时），请谨慎使用。',
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          value: backgroundThinking,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text('启用后台思考'),
          subtitle: const Text(
            '注意，后台思考在对方走棋的时候也会耗费 CPU，可能会导致被连线界面刷新不及时，进而造成连线不稳定！',
          ),
          onChanged: (value) => onBackgroundThinkingChanged(value ?? false),
        ),
        CheckboxListTile(
          value: backgroundThinkingAfterBookOnly,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text('仅在开局库无招数后才使用后台思考'),
          onChanged: (value) {
            onBackgroundThinkingAfterBookOnlyChanged(value ?? false);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(child: Text('引擎启动时,最长等待时间')),
            SizedBox(
              width: 92,
              child: SecondsField(
                key: const ValueKey('engine_startup_wait'),
                controller: engineStartupWaitController,
                label: '',
              ),
            ),
            const SizedBox(width: 8),
            const Text('秒'),
          ],
        ),
      ],
    );
  }
}

class SecondsField extends StatelessWidget {
  const SecondsField({
    super.key,
    required this.controller,
    required this.label,
  });

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label.isEmpty ? null : label,
        border: const OutlineInputBorder(),
      ),
      validator: validatePositiveSeconds,
    );
  }
}

String difficultyTypeLabel(EngineDifficultyType type) {
  return switch (type) {
    EngineDifficultyType.fixedMoveTimeOrDepth => '固定 步时/深度',
    EngineDifficultyType.maxMoveTime => '每步最长思考时间',
    EngineDifficultyType.gameTimePlaceholder => '局时(占位)',
    EngineDifficultyType.scoreTimePlaceholder => '分数步时(占位)',
  };
}

String? validatePositiveSeconds(String? value) {
  final parsed = double.tryParse(value?.trim() ?? '');
  if (parsed == null || parsed < 0) {
    return '请输入大于等于 0 的秒数';
  }
  return null;
}

class _InlineTimingRow extends StatelessWidget {
  const _InlineTimingRow({
    required this.enabled,
    required this.onChanged,
    required this.prefix,
    required this.countController,
    required this.middle,
    required this.secondsController,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;
  final String prefix;
  final TextEditingController countController;
  final String middle;
  final TextEditingController secondsController;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Checkbox(
          value: enabled,
          onChanged: (value) => onChanged(value ?? false),
        ),
        Text(prefix),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: TextFormField(
            controller: countController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            validator: _validatePositiveInteger,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(middle)),
        const SizedBox(width: 8),
        SizedBox(
          width: 88,
          child: SecondsField(controller: secondsController, label: ''),
        ),
        const SizedBox(width: 4),
        const Text('秒每步'),
      ],
    );
  }
}

class _OutlinedGroup extends StatelessWidget {
  const _OutlinedGroup({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.titleMedium);
  }
}

String? _validatePositiveInteger(String? value) {
  final parsed = int.tryParse(value?.trim() ?? '');
  if (parsed == null || parsed <= 0) {
    return '请输入大于 0 的整数';
  }
  return null;
}
