import 'package:flutter/material.dart';

import '../../common/presentation/app_ui.dart';
import '../../settings/domain/app_settings.dart';

class EngineLocalSettingsSection extends StatelessWidget {
  const EngineLocalSettingsSection({
    super.key,
    required this.threads,
    required this.hashMb,
    required this.moveTimeSeconds,
    required this.maxDepth,
    required this.ponder,
    required this.onThreadsChanged,
    required this.onHashMbChanged,
    required this.onMoveTimeSecondsChanged,
    required this.onMaxDepthChanged,
    required this.onPonderChanged,
    required this.assetStatusLabel,
    required this.assetVersionLabel,
    this.assetBusy = false,
    this.onDownloadAsset,
    this.onDeleteAsset,
    this.onVerifyAsset,
  });

  final int threads;
  final int hashMb;
  final int moveTimeSeconds;
  final int maxDepth;
  final bool ponder;
  final ValueChanged<int> onThreadsChanged;
  final ValueChanged<int> onHashMbChanged;
  final ValueChanged<int> onMoveTimeSecondsChanged;
  final ValueChanged<int> onMaxDepthChanged;
  final ValueChanged<bool> onPonderChanged;
  final String assetStatusLabel;
  final String assetVersionLabel;
  final bool assetBusy;
  final VoidCallback? onDownloadAsset;
  final VoidCallback? onDeleteAsset;
  final VoidCallback? onVerifyAsset;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('本地引擎资源（下载皮卡鱼开源软件为本地引擎）'),
        const SizedBox(height: 12),
        Text('资源状态：$assetStatusLabel'),
        const SizedBox(height: 8),
        Text('资源版本：$assetVersionLabel'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: assetBusy ? null : onDownloadAsset,
              child: const Text('下载资源'),
            ),
            OutlinedButton(
              onPressed: assetBusy ? null : onDeleteAsset,
              child: const Text('删除本地资源'),
            ),
            OutlinedButton(
              onPressed: assetBusy ? null : onVerifyAsset,
              child: const Text('重新校验'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const AppSectionTitle('本地引擎性能'),
        const SizedBox(height: 12),
        _SegmentedIntSetting(
          title: '线程数',
          settingKey: 'local_engine_threads',
          selectedValue: threads,
          options: _intOptions(localEngineThreadOptions),
          onSelected: onThreadsChanged,
        ),
        const SizedBox(height: 18),
        _SegmentedIntSetting(
          title: 'Hash',
          settingKey: 'local_engine_hash_mb',
          selectedValue: hashMb,
          options: _intOptions(
            localEngineHashMbOptions,
            labelBuilder: (value) => '$value MB',
          ),
          onSelected: onHashMbChanged,
        ),
        const SizedBox(height: 18),
        _SegmentedIntSetting(
          title: '单次分析时间',
          settingKey: 'local_engine_move_time_seconds',
          selectedValue: moveTimeSeconds,
          options: _intOptions(
            localEngineMoveTimeSecondsOptions,
            labelBuilder: (value) => value == 0 ? '持续' : '$value秒',
          ),
          onSelected: onMoveTimeSecondsChanged,
        ),
        const SizedBox(height: 18),
        _SegmentedIntSetting(
          title: '最大深度',
          settingKey: 'local_engine_max_depth',
          selectedValue: maxDepth,
          options: _intOptions(
            localEngineMaxDepthOptions,
            labelBuilder: (value) => value == 0 ? '不限制' : '$value',
          ),
          onSelected: onMaxDepthChanged,
        ),
        const SizedBox(height: 18),
        SwitchListTile.adaptive(
          key: const ValueKey('local_engine_ponder'),
          contentPadding: EdgeInsets.zero,
          title: const Text('后台思考（Ponder）'),
          subtitle: const Text('开启后会向本地引擎打开 Ponder 选项，可能增加手机发热和耗电。'),
          value: ponder,
          onChanged: onPonderChanged,
        ),
      ],
    );
  }
}

class _SegmentedIntSetting extends StatelessWidget {
  const _SegmentedIntSetting({
    required this.title,
    required this.settingKey,
    required this.selectedValue,
    required this.options,
    required this.onSelected,
  });

  final String title;
  final String settingKey;
  final int selectedValue;
  final List<_IntOption> options;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            showSelectedIcon: true,
            segments: [
              for (final option in options)
                ButtonSegment(
                  value: option.value,
                  label: Text(
                    option.label,
                    key: ValueKey('${settingKey}_${option.value}'),
                  ),
                ),
            ],
            selected: {selectedValue},
            onSelectionChanged: (selection) => onSelected(selection.single),
          ),
        ),
      ],
    );
  }
}

class _IntOption {
  const _IntOption(this.value, this.label);

  final int value;
  final String label;
}

List<_IntOption> _intOptions(
  List<int> values, {
  String Function(int value)? labelBuilder,
}) {
  return [
    for (final value in values)
      _IntOption(value, labelBuilder?.call(value) ?? '$value'),
  ];
}
