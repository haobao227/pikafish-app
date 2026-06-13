import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/game_record/data/online_record_repository.dart';

void main() {
  test(
    'mock repository exposes categories, records, and downloadable PFC data',
    () async {
      final repository = MockOnlineRecordRepository();

      final categories = await repository.loadCategories();
      expect(categories, isNotEmpty);
      expect(categories.first.locked, isFalse);
      expect(categories.first.recordCount, greaterThan(0));

      final records = await repository.loadRecords(categories.first.id);
      expect(records, isNotEmpty);
      expect(records.first.categoryId, categories.first.id);
      expect(records.first.locked, isFalse);

      final record = await repository.downloadRecord(records.first.id);
      expect(record.source, 'subscription');
      expect(record.remoteRecordId, records.first.id);
      expect(record.remoteCategoryId, categories.first.id);
      expect(record.remoteVersion, records.first.version);
      expect(record.remoteChecksum, records.first.checksum);
      expect(record.downloadedAt, isNotNull);
    },
  );
}
