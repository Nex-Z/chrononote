import 'package:chrononote/domain/models/note_image.dart';

abstract class ImageRepository {
  Future<NoteImage?> pickAndAttachImage(
    int noteId, {
    required int lineIndex,
    required int placeholderLines,
  });

  Future<List<NoteImage>> listImagesByNote(int noteId);

  Stream<List<NoteImage>> watchImagesByNote(int noteId);

  Future<void> updateImagePlacement(NoteImage image);

  Future<void> deleteImage(NoteImage image);
}
