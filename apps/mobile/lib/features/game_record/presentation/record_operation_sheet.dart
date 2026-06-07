import 'package:flutter/material.dart';

enum RecordOperation { rename, delete }

Future<RecordOperation?> showRecordOperationSheet(BuildContext context) {
  return showModalBottomSheet<RecordOperation>(
    context: context,
    builder: (context) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('重命名'),
              onTap: () => Navigator.of(context).pop(RecordOperation.rename),
            ),
            ListTile(
              title: const Text('删除'),
              onTap: () => Navigator.of(context).pop(RecordOperation.delete),
            ),
          ],
        ),
      );
    },
  );
}
