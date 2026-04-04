import 'package:chrononote/features/editor/presentation/editor_screen.dart';
import 'package:chrononote/features/notes/presentation/notes_list_screen.dart';
import 'package:chrononote/features/recycle_bin/presentation/recycle_bin_screen.dart';
import 'package:chrononote/features/settings/presentation/settings_screen.dart';
import 'package:chrononote/features/splash/presentation/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/notes',
        builder: (context, state) => const NotesListScreen(),
      ),
      GoRoute(
        path: '/recycle-bin',
        builder: (context, state) => const RecycleBinScreen(),
      ),
      GoRoute(
        path: '/editor/:id',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return EditorScreen(noteId: id);
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
