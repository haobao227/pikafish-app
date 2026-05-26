import 'package:flutter/material.dart';

import '../domain/engine_play_settings.dart';

class EngineSettingsScreen extends StatefulWidget {
  const EngineSettingsScreen({super.key, required this.initialSettings});

  final EnginePlaySettings initialSettings;

  @override
  State<EngineSettingsScreen> createState() => _EngineSettingsScreenState();
}

class _EngineSettingsScreenState extends State<EngineSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late var _difficultyType = widget.initialSettings.difficultyType;
  late var _useOpeningMoveTime = widget.initialSettings.useOpeningMoveTime;
  late var _useLateMoveTime = widget.initialSettings.useLateMoveTime;
  late var _backgroundThinking = widget.initialSettings.backgroundThinking;
  late var _backgroundThinkingAfterBookOnly =
      widget.initialSettings.backgroundThinkingAfterBookOnly;
  late final TextEditingController _maxMoveTimeController;
  late final TextEditingController _openingMoveCountController;
  late final TextEditingController _openingMoveTimeController;
  late final TextEditingController _lateMoveAfterMinutesController;
  late final TextEditingController _lateMoveTimeController;
  late final TextEditingController _engineStartupWaitController;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialSettings;
    _maxMoveTimeController = TextEditingController(
      text: _secondsText(settings.maxMoveTime),
    );
    _openingMoveCountController = TextEditingController(
      text: settings.openingMoveCount.toString(),
    );
    _openingMoveTimeController = TextEditingController(
      text: _secondsText(settings.openingMoveTime),
    );
    _lateMoveAfterMinutesController = TextEditingController(
      text: settings.lateMoveAfterMinutes.toString(),
    );
    _lateMoveTimeController = TextEditingController(
      text: _secondsText(settings.lateMoveTime),
    );
    _engineStartupWaitController = TextEditingController(
      text: _secondsText(settings.engineStartupWait),
    );
  }

  @override
  void dispose() {
    _maxMoveTimeController.dispose();
    _openingMoveCountController.dispose();
    _openingMoveTimeController.dispose();
    _lateMoveAfterMinutesController.dispose();
    _lateMoveTimeController.dispose();
    _engineStartupWaitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('\u5f15\u64ce\u8bbe\u7f6e')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              const Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: null,
                  child: Text('\u6dfb\u52a0/\u5220\u9664 \u5f15\u64ce'),
                ),
              ),
              const SizedBox(height: 16),
              const _SectionTitle(text: '\u96be\u5ea6\u8bbe\u7f6e'),
              const SizedBox(height: 12),
              DropdownButtonFormField<EngineDifficultyType>(
                key: const ValueKey('engine_difficulty_type'),
                initialValue: _difficultyType,
                decoration: const InputDecoration(
                  labelText: '\u96be\u5ea6\u7c7b\u578b',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final type in EngineDifficultyType.values)
                    DropdownMenuItem(
                      value: type,
                      child: Text(_difficultyTypeLabel(type)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _difficultyType = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              _OutlinedGroup(
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4',
                      ),
                    ),
                    SizedBox(
                      width: 88,
                      child: _SecondsField(
                        key: const ValueKey('engine_max_move_time'),
                        controller: _maxMoveTimeController,
                        label: '',
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text('\u79d2'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _InlineTimingRow(
                enabled: _useOpeningMoveTime,
                onChanged: (value) {
                  setState(() => _useOpeningMoveTime = value ?? false);
                },
                prefix: '\u524d',
                countController: _openingMoveCountController,
                middle: '\u56de\u5408\u4f7f\u7528\u6b65\u65f6',
                secondsController: _openingMoveTimeController,
              ),
              const SizedBox(height: 8),
              _InlineTimingRow(
                enabled: _useLateMoveTime,
                onChanged: (value) {
                  setState(() => _useLateMoveTime = value ?? false);
                },
                prefix: '\u5c40\u65f6',
                countController: _lateMoveAfterMinutesController,
                middle: '\u5206\u949f\u540e\u4f7f\u7528\u6b65\u65f6',
                secondsController: _lateMoveTimeController,
              ),
              const SizedBox(height: 24),
              Text(
                '\u51fa\u62db\u95f4\u9694\u7528\u6765\u6a21\u62df\u7eaf\u4eba\u8d70\u68cb\uff0c\u4f46\u53ef\u80fd\u4f1a\u964d\u4f4e\u68cb\u529b\u3002\n\uff08\u5c24\u5176\u662f\u4e0b\u5feb\u68cb\u65f6\uff09\uff0c\u8bf7\u8c28\u614e\u4f7f\u7528\u3002',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              CheckboxListTile(
                value: _backgroundThinking,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text('\u542f\u7528\u540e\u53f0\u601d\u8003'),
                subtitle: const Text(
                  '\u6ce8\u610f\uff0c\u540e\u53f0\u601d\u8003\u5728\u5bf9\u65b9\u8d70\u68cb\u7684\u65f6\u5019\u4e5f\u4f1a\u8017\u8d39 CPU\uff0c\u53ef\u80fd\u4f1a\u5bfc\u81f4\u88ab\u8fde\u7ebf\u754c\u9762\u5237\u65b0\u4e0d\u53ca\u65f6\uff0c\u8fdb\u800c\u9020\u6210\u8fde\u7ebf\u4e0d\u7a33\u5b9a\uff01',
                ),
                onChanged: (value) {
                  setState(() => _backgroundThinking = value ?? false);
                },
              ),
              CheckboxListTile(
                value: _backgroundThinkingAfterBookOnly,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  '\u4ec5\u5728\u5f00\u5c40\u5e93\u65e0\u62db\u6570\u540e\u624d\u4f7f\u7528\u540e\u53f0\u601d\u8003',
                ),
                onChanged: (value) {
                  setState(
                    () => _backgroundThinkingAfterBookOnly = value ?? false,
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '\u5f15\u64ce\u542f\u52a8\u65f6,\u6700\u957f\u7b49\u5f85\u65f6\u95f4',
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: _SecondsField(
                      key: const ValueKey('engine_startup_wait'),
                      controller: _engineStartupWaitController,
                      label: '',
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('\u79d2'),
                ],
              ),
            ],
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
    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        difficultyType: _difficultyType,
        maxMoveTime: _secondsDuration(_maxMoveTimeController.text),
        useOpeningMoveTime: _useOpeningMoveTime,
        openingMoveCount: int.parse(_openingMoveCountController.text.trim()),
        openingMoveTime: _secondsDuration(_openingMoveTimeController.text),
        useLateMoveTime: _useLateMoveTime,
        lateMoveAfterMinutes: int.parse(
          _lateMoveAfterMinutesController.text.trim(),
        ),
        lateMoveTime: _secondsDuration(_lateMoveTimeController.text),
        backgroundThinking: _backgroundThinking,
        backgroundThinkingAfterBookOnly: _backgroundThinkingAfterBookOnly,
        engineStartupWait: _secondsDuration(_engineStartupWaitController.text),
      ),
    );
  }

  static String _difficultyTypeLabel(EngineDifficultyType type) {
    return switch (type) {
      EngineDifficultyType.fixedMoveTimeOrDepth =>
        '\u56fa\u5b9a \u6b65\u65f6/\u6df1\u5ea6',
      EngineDifficultyType.maxMoveTime =>
        '\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4',
      EngineDifficultyType.gameTimePlaceholder => '\u5c40\u65f6(\u5360\u4f4d)',
      EngineDifficultyType.scoreTimePlaceholder =>
        '\u5206\u6570\u6b65\u65f6(\u5360\u4f4d)',
    };
  }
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
  final ValueChanged<bool?> onChanged;
  final String prefix;
  final TextEditingController countController;
  final String middle;
  final TextEditingController secondsController;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Checkbox(value: enabled, onChanged: onChanged),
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
          child: _SecondsField(controller: secondsController, label: ''),
        ),
        const SizedBox(width: 4),
        const Text('\u79d2\u6bcf\u6b65'),
      ],
    );
  }
}

class _SecondsField extends StatelessWidget {
  const _SecondsField({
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
      validator: _validatePositiveSeconds,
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
    return '\u8bf7\u8f93\u5165\u5927\u4e8e 0 \u7684\u6574\u6570';
  }
  return null;
}

String? _validatePositiveSeconds(String? value) {
  final parsed = double.tryParse(value?.trim() ?? '');
  if (parsed == null || parsed < 0) {
    return '\u8bf7\u8f93\u5165\u5927\u4e8e\u7b49\u4e8e 0 \u7684\u79d2\u6570';
  }
  return null;
}

Duration _secondsDuration(String value) {
  final parsed = double.parse(value.trim());
  return Duration(milliseconds: (parsed * 1000).round());
}

String _secondsText(Duration duration) {
  final seconds = duration.inMilliseconds / 1000;
  if (seconds == seconds.roundToDouble()) {
    return seconds.toStringAsFixed(0);
  }
  return seconds.toString();
}
