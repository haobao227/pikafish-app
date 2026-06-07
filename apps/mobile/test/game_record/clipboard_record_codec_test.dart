import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/clipboard_record_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  test('copies position as full FEN', () {
    final position = FenCodec.parse(startFen);

    expect(
      ClipboardRecordCodec.copyPositionText(position),
      '$startFen - - 0 1',
    );
  });

  test('copies mainline game without branches or comments', () {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7').updateComment('不会复制');

    final text = ClipboardRecordCodec.copyGameText(tree.record);

    expect(text, contains('[FEN "$startFen - - 0 1"]'));
    expect(text, contains('1. 炮二平五'));
    expect(text, contains('马8进7'));
    expect(text, isNot(contains('马2进3')));
    expect(text, isNot(contains('不会复制')));
    expect(text.trimRight().endsWith('*'), isTrue);
  });

  test('pastes FEN as a new root-only record', () {
    final result = ClipboardRecordCodec.parsePasteText('$startFen - - 0 1');

    expect(result.record.currentNodeId, 'root');
    expect(result.record.initialFen, startFen);
  });

  test('pastes App-generated Chinese mainline game text', () {
    const text =
        '''
[FEN "$startFen - - 0 1"]
 1. 炮二平五
    马8进7
 2. 马二进三
 *
''';

    final result = ClipboardRecordCodec.parsePasteText(text);
    final tree = GameRecordTree(result.record);

    expect(tree.currentNode.moveText, '马二进三');
    expect(result.record.nodes, hasLength(4));
  });
}
