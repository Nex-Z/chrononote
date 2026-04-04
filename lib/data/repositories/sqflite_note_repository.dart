import 'dart:io';

import 'package:chrononote/data/database/app_database.dart';
import 'package:chrononote/data/repositories/change_bus.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/domain/repositories/note_repository.dart';
import 'package:chrononote/shared/utils/summary_utils.dart';

class SqfliteNoteRepository implements NoteRepository {
  SqfliteNoteRepository({
    required AppDatabase database,
    required ChangeBus changeBus,
  })  : _database = database,
        _changeBus = changeBus;

  final AppDatabase _database;
  final ChangeBus _changeBus;

  @override
  Stream<List<Note>> watchNotes({
    required CategoryFilter filter,
    String query = '',
  }) async* {
    yield await _loadNotes(filter: filter, query: query);
    yield* _changeBus.stream.asyncMap(
      (_) => _loadNotes(filter: filter, query: query),
    );
  }

  @override
  Stream<List<Note>> watchDeletedNotes({String query = ''}) async* {
    yield await _loadDeletedNotes(query: query);
    yield* _changeBus.stream.asyncMap((_) => _loadDeletedNotes(query: query));
  }

  @override
  Stream<Note?> watchNoteById(int id) async* {
    yield await getNoteById(id);
    yield* _changeBus.stream.asyncMap((_) => getNoteById(id));
  }

  @override
  Future<Note?> getNoteById(int id) async {
    final db = await _database.instance;
    final rows = await db.rawQuery('''
      SELECT n.*, COALESCE(COUNT(i.id), 0) AS image_count
      FROM notes n
      LEFT JOIN note_images i ON i.note_id = n.id
      WHERE n.id = ?
      GROUP BY n.id
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) {
      return null;
    }
    return Note.fromMap(rows.first);
  }

  @override
  Future<Note> createDraft({int? categoryId}) async {
    final db = await _database.instance;
    final now = DateTime.now();
    final id = await db.insert('notes', {
      'category_id': categoryId,
      'plain_text': '',
      'summary': SummaryUtils.extractSummary(''),
      'blocks_json': EditorBlock.encodeList(const <EditorBlock>[]),
      'is_pinned': 0,
      'is_starred': 0,
      'is_deleted': 0,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    _changeBus.notify();
    return Note(
      id: id,
      categoryId: categoryId,
      plainText: '',
      summary: SummaryUtils.extractSummary(''),
      blocksJson: '[]',
      isPinned: false,
      isStarred: false,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<Note> saveNote(Note note) async {
    return _persistNote(note);
  }

  @override
  Future<Note> autosaveNote(Note note) async {
    return _persistNote(note);
  }

  @override
  Future<List<Note>> searchNotes(String query) {
    return _loadNotes(filter: const CategoryFilter.all(), query: query);
  }

  @override
  Future<void> togglePin(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    final db = await _database.instance;
    await db.update(
      'notes',
      {'is_pinned': note.isPinned ? 0 : 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    _changeBus.notify();
  }

  @override
  Future<void> toggleStar(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    final db = await _database.instance;
    await db.update(
      'notes',
      {'is_starred': note.isStarred ? 0 : 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    _changeBus.notify();
  }

  @override
  Future<void> softDeleteNote(int id) async {
    final note = await getNoteById(id);
    if (note == null) {
      return;
    }
    await _persistNote(note.copyWith(isDeleted: true));
  }

  @override
  Future<void> restoreNote(int id) async {
    final note = await getNoteById(id);
    if (note == null || !note.isDeleted) {
      return;
    }
    await _persistNote(note.copyWith(isDeleted: false));
  }

  @override
  Future<void> permanentlyDeleteNote(int id) async {
    final db = await _database.instance;
    final imageRows = await db.query(
      'note_images',
      columns: ['local_path'],
      where: 'note_id = ?',
      whereArgs: [id],
    );
    await db.delete('note_images', where: 'note_id = ?', whereArgs: [id]);
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
    for (final row in imageRows) {
      final localPath = row['local_path'] as String?;
      if (localPath == null || localPath.isEmpty) {
        continue;
      }
      final file = File(localPath);
      if (file.existsSync()) {
        await file.delete();
      }
    }
    _changeBus.notify();
  }

  Future<Note> _persistNote(Note note) async {
    final db = await _database.instance;
    final now = DateTime.now();
    final syncedBlocks = syncBlocksWithPlainText(note.plainText, note.blocks);
    final persisted = note.copyWith(
      summary: SummaryUtils.extractSummary(note.plainText),
      blocksJson: EditorBlock.encodeList(syncedBlocks),
      updatedAt: now,
    );

    if (persisted.id == null) {
      final id = await db.insert('notes', persisted.toMap());
      _changeBus.notify();
      return persisted.copyWith(id: id);
    }

    await db.update(
      'notes',
      persisted.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [persisted.id],
    );
    _changeBus.notify();
    return persisted;
  }

  Future<List<Note>> _loadNotes({
    required CategoryFilter filter,
    required String query,
  }) async {
    final db = await _database.instance;
    final whereClauses = <String>['n.is_deleted = 0'];
    final args = <Object?>[];

    if (filter.isStarred) {
      whereClauses.add('n.is_starred = 1');
    } else if (filter.isCustom && filter.categoryId != null) {
      whereClauses.add('n.category_id = ?');
      args.add(filter.categoryId);
    }

    final trimmedQuery = query.trim();
    if (trimmedQuery.isNotEmpty) {
      whereClauses.add('(n.summary LIKE ? OR n.plain_text LIKE ?)');
      final wildcard = '%$trimmedQuery%';
      args.addAll([wildcard, wildcard]);
    }

    final rows = await db.rawQuery('''
      SELECT n.*, COALESCE(COUNT(i.id), 0) AS image_count
      FROM notes n
      LEFT JOIN note_images i ON i.note_id = n.id
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY n.id
      ORDER BY n.is_pinned DESC, n.updated_at DESC
    ''', args);

    return rows.map((row) => Note.fromMap(row)).toList(growable: false);
  }

  Future<List<Note>> _loadDeletedNotes({required String query}) async {
    final db = await _database.instance;
    final whereClauses = <String>['n.is_deleted = 1'];
    final args = <Object?>[];

    final trimmedQuery = query.trim();
    if (trimmedQuery.isNotEmpty) {
      whereClauses.add('(n.summary LIKE ? OR n.plain_text LIKE ?)');
      final wildcard = '%$trimmedQuery%';
      args.addAll([wildcard, wildcard]);
    }

    final rows = await db.rawQuery('''
      SELECT n.*, COALESCE(COUNT(i.id), 0) AS image_count
      FROM notes n
      LEFT JOIN note_images i ON i.note_id = n.id
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY n.id
      ORDER BY n.updated_at DESC
    ''', args);

    return rows.map((row) => Note.fromMap(row)).toList(growable: false);
  }
}
