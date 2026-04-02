import 'dart:convert';

enum EditorBlockType { paragraph, title, list, quote, todo }

enum EditorAlignment { start, center }

class EditorSpan {
  const EditorSpan({
    required this.start,
    required this.end,
    required this.bold,
  });

  final int start;
  final int end;
  final bool bold;

  EditorSpan copyWith({
    int? start,
    int? end,
    bool? bold,
  }) {
    return EditorSpan(
      start: start ?? this.start,
      end: end ?? this.end,
      bold: bold ?? this.bold,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'start': start,
      'end': end,
      'bold': bold,
    };
  }

  factory EditorSpan.fromMap(Map<String, dynamic> map) {
    return EditorSpan(
      start: map['start'] as int? ?? 0,
      end: map['end'] as int? ?? 0,
      bold: map['bold'] as bool? ?? false,
    );
  }
}

class EditorBlock {
  const EditorBlock({
    required this.type,
    required this.text,
    this.checked = false,
    this.alignment = EditorAlignment.start,
    this.spans = const <EditorSpan>[],
  });

  final EditorBlockType type;
  final String text;
  final bool checked;
  final EditorAlignment alignment;
  final List<EditorSpan> spans;

  bool get isBold => spans.any((span) => span.bold);

  EditorBlock copyWith({
    EditorBlockType? type,
    String? text,
    bool? checked,
    EditorAlignment? alignment,
    List<EditorSpan>? spans,
  }) {
    return EditorBlock(
      type: type ?? this.type,
      text: text ?? this.text,
      checked: checked ?? this.checked,
      alignment: alignment ?? this.alignment,
      spans: spans ?? this.spans,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'text': text,
      'checked': checked,
      'alignment': alignment.name,
      'spans': spans.map((span) => span.toMap()).toList(),
    };
  }

  factory EditorBlock.fromMap(Map<String, dynamic> map) {
    return EditorBlock(
      type: EditorBlockType.values.byName(
        map['type'] as String? ?? EditorBlockType.paragraph.name,
      ),
      text: map['text'] as String? ?? '',
      checked: map['checked'] as bool? ?? false,
      alignment: EditorAlignment.values.byName(
        map['alignment'] as String? ?? EditorAlignment.start.name,
      ),
      spans: (map['spans'] as List<dynamic>? ?? const [])
          .map((item) => EditorSpan.fromMap(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  static List<EditorBlock> decodeList(String source) {
    if (source.isEmpty) {
      return const <EditorBlock>[];
    }
    final decoded = jsonDecode(source);
    if (decoded is! List<dynamic>) {
      return const <EditorBlock>[];
    }
    return decoded
        .map((item) => EditorBlock.fromMap(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  static String encodeList(List<EditorBlock> blocks) {
    return jsonEncode(blocks.map((block) => block.toMap()).toList());
  }
}

List<EditorBlock> syncBlocksWithPlainText(
  String plainText,
  List<EditorBlock> existingBlocks,
) {
  final lines = plainText.split('\n');
  if (lines.length == 1 && lines.first.isEmpty) {
    return const <EditorBlock>[];
  }

  return List<EditorBlock>.generate(lines.length, (index) {
    final current = index < existingBlocks.length
        ? existingBlocks[index]
        : const EditorBlock(type: EditorBlockType.paragraph, text: '');
    final text = lines[index];
    final adjustedSpans = current.spans
        .map(
          (span) => span.copyWith(
            start: span.start.clamp(0, text.length),
            end: span.end.clamp(0, text.length),
          ),
        )
        .where((span) => span.end >= span.start)
        .toList(growable: false);
    return current.copyWith(text: text, spans: adjustedSpans);
  });
}
