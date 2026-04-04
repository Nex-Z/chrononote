import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/features/notes/application/notes_providers.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

enum CategorySheetMode { filter, assign }

Future<void> showCategorySheet({
  required BuildContext context,
  required WidgetRef ref,
  required CategorySheetMode mode,
  required List<Category> categories,
  Map<int, int> categoryNoteCounts = const <int, int>{},
  int allNotesCount = 0,
  int starredNotesCount = 0,
  int deletedNotesCount = 0,
  required CategoryFilter activeFilter,
  Future<void> Function(CategoryFilter filter)? onSelectFilter,
  Future<void> Function(Category? category)? onSelectCategory,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) {
      return _CategorySheet(
        mode: mode,
        categories: categories,
        categoryNoteCounts: categoryNoteCounts,
        allNotesCount: allNotesCount,
        starredNotesCount: starredNotesCount,
        deletedNotesCount: deletedNotesCount,
        activeFilter: activeFilter,
        ref: ref,
        onSelectFilter: onSelectFilter,
        onSelectCategory: onSelectCategory,
      );
    },
  );
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({
    required this.mode,
    required this.categories,
    required this.categoryNoteCounts,
    required this.allNotesCount,
    required this.starredNotesCount,
    required this.deletedNotesCount,
    required this.activeFilter,
    required this.ref,
    this.onSelectFilter,
    this.onSelectCategory,
  });

  final CategorySheetMode mode;
  final List<Category> categories;
  final Map<int, int> categoryNoteCounts;
  final int allNotesCount;
  final int starredNotesCount;
  final int deletedNotesCount;
  final CategoryFilter activeFilter;
  final WidgetRef ref;
  final Future<void> Function(CategoryFilter filter)? onSelectFilter;
  final Future<void> Function(Category? category)? onSelectCategory;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  bool _editMode = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF9F7F2),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.mode == CategorySheetMode.filter ? '分类' : '选择分类',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (widget.mode == CategorySheetMode.filter) ...[
              _StaticSheetItem(
                title: '全部便签',
                count: widget.allNotesCount,
                trailing: widget.activeFilter.isAll ? '✓' : null,
                onTap: () async {
                  await widget.onSelectFilter?.call(const CategoryFilter.all());
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              _StaticSheetItem(
                title: '收藏标签',
                count: widget.starredNotesCount,
                trailing: widget.activeFilter.isStarred ? '✓' : null,
                onTap: () async {
                  await widget.onSelectFilter?.call(
                    const CategoryFilter.starred(),
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              _StaticSheetItem(
                title: '回收站',
                count: widget.deletedNotesCount,
                trailing: '›',
                onTap: () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push('/recycle-bin');
                },
              ),
            ] else ...[
              _StaticSheetItem(
                title: '全部便签',
                count: widget.allNotesCount,
                trailing: widget.activeFilter.isAll ? '✓' : null,
                onTap: () async {
                  await widget.onSelectCategory?.call(null);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
            ...widget.categories.map(
              (category) => _StaticSheetItem(
                title: category.name,
                count: widget.categoryNoteCounts[category.id] ?? 0,
                trailing: _resolveTrailing(category),
                onTap: () async {
                  if (_editMode) {
                    await _showRenameDialog(context, category);
                    if (!context.mounted) return;
                    setState(() {});
                    return;
                  }
                  if (widget.mode == CategorySheetMode.filter) {
                    await widget.onSelectFilter?.call(
                      CategoryFilter.custom(
                        categoryId: category.id!,
                        label: category.name,
                      ),
                    );
                  } else {
                    await widget.onSelectCategory?.call(category);
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF1EBE0),
                      foregroundColor: AppColors.brown800,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: widget.mode == CategorySheetMode.assign
                        ? null
                        : () => setState(() => _editMode = !_editMode),
                    child: Text(_editMode ? '完成编辑' : '编辑分类'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brown700,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => _showCreateDialog(context),
                    child: const Text('新增分类'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveTrailing(Category category) {
    if (_editMode) {
      return '编辑';
    }
    if (widget.mode == CategorySheetMode.filter &&
        widget.activeFilter.isCustom &&
        widget.activeFilter.categoryId == category.id) {
      return '✓';
    }
    return null;
  }

  Future<void> _showCreateDialog(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('新增分类'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 12,
            decoration: const InputDecoration(hintText: '输入分类名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
    if (result == null || result.isEmpty || !context.mounted) {
      return;
    }
    try {
      await widget.ref.read(categoryRepositoryProvider).createCategory(result);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('新增分类失败：$error')));
    }
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    Category category,
  ) async {
    final controller = TextEditingController(text: category.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('编辑分类'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 12,
            decoration: const InputDecoration(hintText: '输入分类名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
    if (result == null || result.isEmpty || !context.mounted) {
      return;
    }
    try {
      await widget.ref
          .read(categoryRepositoryProvider)
          .renameCategory(category.id!, result);
      widget.ref.invalidate(categoriesProvider);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('编辑分类失败：$error')));
    }
  }
}

class _StaticSheetItem extends StatelessWidget {
  const _StaticSheetItem({
    required this.title,
    this.count,
    this.trailing,
    required this.onTap,
  });

  final String title;
  final int? count;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      '$count',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSub,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: trailing == '✓'
                      ? AppColors.brown700
                      : AppColors.textSub,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
