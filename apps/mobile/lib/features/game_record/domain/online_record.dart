class OnlineRecordCategory {
  const OnlineRecordCategory({
    required this.id,
    required this.title,
    required this.sortOrder,
    required this.recordCount,
    required this.accessTier,
    required this.entitlementKey,
    required this.locked,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final int sortOrder;
  final int recordCount;
  final String accessTier;
  final String? entitlementKey;
  final bool locked;
  final DateTime updatedAt;
}

class OnlineRecordSummary {
  const OnlineRecordSummary({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.fileName,
    required this.version,
    required this.checksum,
    required this.sizeBytes,
    required this.accessTier,
    required this.entitlementKey,
    required this.locked,
    required this.updatedAt,
  });

  final String id;
  final String categoryId;
  final String title;
  final String fileName;
  final int version;
  final String checksum;
  final int sizeBytes;
  final String accessTier;
  final String? entitlementKey;
  final bool locked;
  final DateTime updatedAt;
}
