import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/note.dart';

abstract class NoteRepository {
  Stream<List<Note>> watchNotes({
    required CategoryFilter filter,
    String query = '',
  });

  Stream<List<Note>> watchDeletedNotes({String query = ''});

  Stream<Note?> watchNoteById(int id);

  Future<Note?> getNoteById(int id);

  Future<Note> createDraft({int? categoryId});

  Future<Note> saveNote(Note note);

  Future<Note> autosaveNote(Note note);

  Future<List<Note>> searchNotes(String query);

  Future<void> togglePin(int id);

  Future<void> toggleStar(int id);

  Future<void> softDeleteNote(int id);

  Future<void> restoreNote(int id);

  Future<void> permanentlyDeleteNote(int id);
}
