import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ShareNotePreviewScreen extends StatefulWidget {
  const ShareNotePreviewScreen({
    required this.note,
    required this.images,
    super.key,
  });

  final Note note;
  final List<NoteImage> images;

  @override
  State<ShareNotePreviewScreen> createState() => _ShareNotePreviewScreenState();
}

class _ShareNotePreviewScreenState extends State<ShareNotePreviewScreen> {
  final GlobalKey _captureKey = GlobalKey();
  bool _busy = false;

  Future<File> _renderShareImage() async {
    final boundary =
        _captureKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.8);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) {
      throw StateError('无法生成分享图片');
    }

    final bytes = data.buffer.asUint8List();
    final tempDir = await getTemporaryDirectory();
    final file = File(
      path.join(
        tempDir.path,
        'chrononote_share_${widget.note.id ?? DateTime.now().millisecondsSinceEpoch}.png',
      ),
    );
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> _saveImage() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final file = await _renderShareImage();
      await Gal.putImage(file.path, album: '时光便签');
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('图片已保存到系统相册')));
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('保存图片失败：$error')));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _shareImage() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final file = await _renderShareImage();
      await Share.shareXFiles([
        XFile(file.path),
      ], text: '来自时光便签的图片分享');
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('分享图片失败：$error')));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEBDCB9),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF866B59), Color(0xFF775B48)],
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: Navigator.of(context).pop,
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _busy ? null : _saveImage,
                    icon: Icon(
                      Icons.download_rounded,
                      color: _busy ? Colors.white54 : Colors.white,
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : _shareImage,
                    icon: Icon(
                      Icons.ios_share_rounded,
                      color: _busy ? Colors.white54 : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 18, 14, 34),
                child: Center(
                  child: RepaintBoundary(
                    key: _captureKey,
                    child: _SharePaperCanvas(
                      note: widget.note,
                      images: widget.images,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SharePaperCanvas extends StatelessWidget {
  const _SharePaperCanvas({
    required this.note,
    required this.images,
  });

  static const double _editorFontSize = 16;
  static const double _editorTextHeight = 2.0;
  static const double _editorLineHeight = _editorFontSize * _editorTextHeight;
  static const double _editorTopInset = 18;
  static const double _editorLeftInset = 30;
  static const double _imageRightInset = 10;
  static const double _defaultImageAspectRatio = 16 / 10;

  final Note note;
  final List<NoteImage> images;

  @override
  Widget build(BuildContext context) {
    final pieces = _buildPieces(note, images);
    const paperWidth = 720.0;
    const outerHorizontalPadding = 18.0;
    const innerPaperPadding = 18.0;
    final contentWidth =
        paperWidth -
        (outerHorizontalPadding * 2) -
        (innerPaperPadding * 2);
    final imageCardWidth =
        contentWidth - 16 - _editorLeftInset - _imageRightInset;
    final editorTextStyle = const TextStyle(
      fontSize: _editorFontSize,
      height: _editorTextHeight,
      color: AppColors.brown800,
      fontWeight: FontWeight.w400,
    );

    return Container(
      width: paperWidth,
      padding: const EdgeInsets.fromLTRB(
        outerHorizontalPadding,
        20,
        outerHorizontalPadding,
        26,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF3E4C0), Color(0xFFE8D8B1)],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          innerPaperPadding,
          18,
          innerPaperPadding,
          24,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F5EE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFDBCBAE)),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(104, 82, 53, 0.16),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomPaint(
              painter: const _SharePaperPainter(),
              child: Padding(
                padding: const EdgeInsets.only(
                  top: _editorTopInset,
                  bottom: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final piece in pieces)
                      if (piece.text != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            _editorLeftInset,
                            0,
                            8,
                            4,
                          ),
                          child: Text(
                            piece.text!,
                            style: editorTextStyle,
                          ),
                        )
                      else if (piece.image != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            _editorLeftInset,
                            0,
                            _imageRightInset,
                            0,
                          ),
                          child: SizedBox(
                            height:
                                piece.image!.placeholderLines *
                                _editorLineHeight,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: _ShareImageCard(
                                image: piece.image!,
                                width: imageCardWidth,
                              ),
                            ),
                          ),
                        ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 12,
                    color: AppColors.textPlaceholder.withValues(alpha: 0.72),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '由时光便签生成',
                    style: TextStyle(
                      color: AppColors.textPlaceholder.withValues(alpha: 0.82),
                      fontSize: 11,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_SharePiece> _buildPieces(Note note, List<NoteImage> images) {
    final lines = note.plainText.split('\n');
    final pieces = <_SharePiece>[];
    final sortedImages = [...images]
      ..sort((a, b) => a.lineIndex.compareTo(b.lineIndex));
    var cursor = 0;

    for (final image in sortedImages) {
      final safeLine = image.lineIndex.clamp(0, lines.length);
      final text = _joinVisibleLines(lines, cursor, safeLine);
      if (text.isNotEmpty) {
        pieces.add(_SharePiece(text: text));
      }
      pieces.add(_SharePiece(image: image));
      cursor = (safeLine + image.placeholderLines).clamp(0, lines.length);
    }

    final tail = _joinVisibleLines(lines, cursor, lines.length);
    if (tail.isNotEmpty) {
      pieces.add(_SharePiece(text: tail));
    }

    if (pieces.isEmpty) {
      pieces.add(const _SharePiece(text: '空白便签'));
    }
    return pieces;
  }

  String _joinVisibleLines(List<String> lines, int start, int end) {
    return lines.sublist(start, end).join('\n');
  }
}

class _SharePiece {
  const _SharePiece({this.text, this.image});

  final String? text;
  final NoteImage? image;
}

class _ShareImageCard extends StatelessWidget {
  const _ShareImageCard({
    required this.image,
    required this.width,
  });

  final NoteImage image;
  final double width;

  @override
  Widget build(BuildContext context) {
    final aspectRatio = image.width > 0 && image.height > 0
        ? image.width / image.height
        : _SharePaperCanvas._defaultImageAspectRatio;

    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Image.file(
            File(image.localPath),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: const Color(0xFFF0E8D7),
                alignment: Alignment.center,
                child: const Text(
                  '图片加载失败',
                  style: TextStyle(
                    color: Color(0xFF998C78),
                    fontSize: 14,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SharePaperPainter extends CustomPainter {
  const _SharePaperPainter();

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
