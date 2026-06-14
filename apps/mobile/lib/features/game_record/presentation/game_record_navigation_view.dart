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

class _MovePathList extends StatefulWidget {
  const _MovePathList({
    required this.path,
    required this.tree,
    required this.onSelectNode,
  });

  final List<GameNode> path;
  final GameRecordTree tree;
  final ValueChanged<String> onSelectNode;

  @override
  State<_MovePathList> createState() => _MovePathListState();
}

class _MovePathListState extends State<_MovePathList> {
  static const _rowExtent = 40.0;

  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController(
      initialScrollOffset: _targetOffsetFor(widget),
    );
    _scheduleSelectedRowScroll();
  }

  @override
  void didUpdateWidget(_MovePathList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tree.currentNode.id != widget.tree.currentNode.id ||
        oldWidget.path.length != widget.path.length) {
      _scheduleSelectedRowScroll();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: _scrollController,
      itemExtent: _rowExtent,
      itemCount: widget.path.length,
      itemBuilder: (context, index) {
        final node = widget.path[index];
        final selected = node.id == widget.tree.currentNode.id;
        return _HighlightedRow(
          selected: selected,
          child: ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: SizedBox(width: 28, child: Text(_roundLabel(node))),
            title: Text(_nodeLabel(node)),
            onTap: () => widget.onSelectNode(node.id),
          ),
        );
      },
    );
  }

  void _scheduleSelectedRowScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final target = _targetOffsetFor(widget).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    });
  }

  double _targetOffsetFor(_MovePathList widget) {
    final selectedIndex = widget.path.indexWhere(
      (node) => node.id == widget.tree.currentNode.id,
    );
    if (selectedIndex <= 0) {
      return 0;
    }
    return (selectedIndex - 2) * _rowExtent;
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

class _BranchAndCommentPane extends StatefulWidget {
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
  State<_BranchAndCommentPane> createState() => _BranchAndCommentPaneState();
}

class _BranchAndCommentPaneState extends State<_BranchAndCommentPane> {
  late final TextEditingController _commentController;

  @override
  void initState() {
    super.initState();
    _commentController = TextEditingController(
      text: widget.tree.currentNode.comment,
    );
  }

  @override
  void didUpdateWidget(_BranchAndCommentPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextComment = widget.tree.currentNode.comment;
    if (oldWidget.tree.currentNode.id != widget.tree.currentNode.id ||
        _commentController.text != nextComment) {
      _commentController.value = TextEditingValue(
        text: nextComment,
        selection: TextSelection.collapsed(offset: nextComment.length),
      );
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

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
          child: widget.branches.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('\u6682\u65e0\u5206\u652f\u62db\u6cd5'),
                )
              : ListView.builder(
                  itemCount: widget.branches.length,
                  itemBuilder: (context, index) {
                    final node = widget.branches[index];
                    final selected = node.id == widget.selectedBranchId;
                    return _HighlightedRow(
                      selected: selected,
                      child: ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(node.moveText),
                        onTap: () => widget.onSelectBranch(node.id),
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
              controller: _commentController,
              minLines: 3,
              maxLines: 4,
              textAlignVertical: TextAlignVertical.top,
              onChanged: widget.onCommentChanged,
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
