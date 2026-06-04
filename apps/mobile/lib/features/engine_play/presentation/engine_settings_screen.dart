import 'package:flutter/material.dart';

import '../../settings/domain/app_settings.dart';
import 'engine_local_settings_section.dart';
import 'engine_online_settings_section.dart';

class EngineSettingsScreen extends StatefulWidget {
  const EngineSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<EngineSettingsScreen> createState() => _EngineSettingsScreenState();
}

class _EngineSettingsScreenState extends State<EngineSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late var _analysisSource = widget.initialSettings.analysisSource;
  late var _multipv = _selectedValue(widget.initialSettings.multipv, [
    1,
    2,
    3,
  ], 3);
  late var _localThreads = _selectedValue(
    widget.initialSettings.engineThreads,
    [1, 2, 4],
    1,
  );
  late var _localHashMb = _selectedValue(widget.initialSettings.engineHashMb, [
    16,
    32,
    64,
    128,
    256,
  ], 64);
  late var _localMoveTimeSeconds = _selectedValue(
    widget.initialSettings.localMoveTimeSeconds,
    [0, 1, 2, 5, 10],
    2,
  );
  late var _localMaxDepth = _selectedValue(
    widget.initialSettings.localMaxDepth,
    [0, 8, 12, 16, 20, 24],
    16,
  );
  late var _localPonder = widget.initialSettings.localPonder;
  late var _difficultyType =
      widget.initialSettings.enginePlaySettings.difficultyType;
  late var _useOpeningMoveTime =
      widget.initialSettings.enginePlaySettings.useOpeningMoveTime;
  late var _useLateMoveTime =
      widget.initialSettings.enginePlaySettings.useLateMoveTime;
  late var _backgroundThinking =
      widget.initialSettings.enginePlaySettings.backgroundThinking;
  late var _backgroundThinkingAfterBookOnly =
      widget.initialSettings.enginePlaySettings.backgroundThinkingAfterBookOnly;
  late final TextEditingController _maxMoveTimeController;
  late final TextEditingController _openingMoveCountController;
  late final TextEditingController _openingMoveTimeController;
  late final TextEditingController _lateMoveAfterMinutesController;
  late final TextEditingController _lateMoveTimeController;
  late final TextEditingController _engineStartupWaitController;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialSettings.enginePlaySettings;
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
      appBar: AppBar(title: const Text('引擎切换')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              const _SectionTitle(text: '分析来源'),
              const SizedBox(height: 12),
              SegmentedButton<AnalysisSource>(
                segments: const [
                  ButtonSegment(
                    value: AnalysisSource.online,
                    icon: Icon(Icons.cloud_outlined),
                    label: Text('线上引擎'),
                  ),
                  ButtonSegment(
                    value: AnalysisSource.local,
                    icon: Icon(Icons.phone_android_outlined),
                    label: Text('本地引擎'),
                  ),
                ],
                selected: {_analysisSource},
                onSelectionChanged: (selection) {
                  setState(() => _analysisSource = selection.single);
                },
              ),
              const SizedBox(height: 24),
              if (_analysisSource.isOnline)
                _onlineSettings()
              else
                _localSettings(),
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
              OutlinedButton(onPressed: _save, child: const Text('保存设置')),
              const SizedBox(width: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('取消设置'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _onlineSettings() {
    return EngineOnlineSettingsSection(
      difficultyType: _difficultyType,
      onDifficultyTypeChanged: (value) {
        setState(() => _difficultyType = value);
      },
      maxMoveTimeController: _maxMoveTimeController,
      useOpeningMoveTime: _useOpeningMoveTime,
      onUseOpeningMoveTimeChanged: (value) {
        setState(() => _useOpeningMoveTime = value);
      },
      openingMoveCountController: _openingMoveCountController,
      openingMoveTimeController: _openingMoveTimeController,
      useLateMoveTime: _useLateMoveTime,
      onUseLateMoveTimeChanged: (value) {
        setState(() => _useLateMoveTime = value);
      },
      lateMoveAfterMinutesController: _lateMoveAfterMinutesController,
      lateMoveTimeController: _lateMoveTimeController,
      backgroundThinking: _backgroundThinking,
      onBackgroundThinkingChanged: (value) {
        setState(() => _backgroundThinking = value);
      },
      backgroundThinkingAfterBookOnly: _backgroundThinkingAfterBookOnly,
      onBackgroundThinkingAfterBookOnlyChanged: (value) {
        setState(() => _backgroundThinkingAfterBookOnly = value);
      },
      engineStartupWaitController: _engineStartupWaitController,
    );
  }

  Widget _localSettings() {
    return EngineLocalSettingsSection(
      threads: _localThreads,
      hashMb: _localHashMb,
      moveTimeSeconds: _localMoveTimeSeconds,
      maxDepth: _localMaxDepth,
      multipv: _multipv,
      ponder: _localPonder,
      onThreadsChanged: (value) => setState(() => _localThreads = value),
      onHashMbChanged: (value) => setState(() => _localHashMb = value),
      onMoveTimeSecondsChanged: (value) {
        setState(() => _localMoveTimeSeconds = value);
      },
      onMaxDepthChanged: (value) => setState(() => _localMaxDepth = value),
      onMultipvChanged: (value) => setState(() => _multipv = value),
      onPonderChanged: (value) => setState(() => _localPonder = value),
    );
  }

  void _save() {
    if (_analysisSource.isOnline && !_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        analysisSource: _analysisSource,
        multipv: _multipv,
        engineThreads: _localThreads,
        engineHashMb: _localHashMb,
        localMoveTimeSeconds: _localMoveTimeSeconds,
        localMaxDepth: _localMaxDepth,
        localPonder: _localPonder,
        enginePlaySettings: _analysisSource.isOnline
            ? widget.initialSettings.enginePlaySettings.copyWith(
                difficultyType: _difficultyType,
                maxMoveTime: _secondsDuration(_maxMoveTimeController.text),
                useOpeningMoveTime: _useOpeningMoveTime,
                openingMoveCount: int.parse(
                  _openingMoveCountController.text.trim(),
                ),
                openingMoveTime: _secondsDuration(
                  _openingMoveTimeController.text,
                ),
                useLateMoveTime: _useLateMoveTime,
                lateMoveAfterMinutes: int.parse(
                  _lateMoveAfterMinutesController.text.trim(),
                ),
                lateMoveTime: _secondsDuration(_lateMoveTimeController.text),
                backgroundThinking: _backgroundThinking,
                backgroundThinkingAfterBookOnly:
                    _backgroundThinkingAfterBookOnly,
                engineStartupWait: _secondsDuration(
                  _engineStartupWaitController.text,
                ),
              )
            : widget.initialSettings.enginePlaySettings,
      ),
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

int _selectedValue(int value, List<int> allowedValues, int fallback) {
  return allowedValues.contains(value) ? value : fallback;
}
