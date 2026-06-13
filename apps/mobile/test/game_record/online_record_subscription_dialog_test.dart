import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/data/online_record_repository.dart';
import 'package:pikafish_mobile/features/game_record/domain/online_record.dart';
import 'package:pikafish_mobile/features/game_record/presentation/online_record_subscription_dialog.dart';

void main() {
  testWidgets('shows online categories with cancel only', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('\u8f7d\u5165\u5bf9\u5c40'), findsOneWidget);
    expect(find.text('\u8def\u5f84: /'), findsOneWidget);
    expect(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
      findsOneWidget,
    );
    expect(find.text('\u53d6\u6d88'), findsOneWidget);
    expect(find.text('\u4e0b\u8f7d'), findsNothing);
  });

  testWidgets('opens records inside a category', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        '\u8def\u5f84: /\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7',
      ),
      findsOneWidget,
    );
    expect(find.text('..'), findsOneWidget);
    expect(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'), findsOneWidget);
    expect(find.text('\u4e0b\u8f7d'), findsOneWidget);
    expect(find.text('\u4fe1\u606f'), findsOneWidget);
    expect(find.text('\u53d6\u6d88'), findsOneWidget);
  });

  testWidgets('download requires a selected record', (tester) async {
    await _pumpHost(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4e0b\u8f7d'));
    await tester.pump();

    expect(find.text('\u8bf7\u9009\u62e9\u68cb\u8c31'), findsOneWidget);
  });

  testWidgets('returns selected record when downloading', (tester) async {
    OnlineRecordSummary? selected;
    await _pumpHost(
      tester,
      onSelected: (record) {
        selected = record;
      },
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('\u4e2d\u5c40-\u4e94\u516d\u70ae\u653b\u6740\u6280\u5de7'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('\u4e94\u516d\u70ae\u70ae8\u8fdb4\u53d8'));
    await tester.pump();
    await tester.tap(find.text('\u4e0b\u8f7d'));
    await tester.pumpAndSettle();

    expect(selected?.id, 'rec-wuliupao-001');
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  ValueChanged<OnlineRecordSummary>? onSelected,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                final record = await showOnlineRecordSubscriptionDialog(
                  context: context,
                  repository: MockOnlineRecordRepository(),
                );
                if (record != null) {
                  onSelected?.call(record);
                }
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    ),
  );
}
