import 'dart:convert';

import '../domain/game_node.dart';
import '../domain/game_record.dart';

class PfcCodec {
  const PfcCodec._();

  static const format = 'pikafish.pfc';
  static const version = 1;

  static String encode(GameRecord record) {
    return jsonEncode({
      'format': format,
      'pfcVersion': version,
      'type': 'xiangqi_game',
      'id': record.id,
      'title': record.title,
      'createdAt': record.createdAt.toIso8601String(),
      'updatedAt': record.updatedAt.toIso8601String(),
      'initialFen': record.initialFen,
      'rootNodeId': record.rootNodeId,
      'currentNodeId': record.currentNodeId,
      if (record.source != null) 'source': record.source,
      if (record.remoteRecordId != null)
        'remoteRecordId': record.remoteRecordId,
      if (record.remoteCategoryId != null)
        'remoteCategoryId': record.remoteCategoryId,
      if (record.remoteVersion != null) 'remoteVersion': record.remoteVersion,
      if (record.remoteChecksum != null)
        'remoteChecksum': record.remoteChecksum,
      if (record.downloadedAt != null)
        'downloadedAt': record.downloadedAt!.toIso8601String(),
      'nodes': record.nodes.values.map(_nodeToJson).toList(growable: false),
    });
  }

  static GameRecord decode(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected PFC json object');
    }
    if (decoded['format'] != format) {
      throw const FormatException('Expected pikafish.pfc format');
    }
    if (decoded['pfcVersion'] != version) {
      throw const FormatException('Unsupported PFC version');
    }

    final nodesJson = _requiredList(decoded, 'nodes');
    final nodes = <String, GameNode>{};
    for (final nodeJson in nodesJson) {
      final node = _nodeFromJson(_asMap(nodeJson, 'node'));
      nodes[node.id] = node;
    }

    final rootNodeId = _requiredString(decoded, 'rootNodeId');
    final currentNodeId = _requiredString(decoded, 'currentNodeId');
    if (!nodes.containsKey(rootNodeId)) {
      throw const FormatException('PFC root node is missing');
    }
    if (!nodes.containsKey(currentNodeId)) {
      throw const FormatException('PFC current node is missing');
    }

    return GameRecord(
      id: _requiredString(decoded, 'id'),
      title: _requiredString(decoded, 'title'),
      createdAt: DateTime.parse(_requiredString(decoded, 'createdAt')),
      updatedAt: DateTime.parse(_requiredString(decoded, 'updatedAt')),
      initialFen: _requiredString(decoded, 'initialFen'),
      rootNodeId: rootNodeId,
      currentNodeId: currentNodeId,
      nodes: Map.unmodifiable(nodes),
      source: _nullableString(decoded, 'source'),
      remoteRecordId: _nullableString(decoded, 'remoteRecordId'),
      remoteCategoryId: _nullableString(decoded, 'remoteCategoryId'),
      remoteVersion: _nullableInt(decoded, 'remoteVersion'),
      remoteChecksum: _nullableString(decoded, 'remoteChecksum'),
      downloadedAt: _nullableDateTime(decoded, 'downloadedAt'),
    );
  }

  static Map<String, Object?> _nodeToJson(GameNode node) {
    return {
      'id': node.id,
      'parentId': node.parentId,
      'ply': node.ply,
      'beforeFen': node.beforeFen,
      'afterFen': node.afterFen,
      'moveUci': node.moveUci,
      'moveText': node.moveText,
      'comment': node.comment,
      'children': node.children,
      'mainChildId': node.mainChildId,
    };
  }

  static GameNode _nodeFromJson(Map<String, dynamic> json) {
    return GameNode(
      id: _requiredString(json, 'id'),
      parentId: _nullableString(json, 'parentId'),
      ply: _requiredInt(json, 'ply'),
      beforeFen: _nullableString(json, 'beforeFen'),
      afterFen: _requiredString(json, 'afterFen'),
      moveUci: _nullableString(json, 'moveUci'),
      moveText: _requiredString(json, 'moveText'),
      comment: _stringOrDefault(json, 'comment', ''),
      children: List<String>.unmodifiable(
        _requiredList(json, 'children').map((value) {
          if (value is String) {
            return value;
          }
          throw const FormatException('PFC node child id must be a string');
        }),
      ),
      mainChildId: _nullableString(json, 'mainChildId'),
    );
  }

  static Map<String, dynamic> _asMap(Object? value, String label) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    throw FormatException('Expected $label object');
  }

  static List<Object?> _requiredList(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is List<Object?>) {
      return value;
    }
    throw FormatException('Expected list field "$key"');
  }

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is String) {
      return value;
    }
    throw FormatException('Expected string field "$key"');
  }

  static String? _nullableString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null || value is String) {
      return value;
    }
    throw FormatException('Expected nullable string field "$key"');
  }

  static String _stringOrDefault(
    Map<String, dynamic> json,
    String key,
    String defaultValue,
  ) {
    final value = json[key];
    if (value == null) {
      return defaultValue;
    }
    if (value is String) {
      return value;
    }
    throw FormatException('Expected string field "$key"');
  }

  static int _requiredInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is int) {
      return value;
    }
    throw FormatException('Expected int field "$key"');
  }

  static int? _nullableInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null || value is int) {
      return value;
    }
    throw FormatException('Expected nullable int field "$key"');
  }

  static DateTime? _nullableDateTime(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) {
      return null;
    }
    if (value is String) {
      return DateTime.parse(value);
    }
    throw FormatException('Expected nullable datetime string field "$key"');
  }
}
