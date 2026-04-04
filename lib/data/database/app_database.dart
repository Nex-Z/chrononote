import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  Database? _database;

  Future<Database> get instance async {
    if (_database != null) {
      return _database!;
    }
    return initialize();
  }

  Future<Database> initialize() async {
    if (_database != null) {
      return _database!;
    }
    final baseDirectory = await getApplicationDocumentsDirectory();
    final databasePath = path.join(baseDirectory.path, 'chrononote.db');
    _database = await openDatabase(
      databasePath,
      version: 2,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE note_images ADD COLUMN line_index INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE note_images ADD COLUMN placeholder_lines INTEGER NOT NULL DEFAULT 4',
          );
        }
      },
    );
    return _database!;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        sort_order INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER,
        plain_text TEXT NOT NULL,
        summary TEXT NOT NULL,
        blocks_json TEXT NOT NULL,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_starred INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE note_images (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        note_id INTEGER NOT NULL,
        local_path TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        line_index INTEGER NOT NULL DEFAULT 0,
        placeholder_lines INTEGER NOT NULL DEFAULT 4,
        width INTEGER NOT NULL,
        height INTEGER NOT NULL,
        FOREIGN KEY (note_id) REFERENCES notes(id)
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_notes_updated_at ON notes(updated_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_notes_category_deleted ON notes(category_id, is_deleted)',
    );
    await db.execute(
      'CREATE INDEX idx_note_images_note_id ON note_images(note_id)',
    );
  }
}
