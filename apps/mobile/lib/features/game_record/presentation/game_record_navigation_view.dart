import 'package:flutter/material.dart';

import '../domain/game_node.dart';
import '../domain/game_record_tree.dart';

class GameRecordNavigationView extends StatelessWidget {
  const GameRecordNavigationView({
    super.key,
    required this.tree,
    this.isPlaying = false,
    required this.onSelectNode,
    required this.onSelectBranch,
    required this.onCommentChanged,
    this.onTogglePlayback,
    this.onGoFirst,
    this.onGoPrevious,
    this.onGoNext,
    this.onGoLast,
  });

  final GameRecordTree tree;
  final bool isPlaying;
  final ValueChanged<String> onSelectNode;
  final ValueChanged<String> onSelectBranch;
  final ValueChanged<String> onCommentChanged;
  final VoidCallback? onTogglePlayback;
  final VoidCallback? onGoFirst;
  final VoidCallback? onGoPrevious;
  final VoidCallback? onGoNext;
  final VoidCallback? onGoLast;

  @override
  Widget build(BuildContext context) {
    final path = tree.activeLine();
    final branchParent = tree.branchParentForCurrent();
    final branches = branchParent.children
        .map(tree.nodeById)
        .toList(growable: false);
    final selectedBranchId = tree.selectedBranchForCurrent()?.id;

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
                    branches: branches,
                    selectedBranchId: selectedBranchId,
                    onSelectBranch: onSelectBranch,
                    onCommentChanged: onCommentChanged,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _RecordPlaybackBar(
            isPlaying: isPlaying,
            canGoFirst: tree.currentNode.parentId != null,
            canGoPrevious: tree.canGoPrevious,
            canGoNext: tree.canGoNext,
            canGoLast: tree.activeLine().last.id != tree.currentNode.id,
            onTogglePlayback: onTogglePlayback,
            onGoFirst: onGoFirst,
            onGoPrevious: onGoPrevious,
            onGoNext: onGoNext,
            onGoLast: onGoLast,
          ),
        ],
      ),
    );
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
      return '\u5f00\u59cb (0)';
    }
    return '${node.moveText} (${node.ply})';
  }
}

class _BranchAndCommentPane extends StatelessWidget {
  const _BranchAndCommentPane({
    required this.tree,
    required this.branches,
    required this.selectedBranchId,
    required this.onSelectBranch,
    required this.onCommentChanged,
  });

  final GameRecordTree tree;
  final List<GameNode> branches;
  final String? selectedBranchId;
  final ValueChanged<String> onSelectBranch;
  final ValueChanged<String> onCommentChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Text('\u5206\u652f\u62db\u6cd5:'),
        ),
        SizedBox(
          height: 84,
          child: branches.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('\u6682\u65e0\u5206\u652f\u62db\u6cd5'),
                )
              : ListView.builder(
                  itemCount: branches.length,
                  itemBuilder: (context, index) {
                    final node = branches[index];
                    final selected = node.id == selectedBranchId;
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
          child: Text('\u6ce8\u91ca(\u53ef\u7f16\u8f91)'),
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
  const _RecordPlaybackBar({
    required this.isPlaying,
    required this.canGoFirst,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.canGoLast,
    this.onTogglePlayback,
    this.onGoFirst,
    this.onGoPrevious,
    this.onGoNext,
    this.onGoLast,
  });

  final bool isPlaying;
  final bool canGoFirst;
  final bool canGoPrevious;
  final bool canGoNext;
  final bool canGoLast;
  final VoidCallback? onTogglePlayback;
  final VoidCallback? onGoFirst;
  final VoidCallback? onGoPrevious;
  final VoidCallback? onGoNext;
  final VoidCallback? onGoLast;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: isPlaying || canGoNext ? onTogglePlayback : null,
            child: Text(isPlaying ? '\u6682\u505c' : '\u64ad\u653e'),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(
            onPressed: canGoFirst ? onGoFirst : null,
            child: const Text('<<'),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(
            onPressed: canGoPrevious ? onGoPrevious : null,
            child: const Text('<'),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(
            onPressed: canGoNext ? onGoNext : null,
            child: const Text('>'),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: OutlinedButton(
            onPressed: canGoLast ? onGoLast : null,
            child: const Text('>>'),
          ),
        ),
      ],
    );
  }
}
