import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/user_key_repository.dart';
import '../domain/app_settings.dart';

class AnalysisSettingsScreen extends StatefulWidget {
  const AnalysisSettingsScreen({
    super.key,
    required this.initialSettings,
    this.showServerUrlField = kDebugMode,
  });

  final AppSettings initialSettings;
  final bool showServerUrlField;

  @override
  State<AnalysisSettingsScreen> createState() => _AnalysisSettingsScreenState();
}

class _AnalysisSettingsScreenState extends State<AnalysisSettingsScreen> {
  static const _fixedCandidateMultipv = 3;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _serverUrlController;
  late final TextEditingController _accessKeyController;
  var _checkingKey = false;
  String? _keyCheckMessage;
  var _keyCheckOk = false;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialSettings;
    _serverUrlController = TextEditingController(
      text: widget.showServerUrlField
          ? settings.serverUrl
          : defaultOnlineServerUrl,
    );
    _accessKeyController = TextEditingController(text: settings.accessKey);
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _accessKeyController.dispose();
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
              if (widget.showServerUrlField) ...[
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
              ],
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
      serverUrl: _effectiveServerUrl(),
      accessKey: _accessKeyController.text.trim(),
      multipv: _fixedCandidateMultipv,
    );
    Navigator.of(context).pop(settings);
  }

  Future<void> _checkUserKey() async {
    final serverUrl = _effectiveServerUrl();
    final serverUrlError = _validateServerUrl(serverUrl);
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
        serverUrl: serverUrl,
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

  String _effectiveServerUrl() {
    return widget.showServerUrlField
        ? _serverUrlController.text.trim()
        : defaultOnlineServerUrl;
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
