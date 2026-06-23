import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/online_record_repository.dart';
import '../domain/game_record.dart';
import '../domain/online_record.dart';
import '../domain/online_record_download_state.dart';

const _dialogIconSize = 28.0;

Future<OnlineRecordDownloadRequest?> showOnlineRecordSubscriptionDialog({
  required BuildContext context,
  required OnlineRecordRepository repository,
  List<GameRecord> savedRecords = const [],
}) {
  return showDialog<OnlineRecordDownloadRequest>(
    context: context,
    builder: (context) {
      return OnlineRecordSubscriptionDialog(
        repository: repository,
        savedRecords: savedRecords,
      );
    },
  );
}

class OnlineRecordSubscriptionDialog extends StatefulWidget {
  const OnlineRecordSubscriptionDialog({
    super.key,
    required this.repository,
    this.savedRecords = const [],
  });

  final OnlineRecordRepository repository;
  final List<GameRecord> savedRecords;

  @override
  State<OnlineRecordSubscriptionDialog> createState() =>
      _OnlineRecordSubscriptionDialogState();
}

class _OnlineRecordSubscriptionDialogState
    extends State<OnlineRecordSubscriptionDialog> {
  List<OnlineRecordCategory> _categories = const [];
  List<OnlineRecordSummary> _records = const [];
  OnlineRecordCategory? _category;
  OnlineRecordSummary? _selectedRecord;
  String? _message;
  String? _loadError;
  bool _loading = true;

  bool get _showingCategories => _category == null;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      title: const Row(
        children: [
          _RecordDialogSvgIcon(
            assetName: 'load',
            iconKey: Key('online_record_icon_load'),
          ),
          SizedBox(width: 8),
          Text('载入对局'),
        ],
      ),
      content: SizedBox(
        width: 360,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('路径: /${_category?.title ?? ''}'),
            const Divider(height: 18),
            Expanded(child: _buildBody(context)),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(
                _message!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: _buildActions(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return _buildLoadError();
    }

    if (_showingCategories) {
      return ListView.separated(
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final category = _categories[index];
          return ListTile(
            leading: Opacity(
              opacity: category.locked ? 0.42 : 1,
              child: const _RecordDialogSvgIcon(
                assetName: 'folder',
                iconKey: Key('online_record_icon_folder'),
              ),
            ),
            title: Text(category.title),
            subtitle: Text('${category.recordCount} 个棋谱'),
            trailing: category.locked ? const Icon(Icons.lock_outline) : null,
            onTap: category.locked ? null : () => _openCategory(category),
          );
        },
      );
    }

    return ListView.separated(
      itemCount: _records.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == 0) {
          return ListTile(
            leading: const _RecordDialogSvgIcon(
              assetName: 'folder_up',
              iconKey: Key('online_record_icon_folder_up'),
            ),
            title: const Text('..'),
            onTap: _backToCategories,
          );
        }

        final record = _records[index - 1];
        final selected = _selectedRecord?.id == record.id;
        final downloadState = _resolveDownloadState(record);
        final statusDescription =
            downloadState.description ?? downloadState.primaryLabel;
        return ListTile(
          selected: selected,
          selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
          leading: Opacity(
            opacity: record.locked ? 0.42 : 1,
            child: const _RecordDialogSvgIcon(
              assetName: 'file',
              iconKey: Key('online_record_icon_file'),
            ),
          ),
          title: Text(record.title),
          subtitle: Text(
            'v${record.version} · ${_formatSize(record.sizeBytes)} · '
            '$statusDescription',
          ),
          trailing: record.locked ? const Icon(Icons.lock_outline) : null,
          onTap: record.locked
              ? null
              : () {
                  setState(() {
                    _selectedRecord = record;
                    _message = null;
                  });
                },
        );
      },
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    if (_loadError != null) {
      return [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ];
    }

    if (_showingCategories) {
      return [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ];
    }

    return [
      TextButton(onPressed: _submitSelected, child: Text(_selectedActionLabel)),
      TextButton(onPressed: _showSelectedInfo, child: const Text('信息')),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('取消'),
      ),
    ];
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _message = null;
    });

    try {
      final categories = await widget.repository.loadCategories();
      if (!mounted) {
        return;
      }
      setState(() {
        _categories = categories;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _categories = const [];
        _loading = false;
        _loadError = _formatError(error);
      });
    }
  }

  Future<void> _openCategory(OnlineRecordCategory category) async {
    setState(() {
      _category = category;
      _records = const [];
      _selectedRecord = null;
      _message = null;
      _loadError = null;
    });

    await _loadRecords(category);
  }

  void _backToCategories() {
    setState(() {
      _category = null;
      _records = const [];
      _selectedRecord = null;
      _message = null;
      _loadError = null;
      _loading = false;
    });
  }

  Future<void> _loadRecords(OnlineRecordCategory category) async {
    setState(() {
      _loading = true;
      _loadError = null;
      _message = null;
    });

    try {
      final records = await widget.repository.loadRecords(category.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _records = const [];
        _selectedRecord = null;
        _loading = false;
        _loadError = _formatError(error);
      });
    }
  }

  Future<void> _submitSelected() async {
    final record = _selectedRecord;
    if (record == null) {
      setState(() => _message = '请选择棋谱');
      return;
    }

    final downloadState = _resolveDownloadState(record);
    if (!downloadState.canSubmit) {
      setState(() {
        _message =
            downloadState.kind == OnlineRecordDownloadStateKind.downloaded
            ? '棋谱已下载'
            : '棋谱不可下载';
      });
      return;
    }

    final action = downloadState.action;
    if (action == null) {
      setState(() => _message = '棋谱不可下载');
      return;
    }

    switch (action) {
      case OnlineRecordDownloadAction.update:
        final confirmed = await _confirmUpdate();
        if (!mounted || !confirmed) {
          return;
        }
        Navigator.of(
          context,
        ).pop(OnlineRecordDownloadRequest(record: record, action: action));
        return;
      case OnlineRecordDownloadAction.download:
        Navigator.of(
          context,
        ).pop(OnlineRecordDownloadRequest(record: record, action: action));
        return;
    }
  }

  Future<void> _showSelectedInfo() async {
    final record = _selectedRecord;
    if (record == null) {
      setState(() => _message = '请选择棋谱');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('棋谱信息'),
          content: Text(
            '名称: ${record.title}\n'
            '版本: ${record.version}\n'
            '权限: ${record.locked ? '锁定' : '可下载'}\n'
            '更新时间: ${record.updatedAt.toLocal()}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  String get _selectedActionLabel {
    final record = _selectedRecord;
    if (record == null) {
      return '下载';
    }

    return _resolveDownloadState(record).primaryLabel;
  }

  OnlineRecordDownloadState _resolveDownloadState(OnlineRecordSummary record) {
    return resolveOnlineRecordDownloadState(
      record: record,
      savedRecords: widget.savedRecords,
    );
  }

  Future<bool> _confirmUpdate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('更新棋谱'),
          content: const Text('更新会覆盖本地已保存的这份订阅棋谱，包括你本地修改过的招法和注释。确定要更新吗？'),
          actions: [
            TextButton(
              key: const Key('online_record_update_cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              key: const Key('online_record_update_confirm'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('更新'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Widget _buildLoadError() {
    final category = _category;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          const Text('加载失败'),
          const SizedBox(height: 8),
          Text(_loadError ?? '未知错误', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (category != null)
                OutlinedButton(
                  onPressed: _backToCategories,
                  child: const Text('返回'),
                ),
              FilledButton(
                onPressed: category == null
                    ? _loadCategories
                    : () => _loadRecords(category),
                child: const Text('重试'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatError(Object error) {
    final message = error.toString();
    for (final prefix in const ['Exception: ', 'FormatException: ']) {
      if (message.startsWith(prefix)) {
        return message.substring(prefix.length);
      }
    }
    return message.isEmpty ? '未知错误' : message;
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

class _RecordDialogSvgIcon extends StatelessWidget {
  const _RecordDialogSvgIcon({required this.assetName, required this.iconKey});

  final String assetName;
  final Key iconKey;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/ui/record_dialog/$assetName.svg',
      key: iconKey,
      width: _dialogIconSize,
      height: _dialogIconSize,
      fit: BoxFit.contain,
    );
  }
}
