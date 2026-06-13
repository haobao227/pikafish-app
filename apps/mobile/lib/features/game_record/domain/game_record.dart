import 'game_node.dart';

class GameRecord {
  const GameRecord({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.initialFen,
    required this.rootNodeId,
    required this.currentNodeId,
    required this.nodes,
    this.source,
    this.remoteRecordId,
    this.remoteCategoryId,
    this.remoteVersion,
    this.remoteChecksum,
    this.downloadedAt,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String initialFen;
  final String rootNodeId;
  final String currentNodeId;
  final Map<String, GameNode> nodes;
  final String? source;
  final String? remoteRecordId;
  final String? remoteCategoryId;
  final int? remoteVersion;
  final String? remoteChecksum;
  final DateTime? downloadedAt;

  GameRecord copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? initialFen,
    String? rootNodeId,
    String? currentNodeId,
    Map<String, GameNode>? nodes,
    String? source,
    String? remoteRecordId,
    String? remoteCategoryId,
    int? remoteVersion,
    String? remoteChecksum,
    DateTime? downloadedAt,
  }) {
    return GameRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      initialFen: initialFen ?? this.initialFen,
      rootNodeId: rootNodeId ?? this.rootNodeId,
      currentNodeId: currentNodeId ?? this.currentNodeId,
      nodes: nodes ?? this.nodes,
      source: source ?? this.source,
      remoteRecordId: remoteRecordId ?? this.remoteRecordId,
      remoteCategoryId: remoteCategoryId ?? this.remoteCategoryId,
      remoteVersion: remoteVersion ?? this.remoteVersion,
      remoteChecksum: remoteChecksum ?? this.remoteChecksum,
      downloadedAt: downloadedAt ?? this.downloadedAt,
    );
  }
}
