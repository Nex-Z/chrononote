import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';

class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    required this.blocks,
    required this.currentLineIndex,
    required this.onToggleTitle,
    required this.onToggleCenter,
    required this.onToggleList,
    required this.onToggleBold,
    required this.onToggleQuote,
    required this.onToggleTodo,
    super.key,
  });

  final List<EditorBlock> blocks;
  final int currentLineIndex;
  final VoidCallback onToggleTitle;
  final VoidCallback onToggleCenter;
  final VoidCallback onToggleList;
  final VoidCallback onToggleBold;
  final VoidCallback onToggleQuote;
  final VoidCallback onToggleTodo;

  @override
  Widget build(BuildContext context) {
    final current = blocks.isEmpty
        ? const EditorBlock(type: EditorBlockType.paragraph, text: '')
        : blocks[currentLineIndex.clamp(0, blocks.length - 1)];

    return Container(
      color: const Color(0xFFF1DFAD),
      padding: const EdgeInsets.only(bottom: 6),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: _ToolbarButton(
                label: '标题',
                symbol: 'H',
                active: current.type == EditorBlockType.title,
                onTap: onToggleTitle,
              ),
            ),
            Expanded(
              child: _ToolbarButton(
                label: '居中',
                symbol: '≡',
                active: current.alignment == EditorAlignment.center,
                onTap: onToggleCenter,
              ),
            ),
            Expanded(
              child: _ToolbarButton(
                label: '列表',
                symbol: '☰',
                active: current.type == EditorBlockType.list,
                onTap: onToggleList,
              ),
            ),
            Expanded(
              child: _ToolbarButton(
                label: '粗体',
                symbol: 'B',
                active: current.isBold,
                onTap: onToggleBold,
              ),
            ),
            Expanded(
              child: _ToolbarButton(
                label: '引用',
                symbol: '❝',
                active: current.type == EditorBlockType.quote,
                onTap: onToggleQuote,
              ),
            ),
            Expanded(
              child: _ToolbarButton(
                label: '待办',
                symbol: '☑',
                active: current.type == EditorBlockType.todo,
                onTap: onToggleTodo,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.label,
    required this.symbol,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String symbol;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(
              color: const Color(0xFFBE9B5E).withValues(alpha: 0.35),
            ),
          ),
          color: active
              ? AppColors.gold500.withValues(alpha: 0.22)
              : Colors.transparent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              symbol,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: active
                    ? AppColors.brown800
                    : const Color(0xFFC08F4D),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: active
                    ? AppColors.brown800
                    : const Color(0xFFC08F4D),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
