import 'package:chrononote/shared/utils/summary_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extractSummary returns first non-empty line', () {
    final summary = SummaryUtils.extractSummary('\n  \n第一行摘要\n第二行正文');

    expect(summary, '第一行摘要');
  });

  test('extractSummary trims and truncates long text', () {
    final summary = SummaryUtils.extractSummary(
      '   这是一个会被裁切的很长很长很长很长很长很长很长很长的句子   ',
      maxLength: 10,
    );

    expect(summary, '这是一个会被裁切的很…');
  });
}
