import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/features/categories/presentation/category_sheet.dart';
import 'package:chrononote/features/notes/application/notes_providers.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:chrononote/shared/theme/app_spacing.dart';
import 'package:chrononote/shared/utils/date_time_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _notesOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

class NotesListScreen extends ConsumerWidget {
  const NotesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeFilter = ref
        .watch(activeCategoryProvider)
        .maybeWhen(
          data: (value) => value,
          orElse: () => const CategoryFilter.all(),
        );
    final notesAsync = ref.watch(notesListProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final categoryNoteCounts = ref.watch(categoryNoteCountsProvider).maybeWhen(
      data: (value) => value,
      orElse: () => const <int, int>{},
    );
    final allNotesCount = ref.watch(allNotesCountProvider).maybeWhen(
      data: (value) => value,
      orElse: () => 0,
    );
    final starredNotesCount = ref.watch(starredNotesCountProvider).maybeWhen(
      data: (value) => value,
      orElse: () => 0,
    );
    final deletedNotesCount = ref.watch(deletedNotesCountProvider).maybeWhen(
      data: (value) => value,
      orElse: () => 0,
    );
    final categories = categoriesAsync.valueOrNull ?? const [];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _notesOverlayStyle,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF1E4C7), Color(0xFFECDDB8)],
            ),
          ),
          child: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                _ListTopBar(
                  title: activeFilter.label ?? '全部便签',
                  onOpenSettings: () => context.push('/settings'),
                  onOpenFolders: () {
                    showCategorySheet(
                      context: context,
                      ref: ref,
                      mode: CategorySheetMode.filter,
                      categories: categories,
                      categoryNoteCounts: categoryNoteCounts,
                      allNotesCount: allNotesCount,
                      starredNotesCount: starredNotesCount,
                      deletedNotesCount: deletedNotesCount,
                      activeFilter: activeFilter,
                      onSelectFilter: (filter) {
                        return ref
                            .read(categoryRepositoryProvider)
                            .setActiveCategory(filter);
                      },
                    );
                  },
                  onCreate: () => _createNote(context, ref, activeFilter),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    6,
                  ),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.84),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          color: AppColors.textPlaceholder,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            onChanged: (value) =>
                                ref
                                        .read(notesSearchQueryProvider.notifier)
                                        .state =
                                    value,
                            maxLines: 1,
                            textAlignVertical: TextAlignVertical.center,
                            strutStyle: const StrutStyle(
                              fontSize: 12,
                              height: 1,
                              forceStrutHeight: true,
                            ),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontSize: 12.5,
                                  height: 1,
                                  color: AppColors.textMain,
                                ),
                            decoration: const InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: '快速搜索关键字',
                              hintStyle: TextStyle(
                                color: AppColors.textPlaceholder,
                                fontSize: 11.5,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: notesAsync.when(
                    data: (notes) {
                      if (notes.isEmpty) {
                        final searchQuery = ref.watch(notesSearchQueryProvider);
                        final hasAnyNotes = allNotesCount > 0;
                        final isFiltering =
                            searchQuery.trim().isNotEmpty ||
                            !activeFilter.isAll;
                        return _EmptyNotesView(
                          title: hasAnyNotes && isFiltering
                              ? '当前筛选下还没有便签'
                              : '还没有任何便签',
                          description: hasAnyNotes && isFiltering
                              ? '试试切换到其他分类，或者换个搜索词看看。'
                              : '写下第一条内容，时光便签会从这里开始。'
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          6,
                          AppSpacing.md,
                          32,
                        ),
                        itemCount: notes.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final note = notes[index];
                          return _NoteCard(
                            note: note,
                            onTap: () => context.push('/editor/${note.id}'),
                            onTogglePin: () => ref
                                .read(noteRepositoryProvider)
                                .togglePin(note.id!),
                            onToggleStar: () => ref
                                .read(noteRepositoryProvider)
                                .toggleStar(note.id!),
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.brown700,
                      ),
                    ),
                    error: (error, stackTrace) {
                      return Center(child: Text('加载便签失败：$error'));
                    },
                  ),
                ),
                Container(
                  height: 16,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF7D5F52), Color(0xFF6F5347)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> _createNote(
    BuildContext context,
    WidgetRef ref,
    CategoryFilter activeFilter,
  ) async {
    final repository = ref.read(noteRepositoryProvider);
    final note = await repository.createDraft(
      categoryId: activeFilter.isCustom ? activeFilter.categoryId : null,
    );
    if (context.mounted) {
      context.push('/editor/${note.id}');
    }
  }
}

class _ListTopBar extends StatelessWidget {
  const _ListTopBar({
    required this.title,
    required this.onOpenSettings,
    required this.onOpenFolders,
    required this.onCreate,
  });

  final String title;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenFolders;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(8, statusBarHeight + 4, 8, 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF84665A), AppColors.brown700],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onOpenSettings,
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(6),
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
          ),
          Expanded(
            child: GestureDetector(
              onTap: onOpenFolders,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white70,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onCreate,
            iconSize: 19,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(6),
            icon: const Icon(Icons.edit_note_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onTogglePin,
    required this.onToggleStar,
  });

  final Note note;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;
  final VoidCallback onToggleStar;

  @override
  Widget build(BuildContext context) {
    final relativeTime = DateTimeUtils.formatRelative(note.updatedAt);
    final displayTime = DateTimeUtils.formatDisplay(note.updatedAt);
    final metaTimeStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 12,
      height: 1,
      fontWeight: FontWeight.w400,
      color: AppColors.textSub,
    );
    final summaryStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
      color: AppColors.brown800,
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.2,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            decoration: BoxDecoration(
              color: const Color(0xFFF8F4EA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.brown900.withValues(alpha: 0.07),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brown900.withValues(alpha: 0.07),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.5),
                  blurRadius: 0,
                  offset: const Offset(0, 1),
                  spreadRadius: -1,
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _NoteCardAccent(),
                  Expanded(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 7, 10, 5),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: relativeTime),
                                      const TextSpan(text: '  '),
                                      TextSpan(text: displayTime),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: metaTimeStyle,
                                ),
                              ),
                              _NoteActionButton(
                                icon: Icons.push_pin_rounded,
                                active: note.isPinned,
                                activeColor: AppColors.brown500,
                                onTap: onTogglePin,
                              ),
                              const SizedBox(width: 2),
                              _NoteActionButton(
                                icon: Icons.star_rounded,
                                active: note.isStarred,
                                activeColor: AppColors.gold500,
                                onTap: onToggleStar,
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: AppColors.line.withValues(alpha: 0.75),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            12,
                            10,
                            12,
                            11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  note.summary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: summaryStyle,
                                ),
                              ),
                              if (note.imageCount > 0) ...[
                                const SizedBox(width: 10),
                                Icon(
                                  Icons.image_outlined,
                                  size: summaryStyle?.fontSize ?? 15,
                                  color: AppColors.textSub,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteCardAccent extends StatelessWidget {
  const _NoteCardAccent();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              const Color(0xFFFCF8F0),
              const Color(0xFFF4EEDF),
            ],
          ),
          border: Border(
            right: BorderSide(color: AppColors.line.withValues(alpha: 0.9)),
          ),
        ),
      ),
    );
  }
}

class _NoteActionButton extends StatelessWidget {
  const _NoteActionButton({
    required this.icon,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Icon(
            icon,
            size: 14,
            color: active ? activeColor : AppColors.textPlaceholder,
          ),
        ),
      ),
    );
  }
}

class _EmptyNotesView extends StatelessWidget {
  const _EmptyNotesView({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.sticky_note_2_outlined,
              size: 54,
              color: AppColors.brown700.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              description,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.textSub),
            ),
          ],
        ),
      ),
    );
  }
}
