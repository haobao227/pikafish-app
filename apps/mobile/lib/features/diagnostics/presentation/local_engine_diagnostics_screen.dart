import 'package:flutter/material.dart';

import '../../analysis/data/local_analysis_client.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/local_engine_diagnostics.dart';

class LocalEngineDiagnosticsScreen extends StatefulWidget {
  const LocalEngineDiagnosticsScreen({
    super.key,
    required this.initialSettings,
    this.runner,
  });

  final AppSettings initialSettings;
  final LocalEngineDiagnosticsRunner? runner;

  @override
  State<LocalEngineDiagnosticsScreen> createState() =>
      _LocalEngineDiagnosticsScreenState();
}

class _LocalEngineDiagnosticsScreenState
    extends State<LocalEngineDiagnosticsScreen> {
  LocalEngineDiagnosticReport? _report;
  var _running = false;

  @override
  Widget build(BuildContext context) {
    final settings = widget.initialSettings;
    return Scaffold(
      appBar: AppBar(title: const Text('本地引擎诊断')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text('当前参数', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetricChip(label: '线程', value: '${settings.engineThreads}'),
                _MetricChip(
                  label: 'Hash',
                  value: '${settings.engineHashMb} MB',
                ),
                _MetricChip(
                  label: '时间',
                  value: settings.localMoveTimeSeconds == 0
                      ? '持续'
                      : '${settings.localMoveTimeSeconds} 秒',
                ),
                _MetricChip(
                  label: '深度',
                  value: settings.localMaxDepth == 0
                      ? '不限制'
                      : '${settings.localMaxDepth}',
                ),
                _MetricChip(
                  label: 'Ponder',
                  value: settings.localPonder ? '开' : '关',
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('local_engine_diagnostics_run'),
              onPressed: _running ? null : _runDiagnostics,
              icon: _running
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.memory_outlined),
              label: Text(_running ? '诊断中' : '开始诊断'),
            ),
            const SizedBox(height: 16),
            if (_report == null)
              const Text('点击开始诊断后，会检查本地引擎路径、NNUE 权重和 UCI 握手。')
            else ...[
              _SummaryBanner(report: _report!),
              const SizedBox(height: 12),
              for (final step in _report!.steps) _StepTile(step: step),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _runDiagnostics() async {
    setState(() => _running = true);
    final runner =
        widget.runner ??
        LocalEngineDiagnosticsRunner(
          settings: LocalEngineAnalysisSettings(
            threads: widget.initialSettings.engineThreads,
            hashMb: widget.initialSettings.engineHashMb,
            moveTimeSeconds: widget.initialSettings.localMoveTimeSeconds,
            maxDepth: widget.initialSettings.localMaxDepth,
            ponder: widget.initialSettings.localPonder,
          ),
        );
    final report = await runner.run();
    if (!mounted) {
      return;
    }
    setState(() {
      _report = report;
      _running = false;
    });
  }
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({required this.report});

  final LocalEngineDiagnosticReport report;

  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (report.summary) {
      LocalEngineDiagnosticLevel.ok => (Colors.green.shade700, '本地引擎诊断通过'),
      LocalEngineDiagnosticLevel.fail => (Colors.red.shade700, '本地引擎诊断失败'),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step});

  final LocalEngineDiagnosticStep step;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (step.level) {
      LocalEngineDiagnosticLevel.ok => (
        Icons.check_circle_outline,
        Colors.green.shade700,
      ),
      LocalEngineDiagnosticLevel.fail => (
        Icons.error_outline,
        Colors.red.shade700,
      ),
    };

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(step.title),
      subtitle: Text(step.message),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Chip(label: Text('$label：$value'));
  }
}
