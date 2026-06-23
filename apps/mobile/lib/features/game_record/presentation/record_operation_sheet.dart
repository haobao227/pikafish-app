import 'package:flutter/material.dart';

import '../../common/presentation/app_ui.dart';

enum RecordOperation { rename, delete }

Future<RecordOperation?> showRecordOperationSheet(BuildContext context) {
  return showModalBottomSheet<RecordOperation>(
    context: context,
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppSheetHandle(),
              AppSheetActionRow(
                icon: const Icon(Icons.edit_outlined),
                label: '重命名',
                onTap: () => Navigator.of(context).pop(RecordOperation.rename),
              ),
              AppSheetActionRow(
                icon: const Icon(Icons.delete_outline),
                label: '删除',
                onTap: () => Navigator.of(context).pop(RecordOperation.delete),
              ),
            ],
          ),
        ),
      );
    },
  );
}
