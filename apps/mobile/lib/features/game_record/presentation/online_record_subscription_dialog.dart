import 'package:flutter/material.dart';

import '../data/online_record_repository.dart';
import '../domain/game_record.dart';
import '../domain/online_record.dart';
import '../domain/online_record_download_state.dart';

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
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      title: const Row(
        children: [
          Icon(Icons.cloud_download_outlined),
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

    if (_showingCategories) {
      return ListView.separated(
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final category = _categories[index];
          return ListTile(
            leading: const Icon(Icons.folder_outlined, color: Colors.amber),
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
            leading: const Icon(Icons.folder_open_outlined),
            title: const Text('..'),
            onTap: _backToCategories,
          );
        }

        final record = _records[index - 1];
        final selected = _selectedRecord?.id == record.id;
        final downloadState = _resolveDownloadState(record);
        return ListTile(
          selected: selected,
          selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
          leading: Icon(
            Icons.insert_drive_file_outlined,
            color: record.locked ? null : Colors.lightGreen,
          ),
          title: Text(record.title),
          subtitle: Text(
            'v${record.version} · ${_formatSize(record.sizeBytes)} · '
            '${_statusDescription(downloadState, record)}',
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
    final categories = await widget.repository.loadCategories();
    if (!mounted) {
      return;
    }
    setState(() {
      _categories = categories;
      _loading = false;
    });
  }

  Future<void> _openCategory(OnlineRecordCategory category) async {
    setState(() {
      _category = category;
      _records = const [];
      _selectedRecord = null;
      _message = null;
      _loading = true;
    });

    final records = await widget.repository.loadRecords(category.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _records = records;
      _loading = false;
    });
  }

  void _backToCategories() {
    setState(() {
      _category = null;
      _records = const [];
      _selectedRecord = null;
      _message = null;
      _loading = false;
    });
  }

  Future<void> _submitSelected() async {
    final record = _selectedRecord;
    if (record == null) {
      setState(() => _message = '请选择棋谱');
      return;
    }

    final downloadState = _resolveDownloadState(record);
    switch (downloadState.kind) {
      case OnlineRecordDownloadStateKind.downloaded:
        setState(() => _message = '棋谱已下载');
        return;
      case OnlineRecordDownloadStateKind.updateAvailable:
        final confirmed = await _confirmUpdate();
        if (!mounted || !confirmed) {
          return;
        }
        Navigator.of(context).pop(
          OnlineRecordDownloadRequest(
            record: record,
            action: OnlineRecordDownloadAction.update,
          ),
        );
        return;
      case OnlineRecordDownloadStateKind.notDownloaded:
        Navigator.of(context).pop(
          OnlineRecordDownloadRequest(
            record: record,
            action: OnlineRecordDownloadAction.download,
          ),
        );
        return;
      case OnlineRecordDownloadStateKind.locked:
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

    final downloadState = _resolveDownloadState(record);
    switch (downloadState.kind) {
      case OnlineRecordDownloadStateKind.downloaded:
        return '已下载';
      case OnlineRecordDownloadStateKind.updateAvailable:
        return '更新';
      case OnlineRecordDownloadStateKind.locked:
        return '已锁定';
      case OnlineRecordDownloadStateKind.notDownloaded:
        return '下载';
    }
  }

  OnlineRecordDownloadState _resolveDownloadState(OnlineRecordSummary record) {
    return resolveOnlineRecordDownloadState(
      record: record,
      savedRecords: widget.savedRecords,
    );
  }

  String _statusDescription(
    OnlineRecordDownloadState downloadState,
    OnlineRecordSummary record,
  ) {
    switch (downloadState.kind) {
      case OnlineRecordDownloadStateKind.downloaded:
        final localVersion = downloadState.localVersion ?? record.version;
        return '已下载 v$localVersion';
      case OnlineRecordDownloadStateKind.updateAvailable:
        final localVersion = downloadState.localVersion;
        if (localVersion == null) {
          return '可更新';
        }
        return '可更新 v$localVersion -> v${record.version}';
      case OnlineRecordDownloadStateKind.locked:
        return '已锁定';
      case OnlineRecordDownloadStateKind.notDownloaded:
        return '可下载';
    }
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
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('更新'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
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
