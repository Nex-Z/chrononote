import 'package:chrononote/data/database/app_database.dart';
import 'package:chrononote/data/repositories/change_bus.dart';
import 'package:chrononote/domain/repositories/category_repository.dart';
import 'package:chrononote/domain/repositories/image_repository.dart';
import 'package:chrononote/domain/repositories/note_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('AppDatabase must be overridden at bootstrap.');
});

final changeBusProvider = Provider<ChangeBus>((ref) {
  throw UnimplementedError('ChangeBus must be overridden at bootstrap.');
});

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  throw UnimplementedError('NoteRepository must be overridden at bootstrap.');
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  throw UnimplementedError(
    'CategoryRepository must be overridden at bootstrap.',
  );
});

final imageRepositoryProvider = Provider<ImageRepository>((ref) {
  throw UnimplementedError('ImageRepository must be overridden at bootstrap.');
});
