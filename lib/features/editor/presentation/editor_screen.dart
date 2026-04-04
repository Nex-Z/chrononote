import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:chrononote/features/categories/presentation/category_sheet.dart';
import 'package:chrononote/features/editor/presentation/editor_preview_panel.dart'
    show PreviewImageCard;
import 'package:chrononote/features/share/presentation/share_note_preview_screen.dart';
import 'package:chrononote/features/editor/presentation/editor_toolbar.dart';
import 'package:chrononote/features/notes/application/notes_providers.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:chrononote/shared/utils/date_time_utils.dart';
import 'package:chrononote/shared/utils/summary_utils.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _editorOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({required this.noteId, super.key});

  final int noteId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  static const double _editorFontSize = 16;
  static const double _editorTextHeight = 2.0;
  static const double _editorLineHeight = _editorFontSize * _editorTextHeight;
  static const double _editorTopInset = 18;
  static const double _editorBottomInset = 24;
  static const double _editorLeftInset = 28;
  static const double _editorMetaSectionHeight = 44;
  static const double _imageRightInset = 10;
  static const double _imageCardVerticalInsets = 12;
  static const double _defaultImageAspectRatio = 16 / 10;
  static const int _imagePlaceholderLines = 4;
  static const Duration _imageDragStartDelay = Duration(milliseconds: 220);

  final Map<String, TextEditingController> _segmentControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _segmentFocusNodes = <String, FocusNode>{};
  final Map<String, GlobalKey> _segmentBoxKeys = <String, GlobalKey>{};

  Note? _draft;
  List<EditorBlock> _blocks = const <EditorBlock>[];
  Timer? _autosaveTimer;
  bool _loading = true;
  String? _activeSegmentId;
  int? _draggingImageId;
  String? _dragTargetSegmentId;
  int? _dragTargetLocalLine;
  bool _dragUpdateScheduled = false;
  int? _pendingDraggingImageId;
  String? _pendingDragTargetSegmentId;
  int? _pendingDragTargetLocalLine;
  bool _imageLayoutNormalizationScheduled = false;
  double _lastImageCardWidth = 1;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadNote);
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    for (final controller in _segmentControllers.values) {
      controller.dispose();
    }
    for (final focusNode in _segmentFocusNodes.values) {
      focusNode.dispose();
    }
    super.dispose();
  }

  Future<void> _loadNote() async {
    final note = await ref
        .read(noteRepositoryProvider)
        .getNoteById(widget.noteId);
    if (!mounted) {
      return;
    }
    if (note == null) {
      context.pop();
      return;
    }
    _draft = note;
    _blocks = note.blocks.isEmpty
        ? syncBlocksWithPlainText(note.plainText, const <EditorBlock>[])
        : note.blocks;
    setState(() => _loading = false);
  }

  Future<ui.Size?> _readImageSize(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          return ui.Size(
            descriptor.width.toDouble(),
            descriptor.height.toDouble(),
          );
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  double _imageCardWidth(double maxWidth) {
    return math.max<double>(
      1,
      maxWidth - 16 - _editorLeftInset - _imageRightInset,
    );
  }

  double _imageCardHeightForWidth(NoteImage image, double cardWidth) {
    final width = image.width;
    final height = image.height;
    final aspectRatio = width > 0 && height > 0
        ? width / height
        : _defaultImageAspectRatio;
    final imageHeight = cardWidth / aspectRatio;
    return imageHeight + _imageCardVerticalInsets;
  }

  int _placeholderLinesForImage(NoteImage image, double cardWidth) {
    final naturalHeight = _imageCardHeightForWidth(image, cardWidth);
    return math.max(1, (naturalHeight / _editorLineHeight).ceil());
  }

  Future<NoteImage> _resolvedImageMetrics(
    NoteImage image,
    double cardWidth,
  ) async {
    var resolvedImage = image;
    if (resolvedImage.width <= 0 || resolvedImage.height <= 0) {
      final size = await _readImageSize(resolvedImage.localPath);
      if (size != null) {
        resolvedImage = resolvedImage.copyWith(
          width: size.width.round(),
          height: size.height.round(),
        );
      }
    }
    return resolvedImage.copyWith(
      placeholderLines: _placeholderLinesForImage(resolvedImage, cardWidth),
    );
  }

  bool _needsImageLayoutNormalization(
    List<NoteImage> images,
    double imageCardWidth,
  ) {
    for (final image in images) {
      if (image.width <= 0 || image.height <= 0) {
        return true;
      }
      if (_placeholderLinesForImage(image, imageCardWidth) !=
          image.placeholderLines) {
        return true;
      }
    }
    return false;
  }

  Future<Note> _normalizeImageLayout({
    required Note note,
    required List<NoteImage> currentImages,
    required double imageCardWidth,
  }) async {
    if (note.id == null || currentImages.isEmpty) {
      return note;
    }

    final normalizedImages = [...currentImages]
      ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    var normalizedText = note.plainText;
    var noteChanged = false;

    for (var index = 0; index < normalizedImages.length; index += 1) {
      final image = normalizedImages[index];
      final resolvedImage = await _resolvedImageMetrics(image, imageCardWidth);
      if (resolvedImage.width == image.width &&
          resolvedImage.height == image.height &&
          resolvedImage.placeholderLines == image.placeholderLines) {
        normalizedImages[index] = resolvedImage;
        continue;
      }

      normalizedText = _removePlaceholderLines(
        normalizedText,
        image.lineIndex,
        image.placeholderLines,
      );
      normalizedText = _insertPlaceholderLines(
        normalizedText,
        image.lineIndex,
        resolvedImage.placeholderLines,
      );
      final delta = resolvedImage.placeholderLines - image.placeholderLines;
      normalizedImages[index] = resolvedImage;
      noteChanged = noteChanged || delta != 0;
      if (delta == 0) {
        continue;
      }
      for (var later = index + 1; later < normalizedImages.length; later += 1) {
        final next = normalizedImages[later];
        if (next.lineIndex > image.lineIndex) {
          normalizedImages[later] = next.copyWith(
            lineIndex: math.max(0, next.lineIndex + delta),
          );
        }
      }
    }

    final originalsById = <int, NoteImage>{
      for (final image in currentImages)
        if (image.id != null) image.id!: image,
    };
    var imageChanged = false;
    for (final image in normalizedImages) {
      final original = originalsById[image.id];
      if (original == null ||
          original.lineIndex != image.lineIndex ||
          original.placeholderLines != image.placeholderLines ||
          original.width != image.width ||
          original.height != image.height) {
        imageChanged = true;
        await ref.read(imageRepositoryProvider).updateImagePlacement(image);
      }
    }

    if (!noteChanged) {
      return note;
    }
    if (normalizedText == note.plainText && !imageChanged) {
      return note;
    }
    return ref
        .read(noteRepositoryProvider)
        .saveNote(note.copyWith(plainText: normalizedText));
  }

  void _scheduleImageLayoutNormalization(
    List<NoteImage> images,
    double imageCardWidth,
  ) {
    if (_draft == null ||
        _draft!.id == null ||
        _imageLayoutNormalizationScheduled ||
        !_needsImageLayoutNormalization(images, imageCardWidth)) {
      return;
    }
    _imageLayoutNormalizationScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      _imageLayoutNormalizationScheduled = false;
      if (!mounted || _draft == null || _draft!.id == null) {
        return;
      }
      final latestImages = await ref
          .read(imageRepositoryProvider)
          .listImagesByNote(_draft!.id!);
      final normalizedNote = await _normalizeImageLayout(
        note: _draft!,
        currentImages: latestImages,
        imageCardWidth: imageCardWidth,
      );
      if (!mounted) {
        return;
      }
      if (normalizedNote.id == _draft!.id &&
          normalizedNote.plainText != _draft!.plainText) {
        setState(() {
          _draft = normalizedNote;
        });
      }
    });
  }

  void _scheduleAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 500), () async {
      if (_draft == null) {
        return;
      }
      _draft = await ref.read(noteRepositoryProvider).autosaveNote(_draft!);
      if (mounted) {
        setState(() {});
      }
    });
  }

  Future<bool> _deleteIfEmptyNote() async {
    if (_draft?.id == null) {
      return false;
    }
    final images = await ref
        .read(imageRepositoryProvider)
        .listImagesByNote(_draft!.id!);
    final shouldDelete = _draft!.plainText.trim().isEmpty && images.isEmpty;
    if (!shouldDelete) {
      return false;
    }
    await ref.read(noteRepositoryProvider).softDeleteNote(_draft!.id!);
    return true;
  }

  Future<bool> _forceSave() async {
    _autosaveTimer?.cancel();
    if (_draft == null) {
      return false;
    }
    if (await _deleteIfEmptyNote()) {
      return true;
    }
    _draft = await ref.read(noteRepositoryProvider).saveNote(_draft!);
    if (mounted) {
      setState(() {});
    }
    return false;
  }

  Future<bool> _handleBack() async {
    await _forceSave();
    if (mounted) {
      context.pop();
    }
    return false;
  }

  Future<void> _toggleStar() async {
    if (_draft?.id == null) {
      return;
    }
    final repository = ref.read(noteRepositoryProvider);
    await repository.toggleStar(_draft!.id!);
    _draft = await repository.getNoteById(_draft!.id!);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _deleteNote() async {
    if (_draft?.id == null) {
      return;
    }
    await ref.read(noteRepositoryProvider).softDeleteNote(_draft!.id!);
    if (mounted) {
      context.pop();
    }
  }

  Future<void> _showShareSheet(List<NoteImage> images) async {
    if (_draft == null) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF9F7F2),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 52,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('分享便签', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.of(context).pop();
                    Navigator.of(this.context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ShareNotePreviewScreen(
                          note: _draft!,
                          images: images,
                        ),
                      ),
                    );
                  },
                  child: Ink(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.84),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.line.withValues(alpha: 0.9),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2E4C6),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.image_outlined,
                            color: AppColors.brown700,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '作为图片分享',
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: AppColors.brown800,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '生成带预览样式的图片，可保存到相册或分享到其他应用',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textSub),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 16,
                          color: AppColors.textSub,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _assignCategory(List<Category> categories) async {
    final categoryNoteCounts = ref.read(categoryNoteCountsProvider).maybeWhen(
      data: (value) => value,
      orElse: () => const <int, int>{},
    );
    final allNotesCount = ref.read(allNotesCountProvider).maybeWhen(
      data: (value) => value,
      orElse: () => 0,
    );
    final activeFilter = _draft?.categoryId == null
        ? const CategoryFilter.all()
        : CategoryFilter.custom(
            categoryId: _draft!.categoryId!,
            label: _resolveCategoryName(_draft?.categoryId, categories),
          );
    await showCategorySheet(
      context: context,
      ref: ref,
      mode: CategorySheetMode.assign,
      categories: categories,
      categoryNoteCounts: categoryNoteCounts,
      allNotesCount: allNotesCount,
      activeFilter: activeFilter,
      onSelectCategory: (category) async {
        if (_draft == null) {
          return;
        }
        _draft = _draft!.copyWith(
          categoryId: category?.id,
          clearCategoryId: category == null,
        );
        final deleted = await _forceSave();
        if (deleted && mounted) {
          context.pop();
        }
      },
    );
  }

  Future<void> _insertImage(
    List<_EditorTextSegment> segments,
    double imageCardWidth,
  ) async {
    if (_draft?.id == null) {
      return;
    }
    final currentImages = await ref
        .read(imageRepositoryProvider)
        .listImagesByNote(_draft!.id!);
    final targetLine = _resolveImageInsertionLine(
      _currentLineIndex(segments),
      _textLines(_draft!.plainText),
    );
    final result = await ref
        .read(imageRepositoryProvider)
        .pickAndAttachImage(
          _draft!.id!,
          lineIndex: targetLine,
          placeholderLines: _imagePlaceholderLines,
        );
    if (!mounted || result == null) {
      return;
    }
    final insertedImage = await _resolvedImageMetrics(result, imageCardWidth);
    if (insertedImage.width != result.width ||
        insertedImage.height != result.height ||
        insertedImage.placeholderLines != result.placeholderLines) {
      await ref
          .read(imageRepositoryProvider)
          .updateImagePlacement(insertedImage);
    }
    await _applyImageInsertion(insertedImage, currentImages);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('图片已插入当前便签')));
  }

  Future<void> _finishEditing() async {
    for (final focusNode in _segmentFocusNodes.values) {
      focusNode.unfocus();
    }
    final deleted = await _forceSave();
    if (deleted && mounted) {
      context.pop();
    }
  }

  void _clearDragState() {
    _scheduleDragStateUpdate(
      draggingImageId: null,
      dragTargetSegmentId: null,
      dragTargetLocalLine: null,
    );
  }

  void _scheduleDragStateUpdate({
    required int? draggingImageId,
    required String? dragTargetSegmentId,
    required int? dragTargetLocalLine,
  }) {
    if (!mounted) {
      return;
    }
    _pendingDraggingImageId = draggingImageId;
    _pendingDragTargetSegmentId = dragTargetSegmentId;
    _pendingDragTargetLocalLine = dragTargetLocalLine;
    if (_dragUpdateScheduled) {
      return;
    }
    _dragUpdateScheduled = true;

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _dragUpdateScheduled = false;
        return;
      }
      _dragUpdateScheduled = false;
      final nextDraggingImageId = _pendingDraggingImageId;
      final nextDragTargetSegmentId = _pendingDragTargetSegmentId;
      final nextDragTargetLocalLine = _pendingDragTargetLocalLine;
      if (_draggingImageId == nextDraggingImageId &&
          _dragTargetSegmentId == nextDragTargetSegmentId &&
          _dragTargetLocalLine == nextDragTargetLocalLine) {
        return;
      }
      setState(() {
        _draggingImageId = nextDraggingImageId;
        _dragTargetSegmentId = nextDragTargetSegmentId;
        _dragTargetLocalLine = nextDragTargetLocalLine;
      });
    });
  }

  TextEditingController _controllerForSegment(_EditorTextSegment segment) {
    final controller = _segmentControllers.putIfAbsent(
      segment.id,
      () => TextEditingController(text: segment.text),
    );
    if (controller.text != segment.text) {
      final offset = controller.selection.baseOffset;
      controller.value = TextEditingValue(
        text: segment.text,
        selection: TextSelection.collapsed(
          offset: offset < 0
              ? segment.text.length
              : math.min(offset, segment.text.length),
        ),
      );
    }
    return controller;
  }

  FocusNode _focusNodeForSegment(String id) {
    return _segmentFocusNodes.putIfAbsent(id, () {
      final node = FocusNode();
      node.addListener(() {
        if (node.hasFocus) {
          _activeSegmentId = id;
        }
        if (mounted) {
          setState(() {});
        }
      });
      return node;
    });
  }

  GlobalKey _boxKeyForSegment(String id) {
    return _segmentBoxKeys.putIfAbsent(id, GlobalKey.new);
  }

  void _syncSegmentEditors(List<_EditorTextSegment> segments) {
    final activeIds = segments.map((segment) => segment.id).toSet();
    for (final segment in segments) {
      _controllerForSegment(segment);
      _focusNodeForSegment(segment.id);
      _boxKeyForSegment(segment.id);
    }

    final staleControllers = _segmentControllers.keys
        .where((id) => !activeIds.contains(id))
        .toList(growable: false);
    for (final id in staleControllers) {
      _segmentControllers.remove(id)?.dispose();
      _segmentFocusNodes.remove(id)?.dispose();
      _segmentBoxKeys.remove(id);
      if (_activeSegmentId == id) {
        _activeSegmentId = null;
      }
    }
  }

  List<_EditorTextSegment> _buildSegments(
    String plainText,
    List<NoteImage> images,
  ) {
    final lines = _textLines(plainText);
    final sortedImages = [...images]
      ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    final segments = <_EditorTextSegment>[];
    var cursor = 0;

    for (var index = 0; index < sortedImages.length; index += 1) {
      final image = sortedImages[index];
      final start = image.lineIndex.clamp(0, lines.length);
      for (var lineIndex = cursor; lineIndex < start; lineIndex += 1) {
        segments.add(
          _EditorTextSegment(
            id: 'line-$lineIndex',
            startLine: lineIndex,
            endLine: lineIndex + 1,
            text: lines[lineIndex],
          ),
        );
      }
      cursor = math.min(lines.length, start + image.placeholderLines);
    }

    for (var lineIndex = cursor; lineIndex < lines.length; lineIndex += 1) {
      segments.add(
        _EditorTextSegment(
          id: 'line-$lineIndex',
          startLine: lineIndex,
          endLine: lineIndex + 1,
          text: lines[lineIndex],
        ),
      );
    }

    if (segments.isEmpty) {
      segments.add(
        const _EditorTextSegment(
          id: 'line-0',
          startLine: 0,
          endLine: 1,
          text: '',
        ),
      );
    }

    return segments;
  }

  EditorBlock _blockForLine(int lineIndex) {
    if (_blocks.isEmpty) {
      return const EditorBlock(type: EditorBlockType.paragraph, text: '');
    }
    return _blocks[lineIndex.clamp(0, _blocks.length - 1)];
  }

  TextStyle _editorTextStyleForBlock(BuildContext context, EditorBlock block) {
    final base =
        Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontSize: _editorFontSize,
          height: _editorTextHeight,
          fontWeight: block.isBold ? FontWeight.w700 : FontWeight.w400,
          color: block.type == EditorBlockType.quote
              ? AppColors.textSub
              : AppColors.brown800,
        ) ??
        TextStyle(
          fontSize: _editorFontSize,
          height: _editorTextHeight,
          fontWeight: block.isBold ? FontWeight.w700 : FontWeight.w400,
          color: block.type == EditorBlockType.quote
              ? AppColors.textSub
              : AppColors.brown800,
        );

    if (block.type == EditorBlockType.title) {
      return base.copyWith(fontSize: 21, height: 1.45);
    }
    return base;
  }

  TextAlign _textAlignForBlock(EditorBlock block) {
    return block.alignment == EditorAlignment.center
        ? TextAlign.center
        : TextAlign.start;
  }

  Widget? _leadingForBlock(EditorBlock block) {
    switch (block.type) {
      case EditorBlockType.list:
        return const Text(
          '•',
          style: TextStyle(
            color: AppColors.brown700,
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1,
          ),
        );
      case EditorBlockType.todo:
        return Icon(
          block.checked
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded,
          size: 17,
          color: AppColors.brown700,
        );
      case EditorBlockType.quote:
        return Text(
          '﹁',
          style: TextStyle(
            color: AppColors.textSub.withValues(alpha: 0.9),
            fontSize: 26,
            height: 1.0,
            fontWeight: FontWeight.w400,
          ),
        );
      case EditorBlockType.paragraph:
      case EditorBlockType.title:
        return null;
    }
  }

  int _currentLineIndex(List<_EditorTextSegment> segments) {
    if (segments.isEmpty) {
      return 0;
    }
    final segment = segments.cast<_EditorTextSegment?>().firstWhere(
      (item) => item?.id == _activeSegmentId,
      orElse: () => segments.last,
    );
    if (segment == null) {
      return 0;
    }
    final controller = _segmentControllers[segment.id];
    final text = controller?.text ?? segment.text;
    if (text.isEmpty) {
      return segment.startLine;
    }
    final selection = controller?.selection.baseOffset ?? text.length;
    final effectiveOffset = selection < 0 ? text.length : selection;
    final lineOffset = '\n'
        .allMatches(text.substring(0, effectiveOffset))
        .length;
    return segment.startLine + lineOffset;
  }

  List<String> _textLines(String text) {
    if (text.isEmpty) {
      return <String>[];
    }
    return text.split('\n');
  }

  int _resolveImageInsertionLine(int requestedLine, List<String> lines) {
    final safeLine = requestedLine.clamp(0, lines.length);
    if (safeLine < lines.length && lines[safeLine].trim().isNotEmpty) {
      return safeLine + 1;
    }
    return safeLine;
  }

  String _joinLines(List<String> lines) {
    if (lines.isEmpty) {
      return '';
    }
    return lines.join('\n');
  }

  _PaperLayoutMetrics _buildPaperMetrics(
    List<String> logicalLines,
    double maxWidth,
    TextStyle style,
    TextScaler textScaler,
  ) {
    final safeLines = logicalLines.isEmpty ? <String>[''] : logicalLines;
    final visualStarts = <int>[];
    final visualCounts = <int>[];
    var running = 0;

    for (final line in safeLines) {
      visualStarts.add(running);
      final count = _measureVisualLines(
        line.isEmpty ? ' ' : line,
        maxWidth,
        style,
        textScaler,
      );
      visualCounts.add(count);
      running += count;
    }

    return _PaperLayoutMetrics(
      visualStarts: visualStarts,
      visualCounts: visualCounts,
      totalVisualLines: running,
    );
  }

  int _measureVisualLines(
    String text,
    double maxWidth,
    TextStyle style,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      strutStyle: const StrutStyle(
        fontSize: _editorFontSize,
        height: _editorTextHeight,
        forceStrutHeight: true,
      ),
    )..layout(maxWidth: math.max(1, maxWidth));

    return math.max(1, painter.computeLineMetrics().length);
  }

  TextPainter _buildTextPainter(
    String text,
    double maxWidth,
    TextStyle style,
    TextScaler textScaler,
  ) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      strutStyle: const StrutStyle(
        fontSize: _editorFontSize,
        height: _editorTextHeight,
        forceStrutHeight: true,
      ),
    )..layout(maxWidth: math.max(1, maxWidth));
  }

  double _editorCanvasHeight(_PaperLayoutMetrics metrics) {
    final lineCount = math.max(12, metrics.totalVisualLines);
    return _editorTopInset +
        _editorBottomInset +
        (lineCount * _editorLineHeight);
  }

  String _insertPlaceholderLines(String text, int lineIndex, int count) {
    final lines = _textLines(text);
    final safeIndex = lineIndex.clamp(0, lines.length);
    lines.insertAll(safeIndex, List<String>.filled(count, ''));
    return _joinLines(lines);
  }

  String _removePlaceholderLines(String text, int lineIndex, int count) {
    final lines = _textLines(text);
    if (lines.isEmpty) {
      return '';
    }
    final safeStart = lineIndex.clamp(0, lines.length);
    final safeEnd = math.min(lines.length, safeStart + count);
    if (safeStart < safeEnd) {
      lines.removeRange(safeStart, safeEnd);
    }
    return _joinLines(lines);
  }

  String _splitLineAtOffset(String text, int lineIndex, int offset) {
    final lines = _textLines(text);
    if (lineIndex < 0 || lineIndex >= lines.length) {
      return text;
    }
    final line = lines[lineIndex];
    if (offset <= 0 || offset >= line.length) {
      return text;
    }
    lines[lineIndex] = line.substring(0, offset);
    lines.insert(lineIndex + 1, line.substring(offset));
    return _joinLines(lines);
  }

  int _visualDropBoundary({
    required double localDy,
    required int totalVisualLines,
  }) {
    return math.max(
      0,
      math.min(totalVisualLines, (localDy / _editorLineHeight).round()),
    );
  }

  int _logicalInsertionLineForVisualBoundary(
    _PaperLayoutMetrics metrics,
    int visualBoundary,
  ) {
    if (visualBoundary <= 0 || metrics.visualStarts.isEmpty) {
      return 0;
    }
    final previousVisualLine = math.max(0, visualBoundary - 1);
    return math.min(
      metrics.visualStarts.length,
      metrics.logicalLineForVisualLine(previousVisualLine) + 1,
    );
  }

  int? _splitOffsetForVisualBoundary({
    required String lineText,
    required int visualBoundaryWithinLine,
    required double maxWidth,
    required TextStyle style,
    required TextScaler textScaler,
  }) {
    if (lineText.isEmpty || visualBoundaryWithinLine <= 0) {
      return null;
    }
    final painter = _buildTextPainter(lineText, maxWidth, style, textScaler);
    final metrics = painter.computeLineMetrics();
    if (visualBoundaryWithinLine >= metrics.length) {
      return null;
    }
    final targetDy = math.max(
      0.0,
      math.min(
        painter.height - 1,
        (visualBoundaryWithinLine * _editorLineHeight) + 1,
      ),
    );
    final offset = painter.getPositionForOffset(Offset(0, targetDy)).offset;
    if (offset <= 0 || offset >= lineText.length) {
      return null;
    }
    return offset;
  }

  Future<void> _applyDraftText(String plainText, {bool save = true}) async {
    if (_draft == null) {
      return;
    }
    _blocks = syncBlocksWithPlainText(plainText, _blocks);
    _draft = _draft!.copyWith(
      plainText: plainText,
      summary: SummaryUtils.extractSummary(plainText),
      blocksJson: EditorBlock.encodeList(_blocks),
    );
    if (save) {
      final deleted = await _forceSave();
      if (deleted && mounted) {
        context.pop();
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _updateSegmentText(
    _EditorTextSegment segment,
    String newText,
    List<NoteImage> currentImages,
  ) async {
    if (_draft == null) {
      return;
    }
    final lines = _textLines(_draft!.plainText);
    final safeStart = segment.startLine.clamp(0, lines.length);
    final safeEnd = segment.endLine.clamp(safeStart, lines.length);
    final replacement = _textLines(newText);
    final updatedLines = [...lines]
      ..replaceRange(safeStart, safeEnd, replacement);
    final delta = replacement.length - (safeEnd - safeStart);
    if (delta != 0) {
      for (final image in currentImages) {
        if (image.lineIndex >= safeEnd) {
          await ref
              .read(imageRepositoryProvider)
              .updateImagePlacement(
                image.copyWith(lineIndex: math.max(0, image.lineIndex + delta)),
              );
        }
      }
    }
    await _applyDraftText(_joinLines(updatedLines), save: false);
    _scheduleAutosave();
  }

  Future<void> _applyImageInsertion(
    NoteImage insertedImage,
    List<NoteImage> currentImages,
  ) async {
    for (final image in currentImages) {
      if (image.lineIndex >= insertedImage.lineIndex) {
        await ref
            .read(imageRepositoryProvider)
            .updateImagePlacement(
              image.copyWith(
                lineIndex: image.lineIndex + insertedImage.placeholderLines,
              ),
            );
      }
    }
    final updatedText = _insertPlaceholderLines(
      _draft!.plainText,
      insertedImage.lineIndex,
      insertedImage.placeholderLines,
    );
    await _applyDraftText(updatedText);
  }

  Future<void> _removeImage(
    NoteImage image,
    List<NoteImage> currentImages,
  ) async {
    final updatedText = _removePlaceholderLines(
      _draft!.plainText,
      image.lineIndex,
      image.placeholderLines,
    );
    await _applyDraftText(updatedText);
    for (final item in currentImages) {
      if (item.id != image.id && item.lineIndex > image.lineIndex) {
        await ref
            .read(imageRepositoryProvider)
            .updateImagePlacement(
              item.copyWith(
                lineIndex: math.max(0, item.lineIndex - image.placeholderLines),
              ),
            );
      }
    }
    await ref.read(imageRepositoryProvider).deleteImage(image);
  }

  Future<void> _moveImageToLine(
    NoteImage image,
    int rawTargetLine,
    List<NoteImage> currentImages, {
    String? draftText,
  }) async {
    final sourceText = draftText ?? _draft!.plainText;
    final textWithoutImage = _removePlaceholderLines(
      sourceText,
      image.lineIndex,
      image.placeholderLines,
    );
    final linesWithoutImage = _textLines(textWithoutImage);
    final adjustedRawLine = rawTargetLine > image.lineIndex
        ? math.max(0, rawTargetLine - image.placeholderLines)
        : rawTargetLine;
    final targetLine = math.min(
      linesWithoutImage.length,
      math.max(0, adjustedRawLine),
    );
    if (targetLine == image.lineIndex) {
      return;
    }

    final shiftedAfterRemoval = currentImages
        .where((item) => item.id != image.id)
        .map((item) {
          if (item.lineIndex > image.lineIndex) {
            return item.copyWith(
              lineIndex: math.max(0, item.lineIndex - image.placeholderLines),
            );
          }
          return item;
        })
        .toList(growable: false);

    final finalImages = shiftedAfterRemoval
        .map((item) {
          if (item.lineIndex >= targetLine) {
            return item.copyWith(
              lineIndex: item.lineIndex + image.placeholderLines,
            );
          }
          return item;
        })
        .toList(growable: false);

    for (final item in finalImages) {
      await ref.read(imageRepositoryProvider).updateImagePlacement(item);
    }
    await ref
        .read(imageRepositoryProvider)
        .updateImagePlacement(image.copyWith(lineIndex: targetLine));

    final updatedText = _insertPlaceholderLines(
      textWithoutImage,
      targetLine,
      image.placeholderLines,
    );
    await _applyDraftText(updatedText);
  }

  Future<void> _moveImageToSegmentBoundary({
    required NoteImage image,
    required _EditorTextSegment segment,
    required int localVisualBoundary,
    required List<NoteImage> currentImages,
    required double maxWidth,
    required TextStyle style,
    required TextScaler textScaler,
  }) async {
    final segmentLines = _textLines(segment.text);
    final metrics = _buildPaperMetrics(
      segmentLines,
      maxWidth,
      style,
      textScaler,
    );
    final visualBoundary = _visualDropBoundary(
      localDy: localVisualBoundary * _editorLineHeight,
      totalVisualLines: metrics.totalVisualLines,
    );

    var resolvedTargetLine =
        segment.startLine +
        _logicalInsertionLineForVisualBoundary(metrics, visualBoundary);
    var normalizedText = _draft!.plainText;
    var normalizedImages = currentImages;
    var normalizedImage = image;

    if (segmentLines.isNotEmpty && visualBoundary > 0) {
      final previousVisualLine = visualBoundary - 1;
      final logicalLine = metrics.logicalLineForVisualLine(previousVisualLine);
      final logicalStart = metrics.visualOffsetForLogicalLine(logicalLine);
      final logicalEnd = logicalStart + metrics.visualCounts[logicalLine];
      final insideWrappedLine =
          visualBoundary > logicalStart && visualBoundary < logicalEnd;
      if (insideWrappedLine) {
        final splitOffset = _splitOffsetForVisualBoundary(
          lineText: segmentLines[logicalLine],
          visualBoundaryWithinLine: visualBoundary - logicalStart,
          maxWidth: maxWidth,
          style: style,
          textScaler: textScaler,
        );
        if (splitOffset != null) {
          final splitLine = segment.startLine + logicalLine;
          normalizedText = _splitLineAtOffset(
            normalizedText,
            splitLine,
            splitOffset,
          );
          normalizedImages = currentImages
              .map((item) {
                if (item.lineIndex > splitLine) {
                  return item.copyWith(lineIndex: item.lineIndex + 1);
                }
                return item;
              })
              .toList(growable: false);
          if (image.lineIndex > splitLine) {
            normalizedImage = image.copyWith(lineIndex: image.lineIndex + 1);
          }
          resolvedTargetLine = splitLine + 1;
        }
      }
    }

    await _moveImageToLine(
      normalizedImage,
      resolvedTargetLine,
      normalizedImages,
      draftText: normalizedText,
    );
  }

  int _segmentVisualDropBoundary({
    required _EditorTextSegment segment,
    required Offset localOffset,
    required double maxWidth,
    required TextStyle style,
    required TextScaler textScaler,
  }) {
    final metrics = _buildPaperMetrics(
      _textLines(segment.text),
      maxWidth,
      style,
      textScaler,
    );
    return _visualDropBoundary(
      localDy: localOffset.dy,
      totalVisualLines: metrics.totalVisualLines,
    );
  }

  Future<void> _showImagePreview(
    NoteImage image,
    List<NoteImage> currentImages,
  ) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.82),
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(File(image.localPath), fit: BoxFit.contain),
              ),
              Positioned(
                left: 8,
                top: 8,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.96),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async {
                      Navigator.of(context).pop();
                      await _removeImage(image, currentImages);
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.brown700,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.96),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.brown700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _ensureBlocks() {
    if (_blocks.isEmpty) {
      _blocks = const [EditorBlock(type: EditorBlockType.paragraph, text: '')];
    }
  }

  Future<void> _applyBlockMutation(
    List<_EditorTextSegment> segments,
    EditorBlock Function(EditorBlock block) transform,
  ) async {
    if (_draft == null) {
      return;
    }
    _ensureBlocks();
    final lineIndex = _currentLineIndex(segments).clamp(0, _blocks.length - 1);
    final updatedBlocks = [..._blocks];
    updatedBlocks[lineIndex] = transform(updatedBlocks[lineIndex]);
    _blocks = syncBlocksWithPlainText(_draft!.plainText, updatedBlocks);
    _draft = _draft!.copyWith(
      blocksJson: EditorBlock.encodeList(_blocks),
      summary: SummaryUtils.extractSummary(_draft!.plainText),
    );
    setState(() {});
    _scheduleAutosave();
  }

  Widget _buildSegmentField({
    required _EditorTextSegment segment,
    required List<NoteImage> images,
    required TextScaler textScaler,
    required double textWidth,
  }) {
    final block = _blockForLine(segment.startLine);
    final editorTextStyle = _editorTextStyleForBlock(context, block);
    final controller = _controllerForSegment(segment);
    final focusNode = _focusNodeForSegment(segment.id);
    final segmentBoxKey = _boxKeyForSegment(segment.id);
    final segmentLines = _textLines(segment.text);
    final segmentMetrics = _buildPaperMetrics(
      segmentLines,
      textWidth,
      editorTextStyle,
      textScaler,
    );
    final minHeight = math.max(
      _editorLineHeight,
      segmentMetrics.totalVisualLines * _editorLineHeight,
    );
    final showDropGuide =
        _draggingImageId != null && _dragTargetSegmentId == segment.id;
    final guideVisualLine = math.max<int>(
      0,
      math.min<int>(segmentMetrics.totalVisualLines, _dragTargetLocalLine ?? 0),
    );
    final guideTop = math.min(
      math.max(6.0, guideVisualLine * _editorLineHeight),
      math.max(6.0, minHeight - 6),
    );
    final leading = _leadingForBlock(block);

    return DragTarget<NoteImage>(
      onWillAcceptWithDetails: (_) => true,
      onMove: (details) {
        final box =
            segmentBoxKey.currentContext?.findRenderObject() as RenderBox?;
        if (box == null) {
          return;
        }
        final localOffset = box.globalToLocal(details.offset);
        final localLine = _segmentVisualDropBoundary(
          segment: segment,
          localOffset: localOffset,
          maxWidth: textWidth,
          style: editorTextStyle,
          textScaler: textScaler,
        );
        if (_dragTargetSegmentId == segment.id &&
            _dragTargetLocalLine == localLine) {
          return;
        }
        _scheduleDragStateUpdate(
          draggingImageId: _pendingDraggingImageId ?? _draggingImageId,
          dragTargetSegmentId: segment.id,
          dragTargetLocalLine: localLine,
        );
      },
      onLeave: (_) {
        if (_dragTargetSegmentId != segment.id) {
          return;
        }
        _scheduleDragStateUpdate(
          draggingImageId: _pendingDraggingImageId ?? _draggingImageId,
          dragTargetSegmentId: null,
          dragTargetLocalLine: null,
        );
      },
      onAcceptWithDetails: (details) async {
        final box =
            segmentBoxKey.currentContext?.findRenderObject() as RenderBox?;
        if (box == null) {
          return;
        }
        final localOffset = box.globalToLocal(details.offset);
        await _moveImageToSegmentBoundary(
          image: details.data,
          segment: segment,
          localVisualBoundary: _segmentVisualDropBoundary(
            segment: segment,
            localOffset: localOffset,
            maxWidth: textWidth,
            style: editorTextStyle,
            textScaler: textScaler,
          ),
          currentImages: images,
          maxWidth: textWidth,
          style: editorTextStyle,
          textScaler: textScaler,
        );
        _clearDragState();
      },
      builder: (context, candidateData, rejectedData) {
        return Padding(
          key: segmentBoxKey,
          padding: EdgeInsets.fromLTRB(
            _editorLeftInset,
            0,
            8,
            segment.text.isEmpty ? 0 : 4,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (leading != null) ...[
                      SizedBox(
                        width: block.type == EditorBlockType.quote ? 18 : 22,
                        child: Align(
                          alignment: block.type == EditorBlockType.quote
                              ? Alignment.topLeft
                              : Alignment.centerLeft,
                          child: leading,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        maxLines: null,
                        minLines: 1,
                        textAlign: _textAlignForBlock(block),
                        strutStyle: StrutStyle(
                          fontSize: editorTextStyle.fontSize,
                          height: editorTextStyle.height,
                          forceStrutHeight: true,
                        ),
                        style: editorTextStyle.copyWith(
                          decoration: block.type == EditorBlockType.todo &&
                                  block.checked
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          isCollapsed: true,
                        ),
                        onTap: () => _activeSegmentId = segment.id,
                        onChanged: (value) =>
                            _updateSegmentText(segment, value, images),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      opacity: showDropGuide ? 1 : 0,
                      child: _ImageDropGuide(top: guideTop),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final imagesAsync = ref.watch(noteImagesProvider(widget.noteId));
    final images = imagesAsync.valueOrNull ?? const <NoteImage>[];
    final segments = _buildSegments(_draft?.plainText ?? '', images);
    _syncSegmentEditors(segments);
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final isEditing = _segmentFocusNodes.values.any((node) => node.hasFocus);

    if (_loading || _draft == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.brown700),
        ),
      );
    }

    final categoryName = _resolveCategoryName(_draft?.categoryId, categories);

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        await _handleBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _editorOverlayStyle,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: DecoratedBox(
            decoration: const BoxDecoration(color: AppColors.paper),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                children: [
                  Container(
                    padding: EdgeInsets.fromLTRB(
                      8,
                      MediaQuery.paddingOf(context).top + 8,
                      8,
                      8,
                    ),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF84665A), AppColors.brown700],
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () async => _handleBack(),
                          iconSize: 19,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(8),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        if (isEditing) ...[
                          IconButton(
                            onPressed: () =>
                                _insertImage(segments, _lastImageCardWidth),
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(8),
                            icon: const Icon(
                              Icons.image_outlined,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            onPressed: _finishEditing,
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(8),
                            icon: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ] else ...[
                          IconButton(
                            onPressed: _toggleStar,
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(8),
                            icon: Icon(
                              _draft!.isStarred
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: _draft!.isStarred
                                  ? AppColors.gold300
                                  : Colors.white,
                            ),
                          ),
                          IconButton(
                            onPressed: _deleteNote,
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(8),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            onPressed: () => _showShareSheet(images),
                            iconSize: 20,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(8),
                            icon: const Icon(
                              Icons.send_outlined,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final editorTextStyle =
                            Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontSize: _editorFontSize,
                              height: _editorTextHeight,
                              color: AppColors.brown800,
                              fontWeight: FontWeight.w400,
                            ) ??
                            const TextStyle(
                              fontSize: _editorFontSize,
                              height: _editorTextHeight,
                              color: AppColors.brown800,
                              fontWeight: FontWeight.w400,
                            );
                        final textScaler = MediaQuery.textScalerOf(context);
                        final textWidth = math.max<double>(
                          1,
                          constraints.maxWidth - 16 - _editorLeftInset - 8,
                        );
                        final imageCardWidth = _imageCardWidth(
                          constraints.maxWidth,
                        );
                        _lastImageCardWidth = imageCardWidth;
                        _scheduleImageLayoutNormalization(
                          images,
                          imageCardWidth,
                        );
                        final paperMetrics = _buildPaperMetrics(
                          _textLines(_draft!.plainText),
                          textWidth,
                          editorTextStyle,
                          textScaler,
                        );
                        final canvasHeight = _editorCanvasHeight(paperMetrics);
                        final paperMinHeight = math.max<double>(
                          canvasHeight,
                          constraints.maxHeight - _editorMetaSectionHeight,
                        );
                        final sortedImages = [...images]
                          ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
                        final editorChildren = <Widget>[
                          for (
                            var index = 0;
                            index < segments.length;
                            index += 1
                          ) ...[
                            _buildSegmentField(
                              segment: segments[index],
                              images: images,
                              textScaler: textScaler,
                              textWidth: textWidth,
                            ),
                            if (index < sortedImages.length &&
                                _draggingImageId != sortedImages[index].id)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  _editorLeftInset,
                                  0,
                                  10,
                                  0,
                                ),
                                child: PreviewImageCard(
                                  image: sortedImages[index],
                                  slotHeight:
                                      sortedImages[index].placeholderLines *
                                      _editorLineHeight,
                                  displayWidth: imageCardWidth,
                                  onPreview: () => _showImagePreview(
                                    sortedImages[index],
                                    images,
                                  ),
                                  onRemove: () =>
                                      _removeImage(sortedImages[index], images),
                                  isDragging:
                                      _draggingImageId ==
                                      sortedImages[index].id,
                                  dragHandle: LongPressDraggable<NoteImage>(
                                    data: sortedImages[index],
                                    rootOverlay: true,
                                    dragAnchorStrategy:
                                        pointerDragAnchorStrategy,
                                    delay: _imageDragStartDelay,
                                    ignoringFeedbackSemantics: true,
                                    onDragStarted: () {
                                      _scheduleDragStateUpdate(
                                        draggingImageId: sortedImages[index].id,
                                        dragTargetSegmentId: null,
                                        dragTargetLocalLine: null,
                                      );
                                    },
                                    onDragEnd: (_) => _clearDragState(),
                                    onDraggableCanceled: (velocity, offset) =>
                                        _clearDragState(),
                                    onDragCompleted: _clearDragState,
                                    feedback: Material(
                                      color: Colors.transparent,
                                      child: Transform.translate(
                                        offset: const Offset(-196, -52),
                                        child: ExcludeSemantics(
                                          child: _ImageDragFeedback(
                                            image: sortedImages[index],
                                          ),
                                        ),
                                      ),
                                    ),
                                    childWhenDragging: const ExcludeSemantics(
                                      child: _ImageDragHandle(active: false),
                                    ),
                                    child: const ExcludeSemantics(
                                      child: _ImageDragHandle(active: false),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ];

                        return SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  8,
                                  10,
                                  6,
                                ),
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _MetaPill(
                                        label: categoryName,
                                        icon: Icons.edit_note_rounded,
                                        onTap: () =>
                                            _assignCategory(categories),
                                      ),
                                      const SizedBox(width: 8),
                                      _MetaText(
                                        label: DateTimeUtils.formatDisplay(
                                          _draft!.updatedAt,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const _MetaSeparator(),
                                      const SizedBox(width: 8),
                                      _MetaText(
                                        label:
                                            '${_draft!.plainText.characters.length}',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: paperMinHeight,
                                  ),
                                  child: CustomPaint(
                                    painter: _PaperPainter(),
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        top: _editorTopInset,
                                        bottom: _editorBottomInset,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: editorChildren,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (imagesAsync.hasError)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    14,
                                    10,
                                    32,
                                  ),
                                  child: Text('图片加载失败：${imagesAsync.error}'),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (keyboardVisible)
                    EditorToolbar(
                      blocks: _blocks,
                      currentLineIndex: _currentLineIndex(segments),
                      onToggleTitle: () =>
                          _applyBlockMutation(segments, (block) {
                            final nextType = block.type == EditorBlockType.title
                                ? EditorBlockType.paragraph
                                : EditorBlockType.title;
                            return block.copyWith(type: nextType);
                          }),
                      onToggleCenter: () =>
                          _applyBlockMutation(segments, (block) {
                            final nextAlignment =
                                block.alignment == EditorAlignment.center
                                ? EditorAlignment.start
                                : EditorAlignment.center;
                            return block.copyWith(alignment: nextAlignment);
                          }),
                      onToggleList: () =>
                          _applyBlockMutation(segments, (block) {
                            final nextType = block.type == EditorBlockType.list
                                ? EditorBlockType.paragraph
                                : EditorBlockType.list;
                            return block.copyWith(type: nextType);
                          }),
                      onToggleBold: () => _applyBlockMutation(segments, (
                        block,
                      ) {
                        if (block.isBold) {
                          return block.copyWith(spans: const <EditorSpan>[]);
                        }
                        return block.copyWith(
                          spans: [
                            EditorSpan(
                              start: 0,
                              end: block.text.length,
                              bold: true,
                            ),
                          ],
                        );
                      }),
                      onToggleQuote: () =>
                          _applyBlockMutation(segments, (block) {
                            final nextType = block.type == EditorBlockType.quote
                                ? EditorBlockType.paragraph
                                : EditorBlockType.quote;
                            return block.copyWith(type: nextType);
                          }),
                      onToggleTodo: () =>
                          _applyBlockMutation(segments, (block) {
                            if (block.type != EditorBlockType.todo) {
                              return block.copyWith(
                                type: EditorBlockType.todo,
                                checked: false,
                              );
                            }
                            if (!block.checked) {
                              return block.copyWith(checked: true);
                            }
                            return block.copyWith(
                              type: EditorBlockType.paragraph,
                              checked: false,
                            );
                          }),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _resolveCategoryName(int? categoryId, List<Category> categories) {
    if (categoryId == null) {
      return '全部便签';
    }
    for (final category in categories) {
      if (category.id == categoryId) {
        return category.name;
      }
    }
    return '全部便签';
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.brown700.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.brown800),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.brown800,
                fontWeight: FontWeight.w400,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaText extends StatelessWidget {
  const _MetaText({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: AppColors.textSub,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
    );
  }
}

class _MetaSeparator extends StatelessWidget {
  const _MetaSeparator();

  @override
  Widget build(BuildContext context) {
    return Text(
      '|',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: AppColors.textSub,
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final guidePaint = Paint()
      ..color = AppColors.line.withValues(alpha: 0.78)
      ..strokeWidth = 1;
    final marginPaint = Paint()
      ..color = AppColors.textSub.withValues(alpha: 0.24)
      ..strokeWidth = 1;

    const lineHeight = _EditorScreenState._editorLineHeight;
    const topInset = _EditorScreenState._editorTopInset;
    const leftGuide = _EditorScreenState._editorLeftInset - 10;

    for (double y = topInset + lineHeight; y < size.height; y += lineHeight) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guidePaint);
    }
    canvas.drawLine(
      const Offset(leftGuide, 0),
      Offset(leftGuide, size.height),
      marginPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ImageDragHandle extends StatelessWidget {
  const _ImageDragHandle({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: active ? 0.98 : 0.94),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? AppColors.gold500.withValues(alpha: 0.42)
                : AppColors.line.withValues(alpha: 0.7),
          ),
          boxShadow: [
            BoxShadow(
              color: active
                  ? const Color.fromRGBO(177, 142, 69, 0.2)
                  : const Color.fromRGBO(96, 72, 60, 0.08),
              blurRadius: active ? 14 : 6,
              offset: Offset(0, active ? 6 : 3),
            ),
          ],
        ),
        child: Icon(
          Icons.drag_indicator_rounded,
          size: 16,
          color: active ? AppColors.brown700 : AppColors.textSub,
        ),
      ),
    );
  }
}

class _ImageDragFeedback extends StatelessWidget {
  const _ImageDragFeedback({required this.image});

  final NoteImage image;

  @override
  Widget build(BuildContext context) {
    final file = File(image.localPath);
    final imageAspectRatio = image.width > 0 && image.height > 0
        ? image.width / image.height
        : 16 / 10;
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 172,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.gold500.withValues(alpha: 0.46)),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(96, 72, 60, 0.18),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AspectRatio(
                aspectRatio: imageAspectRatio,
                child: file.existsSync()
                    ? Image.file(file, fit: BoxFit.cover)
                    : Container(color: const Color(0xFFF2EEE6)),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.drag_indicator_rounded,
                  size: 16,
                  color: AppColors.brown700,
                ),
                const SizedBox(width: 4),
                Text(
                  '拖到目标行',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.brown700,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageDropGuide extends StatelessWidget {
  const _ImageDropGuide({required this.top});

  final double top;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: top,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: AppColors.gold500.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromRGBO(177, 142, 69, 0.22),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: -2,
            top: top - 4,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: AppColors.gold500,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: top - 28,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.gold500.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                '松手后插入这里',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.brown700,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorTextSegment {
  const _EditorTextSegment({
    required this.id,
    required this.startLine,
    required this.endLine,
    required this.text,
  });

  final String id;
  final int startLine;
  final int endLine;
  final String text;
}

class _PaperLayoutMetrics {
  const _PaperLayoutMetrics({
    required this.visualStarts,
    required this.visualCounts,
    required this.totalVisualLines,
  });

  final List<int> visualStarts;
  final List<int> visualCounts;
  final int totalVisualLines;

  int visualOffsetForLogicalLine(int logicalLine) {
    if (visualStarts.isEmpty || logicalLine <= 0) {
      return 0;
    }
    if (logicalLine >= visualStarts.length) {
      return totalVisualLines;
    }
    return visualStarts[logicalLine];
  }

  int logicalLineForVisualLine(int visualLine) {
    if (visualStarts.isEmpty || visualLine <= 0) {
      return 0;
    }

    for (var index = 0; index < visualStarts.length; index += 1) {
      final start = visualStarts[index];
      final count = visualCounts[index];
      if (visualLine < start + count) {
        return index;
      }
    }

    return visualStarts.length;
  }
}
