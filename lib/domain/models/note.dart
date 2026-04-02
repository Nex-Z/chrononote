import 'package:chrononote/domain/models/editor_block.dart';

class Note {
  const Note({
    this.id,
    this.categoryId,
    required this.plainText,
    required this.summary,
    required this.blocksJson,
    required this.isPinned,
    required this.isStarred,
    required this.isDeleted,
    required this.createdAt,
    required this.updatedAt,
    this.imageCount = 0,
  });

  final int? id;
  final int? categoryId;
  final String plainText;
  final String summary;
  final String blocksJson;
  final bool isPinned;
  final bool isStarred;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int imageCount;

  List<EditorBlock> get blocks => EditorBlock.decodeList(blocksJson);

  Note copyWith({
    int? id,
    int? categoryId,
    bool clearCategoryId = false,
    String? plainText,
    String? summary,
    String? blocksJson,
    bool? isPinned,
    bool? isStarred,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? imageCount,
  }) {
    return Note(
      id: id ?? this.id,
      categoryId: clearCategoryId ? null : categoryId ?? this.categoryId,
      plainText: plainText ?? this.plainText,
      summary: summary ?? this.summary,
      blocksJson: blocksJson ?? this.blocksJson,
      isPinned: isPinned ?? this.isPinned,
      isStarred: isStarred ?? this.isStarred,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      imageCount: imageCount ?? this.imageCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'plain_text': plainText,
      'summary': summary,
      'blocks_json': blocksJson,
      'is_pinned': isPinned ? 1 : 0,
      'is_starred': isStarred ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Note.fromMap(Map<String, dynamic> map) {
    return Note(
      id: map['id'] as int?,
      categoryId: map['category_id'] as int?,
      plainText: map['plain_text'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      blocksJson: map['blocks_json'] as String? ?? '[]',
      isPinned: (map['is_pinned'] as int? ?? 0) == 1,
      isStarred: (map['is_starred'] as int? ?? 0) == 1,
      isDeleted: (map['is_deleted'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      imageCount: map['image_count'] as int? ?? 0,
    );
  }
}
