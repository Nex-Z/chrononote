import 'package:intl/intl.dart';

class DateTimeUtils {
  static final DateFormat _displayFormat = DateFormat('yyyy/M/d HH:mm');

  static String formatDisplay(DateTime value) => _displayFormat.format(value);

  static String formatRelative(DateTime value, {DateTime? now}) {
    final current = now ?? DateTime.now();
    if (value.isAfter(current)) {
      return '刚刚';
    }

    final currentDate = DateTime(current.year, current.month, current.day);
    final valueDate = DateTime(value.year, value.month, value.day);
    final dayDelta = currentDate.difference(valueDate).inDays;
    final diff = current.difference(value);

    if (dayDelta == 0) {
      if (diff.inMinutes < 1) {
        return '刚刚';
      }
      if (diff.inHours < 1) {
        return '${diff.inMinutes}分钟前';
      }
      return '${diff.inHours}小时前';
    }

    if (dayDelta == 1) {
      return '昨天';
    }

    return '$dayDelta天前';
  }
}
