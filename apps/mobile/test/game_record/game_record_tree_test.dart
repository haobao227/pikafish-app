import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  group('GameRecordTree', () {
    test('creates a root node from an initial position', () {
      final tree = GameRecordTree.initial(FenCodec.parse(startFen));

      expect(tree.currentNode.id, 'root');
      expect(tree.currentPosition.sideToMove.name, 'red');
      expect(tree.canGoPrevious, isFalse);
      expect(tree.canGoNext, isFalse);
      expect(tree.isEmpty, isTrue);
    });

    test('adds mainline moves and navigates backward and forward', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));

      tree = tree.addMove('h2e2');
      tree = tree.addMove('h9g7');

      expect(tree.currentNode.moveText, '马8进7');
      expect(tree.canGoPrevious, isTrue);
      expect(tree.canGoNext, isFalse);

      final previous = tree.goPrevious();
      expect(previous.currentNode.moveText, '炮二平五');
      expect(previous.canGoNext, isTrue);

      final next = previous.goNext();
      expect(next.currentNode.moveText, '马8进7');
    });

    test('creates a variation after moving back', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));
      tree = tree.addMove('h2e2');
      tree = tree.addMove('h9g7');
      tree = tree.goPrevious();
      tree = tree.addMove('b9c7');

      final rootChild = tree.nodeById('root').children.single;
      final firstMove = tree.nodeById(rootChild);

      expect(firstMove.children, hasLength(2));
      expect(firstMove.mainChildId, isNotNull);
      expect(tree.currentNode.moveText, '马2进3');
    });

    test(
      'reuses an existing child when the same variation is played again',
      () {
        var tree = GameRecordTree.initial(FenCodec.parse(startFen));
        tree = tree.addMove('h2e2');
        tree = tree.addMove('h9g7');
        tree = tree.goPrevious().addMove('b9c7');
        final currentId = tree.currentNode.id;

        tree = tree.goPrevious().addMove('b9c7');

        expect(tree.currentNode.id, currentId);
      },
    );

    test('jumps to the first node and last node on the active line', () {
      var tree = GameRecordTree.initial(FenCodec.parse(startFen));
      tree = tree.addMove('h2e2').addMove('h9g7');
      final lastNodeId = tree.currentNode.id;
      tree = tree.goPrevious();

      expect(tree.goFirst().currentNode.ply, 0);
      expect(tree.goLast().currentNode.id, lastNodeId);
    });
  });
}
