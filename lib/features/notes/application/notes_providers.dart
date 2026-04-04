import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/category_filter.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/domain/models/note_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final notesSearchQueryProvider = StateProvider<String>((ref) => '');

final activeCategoryProvider = StreamProvider<CategoryFilter>((ref) {
  final repository = ref.watch(categoryRepositoryProvider);
  return repository.watchActiveCategory();
});

final categoriesProvider = StreamProvider<List<Category>>((ref) {
  final repository = ref.watch(categoryRepositoryProvider);
  return repository.watchCategories();
});

final notesListProvider = StreamProvider<List<Note>>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  final query = ref.watch(notesSearchQueryProvider);
  final filter = ref.watch(activeCategoryProvider).maybeWhen(
        data: (value) => value,
        orElse: () => const CategoryFilter.all(),
      );
  return repository.watchNotes(filter: filter, query: query);
});

final categoryNoteCountsProvider = StreamProvider<Map<int, int>>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  return repository.watchNotes(filter: const CategoryFilter.all()).map((notes) {
    final counts = <int, int>{};
    for (final note in notes) {
      final categoryId = note.categoryId;
      if (categoryId == null) {
        continue;
      }
      counts[categoryId] = (counts[categoryId] ?? 0) + 1;
    }
    return counts;
  });
});

final allNotesCountProvider = StreamProvider<int>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  return repository
      .watchNotes(filter: const CategoryFilter.all())
      .map((notes) => notes.length);
});

final starredNotesCountProvider = StreamProvider<int>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  return repository
      .watchNotes(filter: const CategoryFilter.starred())
      .map((notes) => notes.length);
});

final deletedNotesCountProvider = StreamProvider<int>((ref) {
  final repository = ref.watch(noteRepositoryProvider);
  return repository.watchDeletedNotes().map((notes) => notes.length);
});

final noteStreamProvider = StreamProvider.family<Note?, int>((ref, noteId) {
  final repository = ref.watch(noteRepositoryProvider);
  return repository.watchNoteById(noteId);
});

final noteImagesProvider = StreamProvider.family<List<NoteImage>, int>(
  (ref, noteId) {
    final repository = ref.watch(imageRepositoryProvider);
    return repository.watchImagesByNote(noteId);
  },
);
