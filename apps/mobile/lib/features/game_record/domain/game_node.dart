import '../../board/domain/uci_move.dart';

class GameNode {
  const GameNode({
    required this.id,
    required this.parentId,
    required this.ply,
    required this.beforeFen,
    required this.afterFen,
    required this.moveUci,
    required this.moveText,
    required this.comment,
    required this.children,
    required this.mainChildId,
  });

  final String id;
  final String? parentId;
  final int ply;
  final String? beforeFen;
  final String afterFen;
  final String? moveUci;
  final String moveText;
  final String comment;
  final List<String> children;
  final String? mainChildId;

  UciMove? get parsedMove {
    final value = moveUci;
    if (value == null) {
      return null;
    }
    return UciMove.parse(value);
  }

  GameNode copyWith({
    String? comment,
    List<String>? children,
    String? mainChildId,
  }) {
    return GameNode(
      id: id,
      parentId: parentId,
      ply: ply,
      beforeFen: beforeFen,
      afterFen: afterFen,
      moveUci: moveUci,
      moveText: moveText,
      comment: comment ?? this.comment,
      children: children ?? this.children,
      mainChildId: mainChildId ?? this.mainChildId,
    );
  }
}
