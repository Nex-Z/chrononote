import 'package:chrononote/domain/models/editor_block.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('syncBlocksWithPlainText preserves block metadata by line', () {
    final blocks = [
      const EditorBlock(
        type: EditorBlockType.title,
        text: '旧标题',
        spans: [EditorSpan(start: 0, end: 3, bold: true)],
      ),
      const EditorBlock(
        type: EditorBlockType.todo,
        text: '旧待办',
        checked: true,
      ),
    ];

    final synced = syncBlocksWithPlainText('新标题\n新待办', blocks);

    expect(synced.first.type, EditorBlockType.title);
    expect(synced.first.isBold, isTrue);
    expect(synced[1].type, EditorBlockType.todo);
    expect(synced[1].checked, isTrue);
    expect(synced[1].text, '新待办');
  });

  test('encode and decode keep editor block information', () {
    const blocks = [
      EditorBlock(
        type: EditorBlockType.quote,
        text: '引用内容',
        alignment: EditorAlignment.center,
        spans: [EditorSpan(start: 0, end: 4, bold: true)],
      ),
    ];

    final encoded = EditorBlock.encodeList(blocks);
    final decoded = EditorBlock.decodeList(encoded);

    expect(decoded.single.type, EditorBlockType.quote);
    expect(decoded.single.alignment, EditorAlignment.center);
    expect(decoded.single.isBold, isTrue);
    expect(decoded.single.text, '引用内容');
  });
}
