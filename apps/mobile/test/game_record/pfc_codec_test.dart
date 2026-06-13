import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/data/pfc_codec.dart';
import 'package:pikafish_mobile/features/game_record/domain/game_record_tree.dart';

void main() {
  const startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  test('encodes and decodes a branching PFC record', () {
    var tree = GameRecordTree.initial(FenCodec.parse(startFen));
    tree = tree.addMove('h2e2').addMove('h9g7');
    tree = tree.goPrevious().addMove('b9c7');
    tree = tree.updateComment('测试注释');

    final encoded = PfcCodec.encode(tree.record);
    final decoded = PfcCodec.decode(encoded);

    expect(decoded.currentNodeId, tree.record.currentNodeId);
    expect(decoded.nodes, hasLength(tree.record.nodes.length));
    expect(decoded.nodes[decoded.currentNodeId]!.comment, '测试注释');
    expect(jsonDecode(encoded)['format'], 'pikafish.pfc');
    expect(jsonDecode(encoded)['pfcVersion'], 1);
  });

  test('preserves subscription source metadata', () {
    final downloadedAt = DateTime.parse('2026-06-13T12:30:00+08:00');
    final record = GameRecordTree.initial(FenCodec.parse(startFen))
        .addMove('h2e2')
        .rename('online sample')
        .record
        .copyWith(
          source: 'subscription',
          remoteRecordId: 'rec-001',
          remoteCategoryId: 'cat-001',
          remoteVersion: 3,
          remoteChecksum: 'sha256:abc123',
          downloadedAt: downloadedAt,
        );

    final decoded = PfcCodec.decode(PfcCodec.encode(record));

    expect(decoded.source, 'subscription');
    expect(decoded.remoteRecordId, 'rec-001');
    expect(decoded.remoteCategoryId, 'cat-001');
    expect(decoded.remoteVersion, 3);
    expect(decoded.remoteChecksum, 'sha256:abc123');
    expect(decoded.downloadedAt, downloadedAt);
  });

  test('rejects non-PFC json', () {
    expect(() => PfcCodec.decode('{"format":"other"}'), throwsFormatException);
  });
}
