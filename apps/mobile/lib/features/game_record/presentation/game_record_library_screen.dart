import 'package:flutter/material.dart';

import '../domain/game_record.dart';
import '../domain/record_collection.dart';
import 'record_operation_sheet.dart';

class GameRecordLibraryScreen extends StatefulWidget {
  const GameRecordLibraryScreen({
    super.key,
    required this.savedRecords,
    required this.historyRecords,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final List<GameRecord> savedRecords;
  final List<GameRecord> historyRecords;
  final void Function(RecordCollection collection, String id) onOpen;
  final Future<void> Function(
    RecordCollection collection,
    String id,
    String title,
  )
  onRename;
  final Future<void> Function(RecordCollection collection, String id) onDelete;

  @override
  State<GameRecordLibraryScreen> createState() =>
      _GameRecordLibraryScreenState();
}

class _GameRecordLibraryScreenState extends State<GameRecordLibraryScreen> {
  RecordCollection _collection = RecordCollection.saved;
  late List<GameRecord> _savedRecords;
  late List<GameRecord> _historyRecords;

  @override
  void initState() {
    super.initState();
    _savedRecords = List<GameRecord>.of(widget.savedRecords);
    _historyRecords = List<GameRecord>.of(widget.historyRecords);
  }

  @override
  void didUpdateWidget(GameRecordLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.savedRecords != widget.savedRecords) {
      _savedRecords = List<GameRecord>.of(widget.savedRecords);
    }
    if (oldWidget.historyRecords != widget.historyRecords) {
      _historyRecords = List<GameRecord>.of(widget.historyRecords);
    }
  }

  List<GameRecord> get _records {
    return switch (_collection) {
      RecordCollection.saved => _savedRecords,
      RecordCollection.history => _historyRecords,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('打开棋谱'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Text('分类'),
                const SizedBox(width: 12),
                DropdownButton<RecordCollection>(
                  value: _collection,
                  items: const [
                    DropdownMenuItem(
                      value: RecordCollection.saved,
                      child: Text('已保存 (Saved)'),
                    ),
                    DropdownMenuItem(
                      value: RecordCollection.history,
                      child: Text('历史记录 (History)'),
                    ),
                  ],
                  onChanged: (collection) {
                    if (collection == null) {
                      return;
                    }
                    setState(() => _collection = collection);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _records.length,
              itemBuilder: (context, index) {
                final record = _records[index];
                return ListTile(
                  title: Text(_displayTitle(record)),
                  trailing: TextButton(
                    onPressed: () => _showOperations(record),
                    child: const Text('操作>'),
                  ),
                  onTap: () => widget.onOpen(_collection, record.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showOperations(GameRecord record) async {
    final operation = await showRecordOperationSheet(context);
    if (!mounted || operation == null) {
      return;
    }

    switch (operation) {
      case RecordOperation.rename:
        final title = await _showRenameDialog(record);
        if (title != null && title.trim().isNotEmpty) {
          final nextTitle = title.trim();
          await widget.onRename(_collection, record.id, nextTitle);
          if (mounted) {
            setState(() {
              _replaceRecord(
                _collection,
                record.copyWith(title: nextTitle, updatedAt: DateTime.now()),
              );
            });
          }
        }
      case RecordOperation.delete:
        await widget.onDelete(_collection, record.id);
        if (mounted) {
          setState(() => _removeRecord(_collection, record.id));
        }
    }
  }

  void _replaceRecord(RecordCollection collection, GameRecord record) {
    final records = _mutableRecords(collection);
    final index = records.indexWhere((item) => item.id == record.id);
    if (index == -1) {
      return;
    }
    records[index] = record;
  }

  void _removeRecord(RecordCollection collection, String id) {
    _mutableRecords(collection).removeWhere((record) => record.id == id);
  }

  List<GameRecord> _mutableRecords(RecordCollection collection) {
    return switch (collection) {
      RecordCollection.saved => _savedRecords,
      RecordCollection.history => _historyRecords,
    };
  }

  Future<String?> _showRenameDialog(GameRecord record) {
    final controller = TextEditingController(text: record.title);
    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('重命名'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: '棋谱名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  String _displayTitle(GameRecord record) {
    if (record.title.endsWith('.pfc')) {
      return record.title;
    }
    return '${record.title}.pfc';
  }
}
