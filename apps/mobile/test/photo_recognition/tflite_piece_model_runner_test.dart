import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/photo_recognition/data/tflite_piece_model_runner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TflitePieceModelRunner', () {
    test('parses label text into ordered labels', () {
      final labels = TflitePieceModelRunner.parseLabels(
        'red_king\nred_rook\nblack_pawn\n',
      );

      expect(labels, ['red_king', 'red_rook', 'black_pawn']);
    });

    test('selects the highest score label', () {
      final prediction = TflitePieceModelRunner.predictionFromScores(
        labels: ['red_king', 'red_rook', 'black_pawn'],
        scores: [0.1, 0.8, 0.3],
      );

      expect(prediction.label, 'red_rook');
      expect(prediction.confidence, 0.8);
    });

    test('rejects score output that does not match labels', () {
      expect(
        () => TflitePieceModelRunner.predictionFromScores(
          labels: ['red_king', 'red_rook'],
          scores: [0.1],
        ),
        throwsFormatException,
      );
    });
  });
}
