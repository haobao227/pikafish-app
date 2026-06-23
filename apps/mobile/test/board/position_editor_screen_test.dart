import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/board/presentation/position_editor_screen.dart';

void main() {
  testWidgets('blocks saving an edited position with too many red rooks', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Object? poppedValue;
    final invalidPosition = FenCodec.parse('4k4/9/9/9/4p4/9/9/9/9/RRBAKABRR w');

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                poppedValue = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        PositionEditorScreen(initialPosition: invalidPosition),
                  ),
                );
              },
              child: const Text('open editor'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open editor'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('保存'));
    await tester.tap(find.text('保存'));
    await tester.pump();

    expect(find.text('局面不合法：红方车数量不能超过 2 个'), findsOneWidget);
    expect(find.text('编辑局面'), findsOneWidget);
    expect(poppedValue, isNull);
  });
}
