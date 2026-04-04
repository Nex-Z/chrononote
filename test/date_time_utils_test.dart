import 'package:chrononote/shared/utils/date_time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DateTimeUtils.formatRelative', () {
    final now = DateTime(2026, 4, 3, 12, 0);

    test('returns minutes for recent updates', () {
      expect(
        DateTimeUtils.formatRelative(DateTime(2026, 4, 3, 11, 59), now: now),
        '1分钟前',
      );
    });

    test('returns hours for same-day updates', () {
      expect(
        DateTimeUtils.formatRelative(DateTime(2026, 4, 3, 10, 0), now: now),
        '2小时前',
      );
    });

    test('returns yesterday across day boundary', () {
      expect(
        DateTimeUtils.formatRelative(
          DateTime(2026, 4, 2, 23, 30),
          now: DateTime(2026, 4, 3, 1, 0),
        ),
        '昨天',
      );
    });

    test('returns day count for older updates', () {
      expect(
        DateTimeUtils.formatRelative(DateTime(2026, 3, 31, 12, 0), now: now),
        '星期二',
      );
    });

    test('returns day count after one week', () {
      expect(
        DateTimeUtils.formatRelative(DateTime(2026, 3, 27, 12, 0), now: now),
        '7天前',
      );
    });
  });
}
