import 'package:chrononote/domain/models/note.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_repositories.dart';

void main() {
  test('deleted notes can be listed, restored and permanently removed', () async {
    final repository = FakeNoteRepository(
      notes: [
        Note(
          id: 1,
          categoryId: 1,
          plainText: '回收站测试内容',
          summary: '回收站测试内容',
          blocksJson: '[]',
          isPinned: false,
          isStarred: false,
          isDeleted: false,
          createdAt: DateTime(2026, 4, 2, 8),
          updatedAt: DateTime(2026, 4, 2, 8),
        ),
      ],
    );

    await repository.softDeleteNote(1);
    final deletedNotes = await repository.watchDeletedNotes().first;
    expect(deletedNotes, hasLength(1));
    expect(deletedNotes.first.id, 1);

    await repository.restoreNote(1);
    expect(await repository.watchDeletedNotes().first, isEmpty);
    expect((await repository.getNoteById(1))?.isDeleted, isFalse);

    await repository.softDeleteNote(1);
    await repository.permanentlyDeleteNote(1);
    expect(await repository.getNoteById(1), isNull);
    expect(await repository.watchDeletedNotes().first, isEmpty);
  });
}
