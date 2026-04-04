import 'package:chrononote/app/providers.dart';
import 'package:chrononote/domain/models/category.dart';
import 'package:chrononote/domain/models/note.dart';
import 'package:chrononote/features/notes/presentation/notes_list_screen.dart';
import 'package:chrononote/shared/utils/date_time_utils.dart';
import 'package:chrononote/shared/utils/summary_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_repositories.dart';

void main() {
  late FakeCategoryRepository categoryRepository;
  late FakeNoteRepository noteRepository;
  late FakeImageRepository imageRepository;
  late DateTime updatedAt;

  setUp(() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    updatedAt = today
        .subtract(const Duration(days: 3))
        .add(const Duration(hours: 12));
    categoryRepository = FakeCategoryRepository(
      categories: [
        Category(
          id: 1,
          name: '工作',
          sortOrder: 0,
          createdAt: DateTime(2026, 4, 2),
          updatedAt: DateTime(2026, 4, 2),
        ),
      ],
    );
    noteRepository = FakeNoteRepository(
      notes: [
        Note(
          id: 1,
          categoryId: 1,
          plainText: '需要搜索的内容',
          summary: SummaryUtils.extractSummary('需要搜索的内容'),
          blocksJson: '[]',
          isPinned: false,
          isStarred: false,
          isDeleted: false,
          createdAt: DateTime(2026, 4, 2, 8),
          updatedAt: updatedAt,
        ),
      ],
    );
    imageRepository = FakeImageRepository();
  });

  testWidgets('notes list renders and supports search plus star toggle', (
    tester,
  ) async {
    final metaText =
        '${DateTimeUtils.formatRelative(updatedAt)}  ${DateTimeUtils.formatDisplay(updatedAt)}';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          noteRepositoryProvider.overrideWithValue(noteRepository),
          categoryRepositoryProvider.overrideWithValue(categoryRepository),
          imageRepositoryProvider.overrideWithValue(imageRepository),
        ],
        child: const MaterialApp(home: NotesListScreen()),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('需要搜索的内容'), findsOneWidget);
    expect(find.text(metaText), findsOneWidget);

    await tester.enterText(find.byType(TextField), '搜索');
    await tester.pumpAndSettle();

    expect(find.text('需要搜索的内容'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.star_rounded).first);
    await tester.pumpAndSettle();

    expect(noteRepository.searchNotes('搜索'), completion(isNotEmpty));
    final note = await noteRepository.getNoteById(1);
    expect(note?.isStarred, isTrue);
    expect(note?.updatedAt, updatedAt);
    expect(find.text(metaText), findsOneWidget);
  });
}
