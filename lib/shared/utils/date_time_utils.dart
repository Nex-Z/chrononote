import 'package:intl/intl.dart';

class DateTimeUtils {
  static final DateFormat _displayFormat = DateFormat('yyyy/M/d HH:mm');

  static String formatDisplay(DateTime value) => _displayFormat.format(value);
}
