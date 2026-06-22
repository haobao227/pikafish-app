import 'package:flutter/material.dart';

import '../data/user_key_repository.dart';
import '../domain/app_settings.dart';

class AnalysisSettingsScreen extends StatefulWidget {
  const AnalysisSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<AnalysisSettingsScreen> createState() => _AnalysisSettingsScreenState();
}

class _AnalysisSettingsScreenState extends State<AnalysisSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _serverUrlController;
  late final TextEditingController _accessKeyController;
  late final TextEditingController _engineThreadsController;
  late final TextEditingController _engineHashMbController;
  late var _multipv = widget.initialSettings.multipv;
  var _checkingKey = false;
  String? _keyCheckMessage;
  var _keyCheckOk = false;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialSettings;
    _serverUrlController = TextEditingController(text: settings.serverUrl);
    _accessKeyController = TextEditingController(text: settings.accessKey);
    _engineThreadsController = TextEditingController(
      text: settings.engineThreads.toString(),
    );
    _engineHashMbController = TextEditingController(
      text: settings.engineHashMb.toString(),
    );
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _accessKeyController.dispose();
    _engineThreadsController.dispose();
    _engineHashMbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('\u8054\u7f51\u6ce8\u518c'),
        actions: [
          TextButton(onPressed: _save, child: const Text('\u4fdd\u5b58')),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              const _SectionTitle(text: '\u8054\u7f51\u6ce8\u518c'),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('settings_server_url'),
                controller: _serverUrlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: '\u670d\u52a1\u5668\u5730\u5740',
                  border: OutlineInputBorder(),
                ),
                validator: _validateServerUrl,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('settings_access_key'),
                controller: _accessKeyController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: '用户 Key',
                  border: OutlineInputBorder(),
                ),
                validator: _validateAccessKey,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _checkingKey ? null : _checkUserKey,
                    icon: _checkingKey
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: Text(_checkingKey ? '校验中' : '校验 Key'),
                  ),
                  const SizedBox(width: 12),
                  if (_keyCheckMessage != null)
                    Expanded(
                      child: Text(
                        _keyCheckMessage!,
                        style: TextStyle(
                          color: _keyCheckOk
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const _SectionTitle(text: '\u5019\u9009\u62db\u5206\u6790'),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 1,
                    icon: Icon(Icons.looks_one_outlined),
                    label: Text('\u5355\u4e00\u6700\u4f73\u62db'),
                  ),
                  ButtonSegment(
                    value: 3,
                    icon: Icon(Icons.format_list_numbered_outlined),
                    label: Text('\u591a\u5019\u9009\u62db'),
                  ),
                ],
                selected: {_multipv == 1 ? 1 : 3},
                onSelectionChanged: (selection) {
                  setState(() => _multipv = selection.single);
                },
              ),
              const SizedBox(height: 24),
              const _SectionTitle(text: '\u5f15\u64ce\u53c2\u6570'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('settings_threads'),
                      controller: _engineThreadsController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Threads',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          _validatePositiveInteger(value, 'Threads'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('settings_hash_mb'),
                      controller: _engineHashMbController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Hash MB',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          _validatePositiveInteger(value, 'Hash MB'),
                    ),
                  ),
                ],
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

    final settings = widget.initialSettings.copyWith(
      serverUrl: _serverUrlController.text.trim(),
      accessKey: _accessKeyController.text.trim(),
      multipv: _multipv,
      engineThreads: int.parse(_engineThreadsController.text.trim()),
      engineHashMb: int.parse(_engineHashMbController.text.trim()),
    );
    Navigator.of(context).pop(settings);
  }

  Future<void> _checkUserKey() async {
    final serverUrlError = _validateServerUrl(_serverUrlController.text);
    final accessKeyError = _validateAccessKey(_accessKeyController.text);
    if (serverUrlError != null || accessKeyError != null) {
      setState(() {
        _keyCheckOk = false;
        _keyCheckMessage = serverUrlError ?? accessKeyError;
      });
      return;
    }

    setState(() {
      _checkingKey = true;
      _keyCheckMessage = null;
    });

    try {
      final result = await UserKeyRepository().check(
        serverUrl: _serverUrlController.text,
        userKey: _accessKeyController.text,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _keyCheckOk = result.ok;
        _keyCheckMessage = result.ok
            ? '${result.label ?? '用户 Key'} 可用：${result.entitlements.join('、')}'
            : result.message;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _keyCheckOk = false;
        _keyCheckMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _checkingKey = false);
      }
    }
  }

  String? _validateServerUrl(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'ws' && uri.scheme != 'wss')) {
      return '\u670d\u52a1\u5668\u5730\u5740\u4e0d\u5408\u6cd5';
    }
    return null;
  }

  String? _validateAccessKey(String? value) {
    if ((value ?? '').trim().isEmpty) {
      return '用户 Key 不能为空';
    }
    return null;
  }

  String? _validatePositiveInteger(String? value, String label) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 1) {
      return '$label \u5fc5\u987b\u5927\u4e8e 0';
    }
    return null;
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
