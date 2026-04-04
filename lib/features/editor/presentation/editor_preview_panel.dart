import 'dart:io';
import 'dart:math' as math;

import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class EditorPreviewPanel extends StatelessWidget {
  const EditorPreviewPanel({
    required this.blocks,
    required this.links,
    super.key,
  });

  final List<EditorBlock> blocks;
  final List<String> links;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('样式预览', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: 8),
              Text('当前轻 RTF 保存态', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 14),
          if (blocks.isEmpty)
            Text(
              '开始输入后，这里会显示标题、列表、引用、待办和链接预览。',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.textSub),
            )
          else
            ...blocks.map((block) => _PreviewBlock(block: block)),
          if (links.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              '识别到的链接',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: links
                  .map(
                    (link) => ActionChip(
                      backgroundColor: AppColors.linkSoft.withValues(
                        alpha: 0.14,
                      ),
                      side: BorderSide.none,
                      label: Text(
                        link,
                        style: const TextStyle(color: AppColors.linkSoft),
                      ),
                      onPressed: () => launchLink(context, link),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> launchLink(BuildContext context, String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) {
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('无法打开链接：$link')));
    }
  }
}

class PreviewImageCard extends StatelessWidget {
  const PreviewImageCard({
    required this.image,
    required this.onPreview,
    required this.onRemove,
    this.isDragging = false,
    this.showInlineRemoveAction = false,
    this.dragHandle,
    this.slotHeight,
    this.displayWidth,
    super.key,
  });

  final NoteImage image;
  final VoidCallback onPreview;
  final VoidCallback onRemove;
  final bool isDragging;
  final bool showInlineRemoveAction;
  final Widget? dragHandle;
  final double? slotHeight;
  final double? displayWidth;

  @override
  Widget build(BuildContext context) {
    final file = File(image.localPath);
    final imageAspectRatio = image.width > 0 && image.height > 0
        ? image.width / image.height
        : 16 / 10;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            displayWidth ??
            (constraints.maxWidth.isFinite ? constraints.maxWidth : null);
        final naturalCardHeight = cardWidth == null
            ? null
            : (cardWidth / imageAspectRatio) + 12;
        final reservedHeight = slotHeight ?? naturalCardHeight;

        final card = Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPreview,
            borderRadius: BorderRadius.circular(4),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: isDragging ? 0.68 : 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                width: cardWidth,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(
                    color: isDragging
                        ? AppColors.gold500.withValues(alpha: 0.6)
                        : const Color(0xFFD9D5CC),
                    width: isDragging ? 1.2 : 0.7,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDragging
                          ? const Color.fromRGBO(177, 142, 69, 0.16)
                          : const Color.fromRGBO(96, 72, 60, 0.08),
                      blurRadius: isDragging ? 16 : 8,
                      offset: Offset(0, isDragging ? 6 : 3),
                    ),
                  ],
                ),
                child: AspectRatio(
                  aspectRatio: imageAspectRatio,
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.cover)
                      : Container(
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Text('图片文件不存在'),
                        ),
                ),
              ),
            ),
          ),
        );

        final content = reservedHeight == null
            ? card
            : SizedBox(
                height: reservedHeight,
                child: Align(alignment: Alignment.topLeft, child: card),
              );
        final handleTop = naturalCardHeight == null
            ? 0.0
            : math.max(0.0, (naturalCardHeight / 3) - 18);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            content,
            if (showInlineRemoveAction)
              const Positioned(left: -10, top: -10, child: SizedBox.shrink()),
            if (showInlineRemoveAction)
              Positioned(
                left: -10,
                top: -10,
                child: _ImageOverlayButton(
                  icon: Icons.close_rounded,
                  onTap: onRemove,
                ),
              ),
            if (dragHandle != null)
              Positioned(right: -18, top: handleTop, child: dragHandle!),
          ],
        );
      },
    );
  }
}

class _ImageOverlayButton extends StatelessWidget {
  const _ImageOverlayButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.96),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 14, color: const Color(0xFF7A5C4F)),
        ),
      ),
    );
  }
}

class _PreviewBlock extends StatelessWidget {
  const _PreviewBlock({required this.block});

  final EditorBlock block;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(context, block);
    final prefix = _prefixFor(block);
    final content = _buildLinkifiedText(context, block.text, style);

    return Align(
      alignment: block.alignment == EditorAlignment.center
          ? Alignment.center
          : Alignment.centerLeft,
      child: Container(
        width: block.alignment == EditorAlignment.center
            ? null
            : double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: EdgeInsets.only(
          left: block.type == EditorBlockType.quote ? 12 : 0,
        ),
        decoration: BoxDecoration(
          border: block.type == EditorBlockType.quote
              ? const Border(
                  left: BorderSide(color: AppColors.gold500, width: 3),
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (prefix != null) ...[
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: Text(prefix, style: style),
              ),
            ],
            Flexible(child: content),
          ],
        ),
      ),
    );
  }

  String? _prefixFor(EditorBlock block) {
    switch (block.type) {
      case EditorBlockType.list:
        return '•';
      case EditorBlockType.quote:
        return '❝';
      case EditorBlockType.todo:
        return block.checked ? '☑' : '☐';
      case EditorBlockType.paragraph:
      case EditorBlockType.title:
        return null;
    }
  }

  TextStyle _styleFor(BuildContext context, EditorBlock block) {
    final theme = Theme.of(context);
    final base = switch (block.type) {
      EditorBlockType.title => theme.textTheme.headlineMedium!,
      EditorBlockType.quote => theme.textTheme.bodyLarge!.copyWith(
        color: AppColors.brown700,
        fontStyle: FontStyle.italic,
      ),
      _ => theme.textTheme.bodyLarge!,
    };

    return base.copyWith(
      color: AppColors.brown800,
      fontWeight: block.isBold ? FontWeight.w700 : base.fontWeight,
      decoration: block.type == EditorBlockType.todo && block.checked
          ? TextDecoration.lineThrough
          : null,
      height: 1.55,
    );
  }

  Widget _buildLinkifiedText(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final matches = RegExp(r'https?:\/\/[^\s]+').allMatches(text).toList();
    if (matches.isEmpty) {
      return Text(text.isEmpty ? ' ' : text, style: style);
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: text.substring(cursor, match.start), style: style),
        );
      }
      final url = text.substring(match.start, match.end);
      spans.add(
        TextSpan(
          text: url,
          style: style.copyWith(
            color: AppColors.linkSoft,
            decoration: TextDecoration.underline,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => EditorPreviewPanel.launchLink(context, url),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: style));
    }

    return RichText(text: TextSpan(children: spans));
  }
}
