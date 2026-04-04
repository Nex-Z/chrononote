import 'dart:async';

import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:chrononote/domain/repositories/category_repository.dart';
import 'package:chrononote/domain/repositories/image_repository.dart';
import 'package:chrononote/domain/repositories/note_repository.dart';
import 'package:chrononote/shared/utils/summary_utils.dart';

class FakeCategoryRepository implements CategoryRepository {
  FakeCategoryRepository({
    required List<Category> categories,
    CategoryFilter activeFilter = const CategoryFilter.all(),
  })  : _categories = List<Category>.from(categories),
        _activeFilter = activeFilter;

  final List<Category> _categories;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final StreamController<CategoryFilter> _activeFilterController =
      StreamController<CategoryFilter>.broadcast();

  CategoryFilter _activeFilter;

  @override
  Future<Category> createCategory(String name) async {
    final created = Category(
      id: _categories.length + 1,
      name: name,
      sortOrder: _categories.length,
      createdAt: DateTime(2026, 4, 2),
      updatedAt: DateTime(2026, 4, 2),
    );
    _categories.add(created);
    _changes.add(null);
    return created;
  }

  @override
  Future<CategoryFilter> getActiveCategory() async => _activeFilter;

  @override
  Future<Category> renameCategory(int id, String name) async {
    final index = _categories.indexWhere((category) => category.id == id);
    final updated = _categories[index].copyWith(name: name);
    _categories[index] = updated;
    _changes.add(null);
    return updated;
  }

  @override
  Future<void> setActiveCategory(CategoryFilter filter) async {
    _activeFilter = filter;
    _activeFilterController.add(filter);
  }

  @override
  Stream<CategoryFilter> watchActiveCategory() async* {
    yield _activeFilter;
    yield* _activeFilterController.stream;
  }

  @override
  Stream<List<Category>> watchCategories() async* {
    yield _categories;
    yield* _changes.stream.map((_) => List<Category>.from(_categories));
  }
}

class FakeImageRepository implements ImageRepository {
  final List<NoteImage> _images = <NoteImage>[];

  @override
  Future<List<NoteImage>> listImagesByNote(int noteId) async {
    final images = _images
        .where((image) => image.noteId == noteId)
        .toList(growable: false);
    images.sort((a, b) {
      final lineCompare = a.lineIndex.compareTo(b.lineIndex);
      if (lineCompare != 0) {
        return lineCompare;
      }
      return a.sortOrder.compareTo(b.sortOrder);
    });
    return images;
  }

  @override
  Future<NoteImage?> pickAndAttachImage(
    int noteId, {
    required int lineIndex,
    required int placeholderLines,
  }) async {
    final image = NoteImage(
      id: _images.length + 1,
      noteId: noteId,
      localPath: 'fake.png',
      sortOrder: _images.length,
      lineIndex: lineIndex,
      placeholderLines: placeholderLines,
      width: 0,
      height: 0,
    );
    _images.add(image);
    return image;
  }

  @override
  Stream<List<NoteImage>> watchImagesByNote(int noteId) async* {
    yield await listImagesByNote(noteId);
  }

  @override
  Future<void> updateImagePlacement(NoteImage image) async {
    final index = _images.indexWhere((item) => item.id == image.id);
    if (index != -1) {
      _images[index] = image;
    }
  }

  @override
  Future<void> deleteImage(NoteImage image) async {
    _images.removeWhere((item) => item.id == image.id);
  }
}

class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({required List<Note> notes}) : _notes = List<Note>.from(notes);

  final List<Note> _notes;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Future<Note> autosaveNote(Note note) => saveNote(note);

  @override
  Stream<List<Note>> watchDeletedNotes({String query = ''}) async* {
    yield _queryDeleted(query);
    yield* _changes.stream.map((_) => _queryDeleted(query));
  }

  @override
  Future<Note> createDraft({int? categoryId}) async {
    final now = DateTime(2026, 4, 2, 9, 30);
    final created = Note(
      id: (_notes.isEmpty ? 0 : _notes.last.id ?? 0) + 1,
      categoryId: categoryId,
      plainText: '',
      summary: '空白便签',
      blocksJson: '[]',
      isPinned: false,
      isStarred: false,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
    );
    _notes.add(created);
    _changes.add(null);
    return created;
  }

  @override
  Future<Note?> getNoteById(int id) async {
    try {
      return _notes.firstWhere((note) => note.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Note> saveNote(Note note) async {
    final updated = note.copyWith(
      summary: SummaryUtils.extractSummary(note.plainText),
      blocksJson: EditorBlock.encodeList(syncBlocksWithPlainText(
        note.plainText,
        note.blocks,
      )),
      updatedAt: DateTime(2026, 4, 2, 10),
    );
    final index = _notes.indexWhere((item) => item.id == updated.id);
    if (index == -1) {
      _notes.add(updated);
    } else {
      _notes[index] = updated;
    }
    _changes.add(null);
    return updated;
  }

  @override
  Future<List<Note>> searchNotes(String query) async {
    return _query(const CategoryFilter.all(), query);
  }

  @override
  Future<void> softDeleteNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    await saveNote(note.copyWith(isDeleted: true));
  }

  @override
  Future<void> restoreNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    await saveNote(note.copyWith(isDeleted: false));
  }

  @override
  Future<void> permanentlyDeleteNote(int id) async {
    _notes.removeWhere((note) => note.id == id);
    _changes.add(null);
  }

  @override
  Future<void> togglePin(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    final index = _notes.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    _notes[index] = note.copyWith(isPinned: !note.isPinned);
    _changes.add(null);
  }

  @override
  Future<void> toggleStar(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    final index = _notes.indexWhere((item) => item.id == id);
    if (index == -1) {
      return;
    }
    _notes[index] = note.copyWith(isStarred: !note.isStarred);
    _changes.add(null);
  }

  @override
  Stream<Note?> watchNoteById(int id) async* {
    yield await getNoteById(id);
    yield* _changes.stream.asyncMap((_) => getNoteById(id));
  }

  @override
  Stream<List<Note>> watchNotes({
    required CategoryFilter filter,
    String query = '',
  }) async* {
    yield _query(filter, query);
    yield* _changes.stream.map((_) => _query(filter, query));
  }

  List<Note> _query(CategoryFilter filter, String query) {
    var items = _notes.where((note) => !note.isDeleted).toList(growable: false);
    if (filter.isStarred) {
      items = items.where((note) => note.isStarred).toList(growable: false);
    }
    if (filter.isCustom && filter.categoryId != null) {
      items = items
          .where((note) => note.categoryId == filter.categoryId)
          .toList(growable: false);
    }
    if (query.trim().isNotEmpty) {
      items = items
          .where(
            (note) =>
                note.summary.contains(query) || note.plainText.contains(query),
          )
          .toList(growable: false);
    }
    items.sort((a, b) {
      final pinCompare =
          (b.isPinned ? 1 : 0).compareTo(a.isPinned ? 1 : 0);
      if (pinCompare != 0) {
        return pinCompare;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return items;
  }

  List<Note> _queryDeleted(String query) {
    var items = _notes.where((note) => note.isDeleted).toList(growable: false);
    if (query.trim().isNotEmpty) {
      items = items
          .where(
            (note) =>
                note.summary.contains(query) || note.plainText.contains(query),
          )
          .toList(growable: false);
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }
}
