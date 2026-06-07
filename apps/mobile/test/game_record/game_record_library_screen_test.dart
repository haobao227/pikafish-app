import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_node.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record.dart';
import 'package:pikafish_mobile/features/game_record/domain/record_collection.dart';
import 'package:pikafish_mobile/features/game_record/presentation/game_record_library_screen.dart';

void main() {
  testWidgets('shows saved and history records and emits open action', (
    tester,
  ) async {
    final opened = <String>[];
    final record = _record(id: 'r1', title: '对战 2026-06-06 22.20.10');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (collection, id) => opened.add('${collection.name}:$id'),
          onRename: (_, _, _) async {},
          onDelete: (_, _) async {},
        ),
      ),
    );

    expect(find.text('已保存 (Saved)'), findsOneWidget);
    expect(find.text('对战 2026-06-06 22.20.10.pfc'), findsOneWidget);

    await tester.tap(find.text('对战 2026-06-06 22.20.10.pfc'));

    expect(opened, ['saved:r1']);
  });

  testWidgets('operation menu supports delete', (tester) async {
    final calls = <String>[];
    final record = _record(id: 'r1', title: '旧名字');

    await tester.pumpWidget(
      MaterialApp(
        home: GameRecordLibraryScreen(
          savedRecords: [record],
          historyRecords: const [],
          onOpen: (_, _) {},
          onRename: (collection, id, title) async {
            calls.add('rename:${collection.name}:$id:$title');
          },
          onDelete: (collection, id) async {
            calls.add('delete:${collection.name}:$id');
          },
        ),
      ),
    );

    await tester.tap(find.text('操作>'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(calls, ['delete:saved:r1']);
  });
}

GameRecord _record({required String id, required String title}) {
  const fen = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';
  final now = DateTime(2026, 6, 6, 22, 20, 10);
  const root = GameNode(
    id: 'root',
    parentId: null,
    ply: 0,
    beforeFen: null,
    afterFen: fen,
    moveUci: null,
    moveText: '开始',
    comment: '',
    children: [],
    mainChildId: null,
  );
  return GameRecord(
    id: id,
    title: title,
    createdAt: now,
    updatedAt: now,
    initialFen: fen,
    rootNodeId: root.id,
    currentNodeId: root.id,
    nodes: const {'root': root},
  );
}
