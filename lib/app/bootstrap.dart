import 'package:chrononote/app/providers.dart';
import 'package:chrononote/data/database/app_database.dart';
import 'package:chrononote/data/repositories/change_bus.dart';
import 'package:chrononote/data/repositories/sqflite_category_repository.dart';
import 'package:chrononote/data/repositories/sqflite_image_repository.dart';
import 'package:chrononote/data/repositories/sqflite_note_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

const _bootstrapOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  systemStatusBarContrastEnforced: false,
  systemNavigationBarColor: Color(0x00000000),
  systemNavigationBarDividerColor: Color(0x00000000),
  systemNavigationBarContrastEnforced: false,
);

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(_bootstrapOverlayStyle);

  final database = AppDatabase();
  await database.initialize();
  final changeBus = ChangeBus();

  final categoryRepository = SqfliteCategoryRepository(
    database: database,
    changeBus: changeBus,
  );
  final noteRepository = SqfliteNoteRepository(
    database: database,
    changeBus: changeBus,
  );
  final imageRepository = SqfliteImageRepository(
    database: database,
    changeBus: changeBus,
  );

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        changeBusProvider.overrideWithValue(changeBus),
        noteRepositoryProvider.overrideWithValue(noteRepository),
        categoryRepositoryProvider.overrideWithValue(categoryRepository),
        imageRepositoryProvider.overrideWithValue(imageRepository),
      ],
      child: const ChronoNoteApp(),
    ),
  );
}
