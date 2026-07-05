import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../domain/model_piece_classifier.dart';
import '../domain/piece_classifier.dart';

class TflitePieceModelRunner extends PieceModelRunner {
  TflitePieceModelRunner({
    required Interpreter interpreter,
    required List<String> labels,
  }) : _interpreter = interpreter,
       _labels = labels;

  static const modelAssetPath = 'assets/ml/xiangqi_piece_classifier.tflite';
  static const labelsAssetPath = 'assets/ml/xiangqi_piece_labels.txt';

  final Interpreter _interpreter;
  final List<String> _labels;

  static Future<TflitePieceModelRunner> load({
    String modelAssetPath = TflitePieceModelRunner.modelAssetPath,
    String labelsAssetPath = TflitePieceModelRunner.labelsAssetPath,
  }) async {
    final interpreter = await Interpreter.fromAsset(modelAssetPath);
    try {
      final labelText = await rootBundle.loadString(labelsAssetPath);
      final labels = parseLabels(labelText);
      if (labels.isEmpty) {
        throw const FormatException('model labels must not be empty');
      }
      return TflitePieceModelRunner(interpreter: interpreter, labels: labels);
    } catch (_) {
      interpreter.close();
      rethrow;
    }
  }

  static List<String> parseLabels(String text) {
    return text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  static PieceModelPrediction predictionFromScores({
    required List<String> labels,
    required List<double> scores,
  }) {
    if (labels.isEmpty) {
      throw const FormatException('model labels must not be empty');
    }
    if (labels.length != scores.length) {
      throw FormatException(
        'model output count ${scores.length} does not match '
        'label count ${labels.length}',
      );
    }

    var bestIndex = 0;
    var bestScore = scores.first;
    for (var index = 1; index < scores.length; index += 1) {
      if (scores[index] > bestScore) {
        bestIndex = index;
        bestScore = scores[index];
      }
    }
    return PieceModelPrediction(
      label: labels[bestIndex],
      confidence: bestScore,
    );
  }

  @override
  Future<PieceModelPrediction> predict(PhotoPiecePatch patch) async {
    final output = [List<double>.filled(_labels.length, 0)];
    _interpreter.run(patch.toModelInput(), output);
    return predictionFromScores(labels: _labels, scores: output.single);
  }

  void close() {
    _interpreter.close();
  }
}
