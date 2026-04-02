enum CategoryFilterType { all, starred, custom }

class CategoryFilter {
  const CategoryFilter._({
    required this.type,
    this.categoryId,
    this.label,
  });

  const CategoryFilter.all()
      : this._(type: CategoryFilterType.all, label: '全部便签');

  const CategoryFilter.starred()
      : this._(type: CategoryFilterType.starred, label: '加星便签');

  const CategoryFilter.custom({
    required int categoryId,
    required String label,
  }) : this._(
          type: CategoryFilterType.custom,
          categoryId: categoryId,
          label: label,
        );

  final CategoryFilterType type;
  final int? categoryId;
  final String? label;

  bool get isAll => type == CategoryFilterType.all;
  bool get isStarred => type == CategoryFilterType.starred;
  bool get isCustom => type == CategoryFilterType.custom;

  @override
  bool operator ==(Object other) {
    return other is CategoryFilter &&
        other.type == type &&
        other.categoryId == categoryId &&
        other.label == label;
  }

  @override
  int get hashCode => Object.hash(type, categoryId, label);
}
