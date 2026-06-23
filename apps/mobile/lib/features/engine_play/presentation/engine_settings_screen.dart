import 'package:flutter/material.dart';

import '../../analysis/data/local_engine_asset_downloader.dart';
import '../../analysis/data/local_engine_asset_store.dart';
import '../../common/presentation/app_ui.dart';
import '../../settings/data/user_key_repository.dart';
import '../../settings/domain/app_settings.dart';
import 'engine_local_settings_section.dart';
import 'engine_online_settings_section.dart';

class EngineSettingsScreen extends StatefulWidget {
  const EngineSettingsScreen({
    super.key,
    required this.initialSettings,
    this.assetStore,
    this.assetDownloaderFactory,
    this.abiDirectoryProvider,
  });

  final AppSettings initialSettings;
  final LocalEngineAssetStore? assetStore;
  final LocalEngineAssetDownloader Function(LocalEngineAssetStore store)?
  assetDownloaderFactory;
  final String Function()? abiDirectoryProvider;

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
  late final TextEditingController _serverUrlController;
  late final TextEditingController _accessKeyController;
  late final TextEditingController _maxMoveTimeController;
  late final TextEditingController _openingMoveCountController;
  late final TextEditingController _openingMoveTimeController;
  late final TextEditingController _lateMoveAfterMinutesController;
  late final TextEditingController _lateMoveTimeController;
  late final TextEditingController _engineStartupWaitController;
  late final LocalEngineAssetStore _assetStore;
  late final LocalEngineAssetDownloader _assetDownloader;
  late final String Function() _abiDirectoryProvider;
  var _assetStatusLabel = '未检查';
  var _assetVersionLabel = '--';
  var _assetBusy = false;
  var _checkingKey = false;
  String? _keyCheckMessage;
  var _keyCheckOk = false;

  @override
  void initState() {
    super.initState();
    _assetStore = widget.assetStore ?? LocalEngineAssetStore();
    _assetDownloader =
        widget.assetDownloaderFactory?.call(_assetStore) ??
        LocalEngineAssetDownloader(
          serverBaseUri: Uri.parse(widget.initialSettings.serverUrl),
          accessKey: widget.initialSettings.accessKey,
          store: _assetStore,
        );
    _abiDirectoryProvider =
        widget.abiDirectoryProvider ?? localEngineAbiDirectory;
    final settings = widget.initialSettings.enginePlaySettings;
    _serverUrlController = TextEditingController(
      text: widget.initialSettings.serverUrl,
    );
    _accessKeyController = TextEditingController(
      text: widget.initialSettings.accessKey,
    );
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
    if (!_analysisSource.isOnline) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshLocalEngineAssetState();
      });
    }
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    _accessKeyController.dispose();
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
              const AppSectionTitle('分析来源'),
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
                  final source = selection.single;
                  setState(() => _analysisSource = source);
                  if (!source.isOnline) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _refreshLocalEngineAssetState();
                    });
                  }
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('联网注册'),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('engine_server_url'),
          controller: _serverUrlController,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '服务器地址',
            border: OutlineInputBorder(),
          ),
          validator: _validateServerUrl,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('engine_access_key'),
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
        _onlineMultipvSelector(),
        const SizedBox(height: 24),
        EngineOnlineSettingsSection(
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
        ),
      ],
    );
  }

  Widget _onlineMultipvSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionTitle('候选招分析'),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 1,
              label: Text('单一最佳招', key: ValueKey('online_engine_multipv_1')),
              icon: Icon(Icons.looks_one_outlined),
            ),
            ButtonSegment(
              value: 3,
              label: Text('多候选招', key: ValueKey('online_engine_multipv_3')),
              icon: Icon(Icons.done),
            ),
          ],
          selected: {_multipv == 1 ? 1 : 3},
          onSelectionChanged: (selection) {
            setState(() => _multipv = selection.single);
          },
        ),
      ],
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
      assetStatusLabel: _assetStatusLabel,
      assetVersionLabel: _assetVersionLabel,
      assetBusy: _assetBusy,
      onDownloadAsset: _downloadLocalEngineAsset,
      onDeleteAsset: _deleteLocalEngineAsset,
      onVerifyAsset: _verifyLocalEngineAsset,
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

  Future<void> _refreshLocalEngineAssetState() async {
    try {
      final state = await _assetStore.readState(
        abiDirectory: _abiDirectoryProvider(),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        switch (state.kind) {
          case LocalEngineAssetStateKind.missing:
            _assetStatusLabel = '未下载';
            _assetVersionLabel = '--';
          case LocalEngineAssetStateKind.metadataMissing:
            _assetStatusLabel = '已下载，缺少版本信息';
            _assetVersionLabel = '--';
          case LocalEngineAssetStateKind.integrityFailed:
            _assetStatusLabel = '校验失败：${state.message ?? '权重文件不匹配'}';
            _assetVersionLabel = state.metadata?.engineVersion ?? '--';
          case LocalEngineAssetStateKind.ready:
            _assetStatusLabel = '已下载';
            _assetVersionLabel = state.metadata!.engineVersion;
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _assetStatusLabel = '检查失败：${_assetErrorMessage(error)}';
        _assetVersionLabel = '--';
      });
    }
  }

  Future<void> _downloadLocalEngineAsset() async {
    setState(() {
      _assetBusy = true;
      _assetStatusLabel = '下载中 0%';
    });
    try {
      await _assetDownloader.downloadForAbi(
        abiDirectory: _abiDirectoryProvider(),
        onDownloadProgress: _updateDownloadProgress,
      );
      await _refreshLocalEngineAssetState();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _assetStatusLabel = '下载失败：${_assetErrorMessage(error)}';
      });
    } finally {
      if (mounted) {
        setState(() => _assetBusy = false);
      }
    }
  }

  void _updateDownloadProgress(int percent) {
    if (!mounted) {
      return;
    }
    setState(() {
      _assetStatusLabel = '下载中 ${percent.clamp(0, 100)}%';
    });
  }

  Future<void> _deleteLocalEngineAsset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除本地资源'),
        content: const Text('确定删除已下载的本地引擎资源？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _assetBusy = true;
      _assetStatusLabel = '删除中';
    });
    try {
      await _assetStore.deleteLocalResource(
        abiDirectory: _abiDirectoryProvider(),
      );
      await _refreshLocalEngineAssetState();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _assetStatusLabel = '删除失败：${_assetErrorMessage(error)}';
      });
    } finally {
      if (mounted) {
        setState(() => _assetBusy = false);
      }
    }
  }

  Future<void> _verifyLocalEngineAsset() {
    return _refreshLocalEngineAssetState();
  }

  void _save() {
    if (_analysisSource.isOnline && !_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      widget.initialSettings.copyWith(
        analysisSource: _analysisSource,
        serverUrl: _serverUrlController.text.trim(),
        accessKey: _accessKeyController.text.trim(),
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

String _assetErrorMessage(Object error) {
  if (error is LocalEngineAssetDownloadException) {
    return error.message;
  }
  if (error is LocalEngineAssetStoreException) {
    return error.message;
  }
  return error.toString();
}

String? _validateServerUrl(String? value) {
  final uri = Uri.tryParse(value?.trim() ?? '');
  if (uri == null ||
      uri.host.isEmpty ||
      (uri.scheme != 'ws' && uri.scheme != 'wss')) {
    return '服务器地址不合法';
  }
  return null;
}

String? _validateAccessKey(String? value) {
  if ((value ?? '').trim().isEmpty) {
    return '用户 Key 不能为空';
  }
  return null;
}
