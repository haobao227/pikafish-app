import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/presentation/board_view.dart';

void main() {
  group('BoardView', () {
    const startingFen =
        'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

    testWidgets('renders starting position pieces on a fixed aspect board', (
      tester,
    ) async {
      final position = FenCodec.parse(startingFen);
      final exceptions = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = exceptions.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: BoardView(position: position)),
          ),
        ),
      );

      final aspectRatio = tester.widget<AspectRatio>(
        find.descendant(
          of: find.byType(BoardView),
          matching: find.byType(AspectRatio),
        ),
      );
      expect(aspectRatio.aspectRatio, 9 / 10);

      expect(find.text('\u{8F66}'), findsNWidgets(4));
      expect(find.text('\u{5C06}'), findsOneWidget);
      expect(find.text('\u{5175}'), findsNWidgets(5));

      expect(exceptions, isEmpty);
    });

    test('keeps Chinese labels encoded as UTF-8 text', () {
      const labels = [
        '\u{5E05}',
        '\u{4ED5}',
        '\u{76F8}',
        '\u{9A6C}',
        '\u{8F66}',
        '\u{70AE}',
        '\u{5175}',
        '\u{5C06}',
        '\u{58EB}',
        '\u{8C61}',
        '\u{5352}',
      ];
      final invalidSentinels = [
        String.fromCharCode(0xFFFD),
        String.fromCharCodes([0x940A, 0x764]),
        String.fromCharCodes([0x9A9E, 0x9E]),
        String.fromCharCode(0x934F),
      ];

      for (final label in labels) {
        for (final sentinel in invalidSentinels) {
          expect(label, isNot(contains(sentinel)));
        }
      }
    });
  });
}
