import 'package:flutter/material.dart';

import '../domain/app_settings.dart';

class AnalysisSettingsScreen extends StatefulWidget {
  const AnalysisSettingsScreen({super.key, required this.initialSettings});

  final AppSettings initialSettings;

  @override
  State<AnalysisSettingsScreen> createState() => _AnalysisSettingsScreenState();
}

class _AnalysisSettingsScreenState extends State<AnalysisSettingsScreen> {
  late var _multipv = widget.initialSettings.multipv;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('\u8bbe\u7f6e'),
        actions: [
          TextButton(onPressed: _save, child: const Text('\u4fdd\u5b58')),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              '\u5019\u9009\u62db\u5206\u6790',
              style: Theme.of(context).textTheme.titleMedium,
            ),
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
          ],
        ),
      ),
    );
  }

  void _save() {
    Navigator.of(
      context,
    ).pop(widget.initialSettings.copyWith(multipv: _multipv));
  }
}
