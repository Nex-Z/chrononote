import 'dart:convert';

import 'package:chrononote/domain/models/editor_block.dart';
import 'package:chrononote/shared/utils/summary_utils.dart';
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
        await _seedInitialData(db);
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

  Future<void> _seedInitialData(Database db) async {
    final now = DateTime.now();
    final createdAt = now.subtract(const Duration(days: 1)).toIso8601String();
    final updatedAt = now.toIso8601String();

    final workId = await db.insert('categories', {
      'name': '工作',
      'sort_order': 0,
      'created_at': createdAt,
      'updated_at': updatedAt,
    });
    final lifeId = await db.insert('categories', {
      'name': '生活',
      'sort_order': 1,
      'created_at': createdAt,
      'updated_at': updatedAt,
    });

    final notes = <Map<String, Object?>>[
      {
        'category_id': workId,
        'plain_text':
            '您好，为了更好处理您的问题，请您根据以下信息提前准备完整的申诉材料。\\nhttps://www.example.com/help\\n邮件申请会在 7-15 个工作日跟进处理。',
        'is_pinned': 1,
        'is_starred': 1,
      },
      {
        'category_id': workId,
        'plain_text':
            '主板：铭瑄 B760M 终结者 AX211\\n显卡：RTX 5070\\n系统：Android 首版高仿排期确认。',
        'is_pinned': 1,
        'is_starred': 0,
      },
      {
        'category_id': lifeId,
        'plain_text': '考公，考研，校招（秋招 > 春招）\\n把每周复盘和错题整理到一个便签里。',
        'is_pinned': 0,
        'is_starred': 1,
      },
    ];

    for (final note in notes) {
      final text = note['plain_text']! as String;
      final blocks = text
          .split('\\n')
          .map(
            (line) => EditorBlock(type: EditorBlockType.paragraph, text: line),
          )
          .toList(growable: false);
      await db.insert('notes', {
        'category_id': note['category_id'],
        'plain_text': text,
        'summary': SummaryUtils.extractSummary(text),
        'blocks_json': jsonEncode(
          blocks.map((block) => block.toMap()).toList(),
        ),
        'is_pinned': note['is_pinned'],
        'is_starred': note['is_starred'],
        'is_deleted': 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
      });
    }
  }
}
