import '../../analysis/data/chinese_move_notation.dart';
import '../../board/domain/fen_codec.dart';
import '../../board/domain/move_rules.dart';
import '../../board/domain/position_state.dart';
import '../../board/domain/uci_move.dart';
import 'game_node.dart';
import 'game_record.dart';

class GameRecordTree {
  const GameRecordTree(this.record);

  factory GameRecordTree.initial(PositionState position) {
    final fen = FenCodec.write(position);
    final now = DateTime.now();
    final root = GameNode(
      id: _rootNodeId,
      parentId: null,
      ply: 0,
      beforeFen: null,
      afterFen: fen,
      moveUci: null,
      moveText: '开始',
      comment: '',
      children: const [],
      mainChildId: null,
    );

    return GameRecordTree(
      GameRecord(
        id: _newRecordId(now),
        title: _defaultRecordTitle(now),
        createdAt: now,
        updatedAt: now,
        initialFen: fen,
        rootNodeId: _rootNodeId,
        currentNodeId: _rootNodeId,
        nodes: {_rootNodeId: root},
      ),
    );
  }

  static const _rootNodeId = 'root';

  final GameRecord record;

  GameNode get currentNode => nodeById(record.currentNodeId);

  PositionState get currentPosition => FenCodec.parse(currentNode.afterFen);

  bool get isEmpty => nodeById(record.rootNodeId).children.isEmpty;

  bool get canGoPrevious => currentNode.parentId != null;

  bool get canGoNext => currentNode.mainChildId != null;

  List<GameNode> activeLine() {
    final line = <GameNode>[];
    var node = currentNode;
    while (true) {
      line.add(node);
      final parentId = node.parentId;
      if (parentId == null) {
        break;
      }
      node = nodeById(parentId);
    }

    final orderedLine = line.reversed.toList(growable: true);
    var tail = currentNode;
    while (tail.mainChildId != null) {
      tail = nodeById(tail.mainChildId!);
      orderedLine.add(tail);
    }
    return List.unmodifiable(orderedLine);
  }

  GameNode branchParentForCurrent() {
    final current = currentNode;
    if (current.children.isNotEmpty) {
      return current;
    }

    final parentId = current.parentId;
    if (parentId == null) {
      return current;
    }

    final parent = nodeById(parentId);
    return parent.children.length > 1 ? parent : current;
  }

  GameNode? selectedBranchForCurrent() {
    final branchParent = branchParentForCurrent();
    if (branchParent.children.isEmpty) {
      return null;
    }

    final activeBranch = _directChildBelow(
      ancestor: branchParent,
      descendant: currentNode,
    );
    if (activeBranch != null) {
      return activeBranch;
    }

    final mainChildId = branchParent.mainChildId;
    if (mainChildId == null) {
      return null;
    }
    return nodeById(mainChildId);
  }

  GameNode nodeById(String id) {
    final node = record.nodes[id];
    if (node == null) {
      throw StateError('Missing game node: $id');
    }
    return node;
  }

  GameRecordTree addMove(String uci) {
    final existingChild = _existingChildForMove(currentNode, uci);
    if (existingChild != null) {
      return goToNode(existingChild.id);
    }

    final beforePosition = currentPosition;
    final move = UciMove.parse(uci);
    if (!MoveRules.isLegalMove(beforePosition, move.from, move.to)) {
      throw ArgumentError.value(
        uci,
        'uci',
        'must be legal in current position',
      );
    }

    final converted = uciMoveToChinese(beforePosition, uci);
    final nextId = _nextNodeId(record.nodes.length);
    final nextFen = FenCodec.write(converted.position);
    final nextNode = GameNode(
      id: nextId,
      parentId: currentNode.id,
      ply: currentNode.ply + 1,
      beforeFen: currentNode.afterFen,
      afterFen: nextFen,
      moveUci: converted.move.toString(),
      moveText: converted.notation,
      comment: '',
      children: const [],
      mainChildId: null,
    );
    final nextChildren = [...currentNode.children, nextId];
    final nextParent = currentNode.copyWith(
      children: List.unmodifiable(nextChildren),
      mainChildId: currentNode.mainChildId ?? nextId,
    );
    final nextNodes = Map<String, GameNode>.of(record.nodes)
      ..[nextParent.id] = nextParent
      ..[nextNode.id] = nextNode;

    return GameRecordTree(
      record.copyWith(
        currentNodeId: nextId,
        updatedAt: DateTime.now(),
        nodes: Map.unmodifiable(nextNodes),
      ),
    );
  }

  GameRecordTree goPrevious() {
    final parentId = currentNode.parentId;
    if (parentId == null) {
      return this;
    }
    return goToNode(parentId);
  }

  GameRecordTree goNext() {
    final nextId = currentNode.mainChildId;
    if (nextId == null) {
      return this;
    }
    return goToNode(nextId);
  }

  GameRecordTree goFirst() {
    return goToNode(record.rootNodeId);
  }

  GameRecordTree goLast() {
    final line = activeLine();
    return goToNode(line.last.id);
  }

  GameRecordTree goToNode(String nodeId) {
    nodeById(nodeId);
    return GameRecordTree(record.copyWith(currentNodeId: nodeId));
  }

  GameRecordTree updateComment(String comment) {
    final nextNodes = Map<String, GameNode>.of(record.nodes)
      ..[currentNode.id] = currentNode.copyWith(comment: comment);
    return GameRecordTree(
      record.copyWith(
        updatedAt: DateTime.now(),
        nodes: Map.unmodifiable(nextNodes),
      ),
    );
  }

  GameRecordTree rename(String title) {
    return GameRecordTree(
      record.copyWith(title: title, updatedAt: DateTime.now()),
    );
  }

  GameNode? _existingChildForMove(GameNode parent, String uci) {
    for (final childId in parent.children) {
      final child = nodeById(childId);
      if (child.moveUci == uci) {
        return child;
      }
    }
    return null;
  }

  GameNode? _directChildBelow({
    required GameNode ancestor,
    required GameNode descendant,
  }) {
    var node = descendant;
    while (node.parentId != null) {
      if (node.parentId == ancestor.id) {
        return node;
      }
      node = nodeById(node.parentId!);
    }
    return null;
  }

  static String _nextNodeId(int nodeCount) {
    return 'n$nodeCount';
  }

  static String _newRecordId(DateTime now) {
    return 'local-${now.microsecondsSinceEpoch}';
  }

  static String _defaultRecordTitle(DateTime now) {
    final date =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final time =
        '${now.hour.toString().padLeft(2, '0')}.'
        '${now.minute.toString().padLeft(2, '0')}.'
        '${now.second.toString().padLeft(2, '0')}';
    return '对战 $date $time';
  }
}
