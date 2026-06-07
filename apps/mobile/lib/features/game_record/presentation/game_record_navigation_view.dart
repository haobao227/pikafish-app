import 'package:flutter/material.dart';

import '../domain/game_node.dart';
import '../domain/game_record_tree.dart';

class GameRecordNavigationView extends StatelessWidget {
  const GameRecordNavigationView({
    super.key,
    required this.tree,
    required this.onSelectNode,
    required this.onSelectBranch,
    required this.onCommentChanged,
  });

  final GameRecordTree tree;
  final ValueChanged<String> onSelectNode;
  final ValueChanged<String> onSelectBranch;
  final ValueChanged<String> onCommentChanged;

  @override
  Widget build(BuildContext context) {
    final path = _pathToCurrent();
    final branchParent = _branchParent();
    final branches = branchParent.children
        .map(tree.nodeById)
        .toList(growable: false);

    return SizedBox(
      height: 260,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _MovePathList(
                    path: path,
                    tree: tree,
                    onSelectNode: onSelectNode,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _BranchAndCommentPane(
                    tree: tree,
                    branchParent: branchParent,
                    branches: branches,
                    onSelectBranch: onSelectBranch,
                    onCommentChanged: onCommentChanged,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const _RecordPlaybackBar(),
        ],
      ),
    );
  }

  List<GameNode> _pathToCurrent() {
    final path = <GameNode>[];
    var node = tree.currentNode;
    while (true) {
      path.add(node);
      final parentId = node.parentId;
      if (parentId == null) {
        break;
      }
      node = tree.nodeById(parentId);
    }
    return path.reversed.toList(growable: false);
  }

  GameNode _branchParent() {
    final current = tree.currentNode;
    if (current.children.isNotEmpty) {
      return current;
    }

    final parentId = current.parentId;
    if (parentId == null) {
      return current;
    }

    final parent = tree.nodeById(parentId);
    return parent.children.length > 1 ? parent : current;
  }
}

class _MovePathList extends StatelessWidget {
  const _MovePathList({
    required this.path,
    required this.tree,
    required this.onSelectNode,
  });

  final List<GameNode> path;
  final GameRecordTree tree;
  final ValueChanged<String> onSelectNode;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: path.length,
      itemBuilder: (context, index) {
        final node = path[index];
        final selected = node.id == tree.currentNode.id;
        return _HighlightedRow(
          selected: selected,
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: SizedBox(width: 28, child: Text(_roundLabel(node))),
            title: Text(_nodeLabel(node)),
            onTap: () => onSelectNode(node.id),
          ),
        );
      },
    );
  }

  String _roundLabel(GameNode node) {
    if (node.ply == 0) {
      return '';
    }
    if (node.ply.isOdd) {
      return '${(node.ply + 1) ~/ 2}.';
    }
    return '';
  }

  String _nodeLabel(GameNode node) {
    if (node.ply == 0) {
      return '开始 (0)';
    }
    return '${node.moveText} (${node.ply})';
  }
}

class _BranchAndCommentPane extends StatelessWidget {
  const _BranchAndCommentPane({
    required this.tree,
    required this.branchParent,
    required this.branches,
    required this.onSelectBranch,
    required this.onCommentChanged,
  });

  final GameRecordTree tree;
  final GameNode branchParent;
  final List<GameNode> branches;
  final ValueChanged<String> onSelectBranch;
  final ValueChanged<String> onCommentChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Text('分支招法:'),
        ),
        SizedBox(
          height: 84,
          child: branches.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('暂无分支招法'),
                )
              : ListView.builder(
                  itemCount: branches.length,
                  itemBuilder: (context, index) {
                    final node = branches[index];
                    final selected =
                        node.id == branchParent.mainChildId ||
                        node.id == tree.currentNode.id;
                    return _HighlightedRow(
                      selected: selected,
                      child: ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(node.moveText),
                        onTap: () => onSelectBranch(node.id),
                      ),
                    );
                  },
                ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Text('注释(可编辑)'),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextFormField(
              minLines: 3,
              maxLines: 4,
              initialValue: tree.currentNode.comment,
              textAlignVertical: TextAlignVertical.top,
              onChanged: onCommentChanged,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(8),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HighlightedRow extends StatelessWidget {
  const _HighlightedRow({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFE8E6FF) : Colors.transparent,
      child: child,
    );
  }
}

class _RecordPlaybackBar extends StatelessWidget {
  const _RecordPlaybackBar();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(onPressed: () {}, child: const Text('播放')),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(onPressed: () {}, child: const Text('<<')),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(onPressed: () {}, child: const Text('<')),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(onPressed: () {}, child: const Text('>')),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(onPressed: () {}, child: const Text('>>')),
        ),
      ],
    );
  }
}
