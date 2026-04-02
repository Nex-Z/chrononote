import 'dart:io';
import 'dart:ui' as ui;

import 'package:chrononote/data/database/app_database.dart';
import 'package:chrononote/data/repositories/change_bus.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:chrononote/domain/repositories/image_repository.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class SqfliteImageRepository implements ImageRepository {
  SqfliteImageRepository({
    required AppDatabase database,
    required ChangeBus changeBus,
  }) : _database = database,
       _changeBus = changeBus;

  final AppDatabase _database;
  final ChangeBus _changeBus;
  final ImagePicker _picker = ImagePicker();

  Future<(int, int)> _readImageSize(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          return (descriptor.width, descriptor.height);
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      return (0, 0);
    }
  }

  @override
  Future<NoteImage?> pickAndAttachImage(
    int noteId, {
    required int lineIndex,
    required int placeholderLines,
  }) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked == null) {
      return null;
    }

    final appDirectory = await getApplicationDocumentsDirectory();
    final imagesDirectory = Directory(
      path.join(appDirectory.path, 'note_images'),
    );
    if (!imagesDirectory.existsSync()) {
      imagesDirectory.createSync(recursive: true);
    }

    final extension = path.extension(picked.path);
    final savedPath = path.join(
      imagesDirectory.path,
      'note_${noteId}_${DateTime.now().millisecondsSinceEpoch}$extension',
    );

    final copied = await File(picked.path).copy(savedPath);
    final (imageWidth, imageHeight) = await _readImageSize(copied);
    final db = await _database.instance;
    final sortRows = await db.rawQuery(
      'SELECT MAX(sort_order) AS sort_order FROM note_images WHERE note_id = ?',
      [noteId],
    );
    final nextSortOrder = ((sortRows.first['sort_order'] as int?) ?? -1) + 1;
    final id = await db.insert('note_images', {
      'note_id': noteId,
      'local_path': copied.path,
      'sort_order': nextSortOrder,
      'line_index': lineIndex,
      'placeholder_lines': placeholderLines,
      'width': imageWidth,
      'height': imageHeight,
    });
    _changeBus.notify();
    return NoteImage(
      id: id,
      noteId: noteId,
      localPath: copied.path,
      sortOrder: nextSortOrder,
      lineIndex: lineIndex,
      placeholderLines: placeholderLines,
      width: imageWidth,
      height: imageHeight,
    );
  }

  @override
  Future<List<NoteImage>> listImagesByNote(int noteId) async {
    final db = await _database.instance;
    final rows = await db.query(
      'note_images',
      where: 'note_id = ?',
      whereArgs: [noteId],
      orderBy: 'line_index ASC, sort_order ASC, id ASC',
    );
    return rows.map((row) => NoteImage.fromMap(row)).toList(growable: false);
  }

  @override
  Stream<List<NoteImage>> watchImagesByNote(int noteId) async* {
    yield await listImagesByNote(noteId);
    yield* _changeBus.stream.asyncMap((_) => listImagesByNote(noteId));
  }

  @override
  Future<void> updateImagePlacement(NoteImage image) async {
    if (image.id == null) {
      return;
    }
    final db = await _database.instance;
    await db.update(
      'note_images',
      image.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [image.id],
    );
    _changeBus.notify();
  }

  @override
  Future<void> deleteImage(NoteImage image) async {
    if (image.id == null) {
      return;
    }
    final db = await _database.instance;
    await db.delete('note_images', where: 'id = ?', whereArgs: [image.id]);
    final file = File(image.localPath);
    if (file.existsSync()) {
      await file.delete();
    }
    _changeBus.notify();
  }
}
