import 'package:flutter/material.dart' hide DiagnosticLevel;

import '../../settings/domain/app_settings.dart';
import '../domain/connection_diagnostics.dart';

class ConnectionDiagnosticsScreen extends StatefulWidget {
  const ConnectionDiagnosticsScreen({
    super.key,
    required this.initialSettings,
    ConnectionDiagnosticsRunner? runner,
  }) : runner = runner ?? const _DefaultConnectionDiagnosticsRunner();

  final AppSettings initialSettings;
  final ConnectionDiagnosticsRunner runner;

  @override
  State<ConnectionDiagnosticsScreen> createState() =>
      _ConnectionDiagnosticsScreenState();
}

class _ConnectionDiagnosticsScreenState
    extends State<ConnectionDiagnosticsScreen> {
  ConnectionDiagnosticReport? _report;
  var _running = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('\u8fde\u63a5\u8bca\u65ad')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Text(
              widget.initialSettings.serverUrl,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Access Key：${_maskAccessKey(widget.initialSettings.accessKey)}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('connection_diagnostics_run'),
              onPressed: _running ? null : _runDiagnostics,
              icon: _running
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.network_check),
              label: Text(
                _running ? '\u8bca\u65ad\u4e2d' : '\u5f00\u59cb\u8bca\u65ad',
              ),
            ),
            const SizedBox(height: 16),
            if (_report == null)
              const Text(
                '\u70b9\u51fb\u5f00\u59cb\u8bca\u65ad\u540e\uff0c\u4f1a\u68c0\u67e5 HTTP \u5065\u5eb7\u3001\u72b6\u6001\u63a5\u53e3\u548c WebSocket \u63e1\u624b\u3002',
              )
            else ...[
              _SummaryBanner(report: _report!),
              const SizedBox(height: 12),
              for (final step in _report!.steps) _StepTile(step: step),
              if (_report!.status case final status?) ...[
                const SizedBox(height: 16),
                _StatusSection(status: status),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _runDiagnostics() async {
    setState(() => _running = true);
    final report = await widget.runner.run(
      serverUrl: widget.initialSettings.serverUrl,
      accessKey: widget.initialSettings.accessKey,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _report = report;
      _running = false;
    });
  }

  String _maskAccessKey(String value) {
    if (value.length <= 4) {
      return '****';
    }
    return '${value.substring(0, 2)}****${value.substring(value.length - 2)}';
  }
}

class _DefaultConnectionDiagnosticsRunner extends ConnectionDiagnosticsRunner {
  const _DefaultConnectionDiagnosticsRunner();
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({required this.report});

  final ConnectionDiagnosticReport report;

  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (report.summary) {
      DiagnosticLevel.ok => (
        Colors.green.shade700,
        '\u8fde\u63a5\u8bca\u65ad\u901a\u8fc7',
      ),
      DiagnosticLevel.warning => (
        Colors.orange.shade700,
        '\u8fde\u63a5\u8bca\u65ad\u6709\u8b66\u544a',
      ),
      DiagnosticLevel.fail => (
        Colors.red.shade700,
        '\u8fde\u63a5\u8bca\u65ad\u5931\u8d25',
      ),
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

  final ConnectionDiagnosticStep step;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (step.level) {
      DiagnosticLevel.ok => (Icons.check_circle_outline, Colors.green.shade700),
      DiagnosticLevel.warning => (
        Icons.warning_amber_outlined,
        Colors.orange.shade700,
      ),
      DiagnosticLevel.fail => (Icons.error_outline, Colors.red.shade700),
    };

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(step.title),
      subtitle: Text(step.message),
    );
  }
}

class _StatusSection extends StatelessWidget {
  const _StatusSection({required this.status});

  final ConnectionStatusSnapshot status;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '\u670d\u52a1\u72b6\u6001',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _MetricChip(
              label: '\u8fde\u63a5',
              value: '${status.activeConnections}',
            ),
            _MetricChip(
              label: '\u5df2\u6388\u6743',
              value: '${status.authorizedConnections}',
            ),
            _MetricChip(
              label: '\u5f15\u64ce',
              value: '${status.engineActive}/${status.engineMax}',
            ),
            _MetricChip(label: '\u6392\u961f', value: '${status.engineQueued}'),
            _MetricChip(
              label: '\u62d2\u7edd',
              value: '${status.engineRejected}',
            ),
          ],
        ),
      ],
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
