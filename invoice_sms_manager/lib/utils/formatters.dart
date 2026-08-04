import 'package:intl/intl.dart';

/// Centralized formatting so amount/date display stays consistent across
/// every screen (Home summary card, status list, history log, CSV export).
class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(symbol: r'$');
  static final DateFormat _shortDate = DateFormat('dd MMM yyyy');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');

  static String currency(double amount) => _currency.format(amount);

  static String shortDate(DateTime date) => _shortDate.format(date);

  static String dateTime(DateTime dateTime) => _dateTime.format(dateTime);

  /// Human-friendly relative-ish label used in the History filter chips.
  static String relativeDay(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return shortDate(date);
  }
}
