import 'package:flutter/material.dart';

import '../../common/presentation/app_ui.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/opening_book_settings.dart';

class OpeningBookSettingsScreen extends StatefulWidget {
  const OpeningBookSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<OpeningBookSettingsScreen> createState() =>
      _OpeningBookSettingsScreenState();
}

class _OpeningBookSettingsScreenState extends State<OpeningBookSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late var _settings = widget.initialSettings.openingBookSettings;
  late final TextEditingController _cloudBookUrlController =
      TextEditingController(text: _settings.cloudBookUrl);
  late final TextEditingController _timeoutSecondsController =
      TextEditingController(text: _settings.timeoutSeconds.toString());
  late final TextEditingController _outOfBookPlyLimitController =
      TextEditingController(text: _settings.outOfBookPlyLimit.toString());

  @override
  void dispose() {
    _cloudBookUrlController.dispose();
    _timeoutSecondsController.dispose();
    _outOfBookPlyLimitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('开局库设置')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              const AppSectionTitle('云库'),
              _SwitchSettingRow(
                title: '使用云引擎开局库',
                value: _settings.useCloudEngineOpeningBook,
                onChanged: (value) => _update(
                  _settings.copyWith(useCloudEngineOpeningBook: value),
                ),
              ),
              _SwitchSettingRow(
                title: '使用云库',
                value: _settings.useCloudBook,
                onChanged: (value) =>
                    _update(_settings.copyWith(useCloudBook: value)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('opening_book_cloud_url'),
                controller: _cloudBookUrlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: '云库地址',
                  border: OutlineInputBorder(),
                ),
                validator: _validateCloudBookUrl,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('opening_book_timeout_seconds'),
                controller: _timeoutSecondsController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: '超时(秒)',
                  border: OutlineInputBorder(),
                  helperText: '允许 1-30 秒，默认 2 秒。',
                ),
                validator: _validateTimeoutSeconds,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('opening_book_out_of_book_ply_limit'),
                controller: _outOfBookPlyLimitController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: '脱谱步数',
                  border: OutlineInputBorder(),
                  helperText: '0 表示不查常规云库，默认 5 步。',
                ),
                validator: _validateOutOfBookPlyLimit,
              ),
              const SizedBox(height: 20),
              _SwitchSettingRow(
                title: '使用云库常规招法',
                value: _settings.useKnownMoves,
                onChanged: (value) =>
                    _update(_settings.copyWith(useKnownMoves: value)),
              ),
              _SwitchSettingRow(
                title: '使用云库残局库',
                value: _settings.useEndgameBook,
                onChanged: (value) =>
                    _update(_settings.copyWith(useEndgameBook: value)),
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

  void _update(OpeningBookSettings settings) {
    setState(() => _settings = settings);
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final timeoutSeconds = int.parse(_timeoutSecondsController.text.trim());
    final outOfBookPlyLimit = int.parse(
      _outOfBookPlyLimitController.text.trim(),
    );
    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        openingBookSettings: _settings.copyWith(
          cloudBookUrl: _cloudBookUrlController.text.trim(),
          timeoutSeconds: timeoutSeconds,
          outOfBookPlyLimit: outOfBookPlyLimit,
        ),
      ),
    );
  }

  String? _validateCloudBookUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return '云库地址必须是 http 或 https 地址';
    }
    return null;
  }

  String? _validateTimeoutSeconds(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 1 || parsed > 30) {
      return '请输入 1-30 之间的整数';
    }
    return null;
  }

  String? _validateOutOfBookPlyLimit(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0 || parsed > 200) {
      return '请输入 0-200 之间的整数';
    }
    return null;
  }
}

class _SwitchSettingRow extends StatelessWidget {
  const _SwitchSettingRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (value) => onChanged(value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(title),
    );
  }
}
