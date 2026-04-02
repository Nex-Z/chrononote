class SummaryUtils {
  static String extractSummary(String input, {int maxLength = 56}) {
    final normalized = input
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.isNotEmpty);

    final summary = normalized.isEmpty ? '空白便签' : normalized.first;
    if (summary.length <= maxLength) {
      return summary;
    }
    return '${summary.substring(0, maxLength).trimRight()}…';
  }
}
