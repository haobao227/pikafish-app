import 'package:flutter/material.dart';

import '../domain/position_state.dart';
import '../domain/position_text_parser.dart';

class PositionPasteDialog extends StatefulWidget {
  const PositionPasteDialog({super.key});

  @override
  State<PositionPasteDialog> createState() => _PositionPasteDialogState();
}

class _PositionPasteDialogState extends State<PositionPasteDialog> {
  final _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('\u7c98\u8d34\u5c40\u9762'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: 'FEN \u6216\u5c40\u9762\u6587\u672c',
                errorText: _errorText,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('\u53d6\u6d88'),
        ),
        FilledButton(onPressed: _parse, child: const Text('\u89e3\u6790')),
      ],
    );
  }

  void _parse() {
    try {
      final position = PositionTextParser.parse(_controller.text);
      Navigator.of(context).pop(position.copyWith(mode: BoardMode.edit));
    } on FormatException catch (error) {
      setState(() {
        _errorText =
            '\u65e0\u6cd5\u89e3\u6790\u5c40\u9762\uff1a${error.message}';
      });
    }
  }
}
