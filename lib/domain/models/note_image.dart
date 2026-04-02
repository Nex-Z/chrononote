class NoteImage {
  const NoteImage({
    this.id,
    required this.noteId,
    required this.localPath,
    required this.sortOrder,
    required this.lineIndex,
    required this.placeholderLines,
    required this.width,
    required this.height,
  });

  final int? id;
  final int noteId;
  final String localPath;
  final int sortOrder;
  final int lineIndex;
  final int placeholderLines;
  final int width;
  final int height;

  NoteImage copyWith({
    int? id,
    int? noteId,
    String? localPath,
    int? sortOrder,
    int? lineIndex,
    int? placeholderLines,
    int? width,
    int? height,
  }) {
    return NoteImage(
      id: id ?? this.id,
      noteId: noteId ?? this.noteId,
      localPath: localPath ?? this.localPath,
      sortOrder: sortOrder ?? this.sortOrder,
      lineIndex: lineIndex ?? this.lineIndex,
      placeholderLines: placeholderLines ?? this.placeholderLines,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'note_id': noteId,
      'local_path': localPath,
      'sort_order': sortOrder,
      'line_index': lineIndex,
      'placeholder_lines': placeholderLines,
      'width': width,
      'height': height,
    };
  }

  factory NoteImage.fromMap(Map<String, dynamic> map) {
    return NoteImage(
      id: map['id'] as int?,
      noteId: map['note_id'] as int? ?? 0,
      localPath: map['local_path'] as String? ?? '',
      sortOrder: map['sort_order'] as int? ?? 0,
      lineIndex: map['line_index'] as int? ?? 0,
      placeholderLines: map['placeholder_lines'] as int? ?? 4,
      width: map['width'] as int? ?? 0,
      height: map['height'] as int? ?? 0,
    );
  }
}
