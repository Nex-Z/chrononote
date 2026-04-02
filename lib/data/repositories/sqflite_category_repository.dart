import 'dart:async';

import 'package:chrononote/data/database/app_database.dart';
import 'package:chrononote/data/repositories/change_bus.dart';
import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/repositories/category_repository.dart';

class SqfliteCategoryRepository implements CategoryRepository {
  SqfliteCategoryRepository({
    required AppDatabase database,
    required ChangeBus changeBus,
  })  : _database = database,
        _changeBus = changeBus {
    _activeCategoryController.add(_activeFilter);
  }

  final AppDatabase _database;
  final ChangeBus _changeBus;
  final StreamController<CategoryFilter> _activeCategoryController =
      StreamController<CategoryFilter>.broadcast();

  CategoryFilter _activeFilter = const CategoryFilter.all();

  @override
  Stream<List<Category>> watchCategories() async* {
    yield await _loadCategories();
    yield* _changeBus.stream.asyncMap((_) => _loadCategories());
  }

  @override
  Future<Category> createCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('分类名称不能为空');
    }
    final db = await _database.instance;
    final maxSortRows =
        await db.rawQuery('SELECT MAX(sort_order) AS sort_order FROM categories');
    final nextSortOrder =
        ((maxSortRows.first['sort_order'] as int?) ?? -1) + 1;
    final now = DateTime.now();
    final id = await db.insert('categories', {
      'name': trimmed,
      'sort_order': nextSortOrder,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    });
    _changeBus.notify();
    return Category(
      id: id,
      name: trimmed,
      sortOrder: nextSortOrder,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<Category> renameCategory(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('分类名称不能为空');
    }
    final db = await _database.instance;
    final existing = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (existing.isEmpty) {
      throw StateError('分类不存在');
    }
    final current = Category.fromMap(existing.first);
    final updatedAt = DateTime.now();
    await db.update(
      'categories',
      {
        'name': trimmed,
        'updated_at': updatedAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (_activeFilter.isCustom && _activeFilter.categoryId == id) {
      _activeFilter = CategoryFilter.custom(categoryId: id, label: trimmed);
      _activeCategoryController.add(_activeFilter);
    }
    _changeBus.notify();
    return current.copyWith(name: trimmed, updatedAt: updatedAt);
  }

  @override
  Future<void> setActiveCategory(CategoryFilter filter) async {
    _activeFilter = filter;
    _activeCategoryController.add(filter);
  }

  @override
  Stream<CategoryFilter> watchActiveCategory() async* {
    yield _activeFilter;
    yield* _activeCategoryController.stream;
  }

  @override
  Future<CategoryFilter> getActiveCategory() async => _activeFilter;

  Future<List<Category>> _loadCategories() async {
    final db = await _database.instance;
    final rows = await db.query('categories', orderBy: 'sort_order ASC, id ASC');
    return rows
        .map((row) => Category.fromMap(row))
        .toList(growable: false);
  }
}
