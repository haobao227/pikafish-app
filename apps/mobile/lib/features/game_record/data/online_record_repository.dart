import '../../board/domain/fen_codec.dart';
import '../domain/game_record.dart';
import '../domain/game_record_tree.dart';
import '../domain/online_record.dart';

abstract class OnlineRecordRepository {
  Future<List<OnlineRecordCategory>> loadCategories();

  Future<List<OnlineRecordSummary>> loadRecords(String categoryId);

  Future<GameRecord> downloadRecord(String recordId);
}

class MockOnlineRecordRepository implements OnlineRecordRepository {
  MockOnlineRecordRepository();

  static const _startFen =
      'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w';

  static final _updatedAt = DateTime.parse('2026-06-13T12:00:00+08:00');

  late final List<OnlineRecordCategory> _categories = [
    OnlineRecordCategory(
      id: 'cat-midgame-wuliupao',
      title: '中局-五六炮攻杀技巧',
      sortOrder: 10,
      recordCount: _recordsByCategory['cat-midgame-wuliupao']!.length,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      updatedAt: _updatedAt,
    ),
    OnlineRecordCategory(
      id: 'cat-opening',
      title: '开局',
      sortOrder: 20,
      recordCount: _recordsByCategory['cat-opening']!.length,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      updatedAt: _updatedAt,
    ),
    OnlineRecordCategory(
      id: 'cat-endgame',
      title: '残局',
      sortOrder: 30,
      recordCount: _recordsByCategory['cat-endgame']!.length,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      updatedAt: _updatedAt,
    ),
  ];

  late final Map<String, List<OnlineRecordSummary>> _recordsByCategory = {
    'cat-midgame-wuliupao': [
      _summary(
        id: 'rec-wuliupao-001',
        categoryId: 'cat-midgame-wuliupao',
        title: '五六炮炮8进4变',
        version: 1,
      ),
      _summary(
        id: 'rec-wuliupao-002',
        categoryId: 'cat-midgame-wuliupao',
        title: '五六炮之车八进五车二平三',
        version: 1,
      ),
      _summary(
        id: 'rec-wuliupao-003',
        categoryId: 'cat-midgame-wuliupao',
        title: '五六炮之黑退窝心马',
        version: 1,
      ),
    ],
    'cat-opening': [
      _summary(
        id: 'rec-opening-001',
        categoryId: 'cat-opening',
        title: '当头炮局例',
        version: 1,
      ),
      _summary(
        id: 'rec-opening-002',
        categoryId: 'cat-opening',
        title: '屏风马布局',
        version: 1,
      ),
    ],
    'cat-endgame': [
      _summary(
        id: 'rec-endgame-001',
        categoryId: 'cat-endgame',
        title: '单车例胜',
        version: 1,
      ),
    ],
  };

  @override
  Future<List<OnlineRecordCategory>> loadCategories() async {
    return List<OnlineRecordCategory>.unmodifiable(_categories);
  }

  @override
  Future<List<OnlineRecordSummary>> loadRecords(String categoryId) async {
    return List<OnlineRecordSummary>.unmodifiable(
      _recordsByCategory[categoryId] ?? const [],
    );
  }

  @override
  Future<GameRecord> downloadRecord(String recordId) async {
    final summary = _allSummaries()
        .where((item) => item.id == recordId)
        .firstOrNull;
    if (summary == null) {
      throw StateError('Missing online record: $recordId');
    }

    final tree = GameRecordTree.initial(
      FenCodec.parse(_startFen),
    ).addMove('h2e2').addMove('h9g7').rename(summary.title);
    return tree.record.copyWith(
      source: 'subscription',
      remoteRecordId: summary.id,
      remoteCategoryId: summary.categoryId,
      remoteVersion: summary.version,
      remoteChecksum: summary.checksum,
      downloadedAt: DateTime.now(),
    );
  }

  Iterable<OnlineRecordSummary> _allSummaries() {
    return _recordsByCategory.values.expand((records) => records);
  }

  static OnlineRecordSummary _summary({
    required String id,
    required String categoryId,
    required String title,
    required int version,
  }) {
    return OnlineRecordSummary(
      id: id,
      categoryId: categoryId,
      title: title,
      fileName: '$title.pfc',
      version: version,
      checksum: 'sha256:$id-v$version',
      sizeBytes: 58320,
      accessTier: 'free',
      entitlementKey: null,
      locked: false,
      updatedAt: _updatedAt,
    );
  }
}
