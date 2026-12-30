import 'package:ethan_utils/ethan_utils.dart';

enum SpendingWorth(final String label) {
  worthIt('Yes'),
  notWorthIt('No'),
  unsure('Not sure'),
}

/// My answer to "was it worth it?" for a category, with the yearly cost I
/// was looking at when I gave it. One per category per day.
class const SpendingVerdict({
  required final String categoryId,
  required final SpendingWorth worth,
  required final int yearlyCents,
  required final DateTime answeredOn,
  final String? note,
}) {
  String get id => '$categoryId|${answeredOn.calendarDay.localMidnight.dayKey}';
}
