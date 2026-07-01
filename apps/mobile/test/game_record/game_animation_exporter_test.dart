import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/app/pikafish_app.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';
import 'package:pikafish_mobile/features/game_record/export/game_animation_exporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('renders current game line as gif frames', () async {
    var tree = GameRecordTree.initial(FenCodec.parse(pikafishStartingFen));
    tree = tree.addMove('h2e2');
    tree = tree.addMove('h9g7');

    final gif =
        await const GameAnimationGifRenderer(
          frameDurationMs: 80,
          lastFrameDurationMs: 80,
        ).render(
          record: tree.record,
          currentNodeId: tree.currentNode.id,
          boardThemeId: 'wood2',
          flipped: false,
        );

    expect(gif.frameCount, 3);
    expect(String.fromCharCodes(gif.bytes.take(3)), 'GIF');
  });
}
