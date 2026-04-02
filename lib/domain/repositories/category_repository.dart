import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';

abstract class CategoryRepository {
  Stream<List<Category>> watchCategories();

  Future<Category> createCategory(String name);

  Future<Category> renameCategory(int id, String name);

  Future<void> setActiveCategory(CategoryFilter filter);

  Stream<CategoryFilter> watchActiveCategory();

  Future<CategoryFilter> getActiveCategory();
}
