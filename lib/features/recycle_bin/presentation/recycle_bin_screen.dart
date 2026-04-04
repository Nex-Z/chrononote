import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/shared/theme/app_colors.dart';
import 'package:chrononote/shared/utils/date_time_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _recycleBinOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

final recycleBinSearchQueryProvider = StateProvider<String>((ref) => '');

final recycleBinNotesProvider = StreamProvider<List<Note>>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  final query = ref.watch(recycleBinSearchQueryProvider);
  return repository.watchDeletedNotes(query: query);
});

class RecycleBinScreen extends ConsumerWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(recycleBinNotesProvider);
    final searchController = TextEditingController(
      text: ref.watch(recycleBinSearchQueryProvider),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _recycleBinOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 12, 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: context.pop,
                      icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      color: AppColors.brown800,
                    ),
                    Expanded(
                      child: Text(
                        '回收站',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.brown800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                child: TextField(
                  controller: searchController,
                  onChanged: (value) =>
                      ref.read(recycleBinSearchQueryProvider.notifier).state =
                          value,
                  decoration: InputDecoration(
                    hintText: '搜索已删除便签',
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.72),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.textSub,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: notesAsync.when(
                  data: (notes) {
                    if (notes.isEmpty) {
                      return const _EmptyRecycleBinView();
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
                      itemCount: notes.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return _DeletedNoteCard(note: note);
                      },
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.brown700),
                  ),
                  error: (error, stackTrace) =>
                      Center(child: Text('加载回收站失败：$error')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeletedNoteCard extends ConsumerWidget {
  const _DeletedNoteCard({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noteRepository = ref.read(noteRepositoryProvider);
    final deletedTime =
        '删除于 ${DateTimeUtils.formatDisplay(note.updatedAt)} ${DateTimeUtils.formatRelative(note.updatedAt)}';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F4EA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown900.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              deletedTime,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSub,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              note.summary.isEmpty ? '空白便签' : note.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: AppColors.brown800,
                fontSize: 16,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await noteRepository.restoreNote(note.id!);
                    if (!context.mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('便签已恢复')));
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brown700,
                    side: BorderSide(
                      color: AppColors.brown700.withValues(alpha: 0.35),
                    ),
                  ),
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('恢复'),
                ),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) {
                        return AlertDialog(
                          title: const Text('永久删除'),
                          content: const Text('删除后无法恢复，确定继续吗？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(false),
                              child: const Text('取消'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(true),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.danger,
                              ),
                              child: const Text('删除'),
                            ),
                          ],
                        );
                      },
                    );
                    if (confirmed != true) {
                      return;
                    }
                    await noteRepository.permanentlyDeleteNote(note.id!);
                    if (!context.mounted) {
                      return;
                    }
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(const SnackBar(content: Text('便签已永久删除')));
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  icon: const Icon(Icons.delete_forever_rounded, size: 18),
                  label: const Text('永久删除'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecycleBinView extends StatelessWidget {
  const _EmptyRecycleBinView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.delete_outline_rounded,
              size: 56,
              color: AppColors.brown700.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 16),
            Text('回收站里还没有内容', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              '删除的便签会先放在这里，你可以恢复，或再永久删除。',
              textAlign: TextAlign.center,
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
