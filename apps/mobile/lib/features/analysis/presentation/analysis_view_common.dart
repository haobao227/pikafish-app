import 'package:flutter/material.dart';

import '../domain/analysis_score.dart';

const analysisMetricBlue = Color(0xFF0611A8);
const analysisMetricRed = Color(0xFFD11A1A);

Color analysisScoreColor({
  int? scoreCp,
  int? mate,
  AnalysisScorePerspective perspective = AnalysisScorePerspective.red,
}) {
  final displayScoreCp = analysisDisplayScoreCp(
    scoreCp: scoreCp,
    mate: mate,
    perspective: perspective,
  );
  if (displayScoreCp != null && displayScoreCp < 0) {
    return analysisMetricRed;
  }
  return analysisMetricBlue;
}

class AnalysisSection extends StatelessWidget {
  const AnalysisSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

String formatScoreCp(int scoreCp) {
  return '$scoreCp';
}

String formatAnalysisScore({
  int? scoreCp,
  int? mate,
  AnalysisScorePerspective perspective = AnalysisScorePerspective.red,
}) {
  final displayScoreCp = analysisDisplayScoreCp(
    scoreCp: scoreCp,
    mate: mate,
    perspective: perspective,
  );
  return displayScoreCp == null ? '--' : formatScoreCp(displayScoreCp);
}

String formatNullableInt(int? value) {
  if (value == null) {
    return '--';
  }
  return formatWithCommas(value);
}

String formatSeconds(int? elapsedMs) {
  if (elapsedMs == null) {
    return '--';
  }
  return '${(elapsedMs / 1000).toStringAsFixed(1)}s';
}

String formatSecondsCn(int? elapsedMs) {
  if (elapsedMs == null) {
    return '--';
  }
  return '${(elapsedMs / 1000).toStringAsFixed(1)}秒';
}

String formatNps(int? value) {
  if (value == null) {
    return '--';
  }
  if (value >= 1000) {
    return '${formatWithCommas((value / 1000).round())}K';
  }
  return formatWithCommas(value);
}

String formatWithCommas(int value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i += 1) {
    final reverseIndex = text.length - i;
    buffer.write(text[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}
