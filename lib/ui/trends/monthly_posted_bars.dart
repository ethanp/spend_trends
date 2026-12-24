import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What actually posted in each whole month, the same month of both periods
/// side by side. The history line is smoothed, so only this shows a single
/// trip as a single month. One-off charges are outlined.
class const MonthlyPostedBars({
  required final CategoryChange category,
  required final List<DailySpending> history,
  required final Color color,
}) extends StatelessWidget {
  static const _barHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final Map<int, _PostedMonth> earlier = _wholeMonths(category.earlier);
    final List<(_PostedMonth, _PostedMonth)> pairs = [
      for (final MapEntry(key: monthOfYear, value: later) in _wholeMonths(
        category.later,
      ).entries)
        if (earlier[monthOfYear] case final _PostedMonth before)
          (before, later),
    ];
    final int tallest = [
      for (final (before, after) in pairs) ...[before.cents, after.cents],
    ].fold(0, math.max);
    if (tallest == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Posted each month · tallest ${formatCents(tallest)}',
          style: EText.caption,
        ),
        Text(
          'Whole months. Earlier faded, later solid, one-offs outlined.',
          style: EText.caption,
        ),
        ELayout.vSpace.xs,
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (before, after) in pairs)
              Expanded(child: _monthPair(before, after, tallest)),
          ],
        ),
      ],
    );
  }

  Widget _monthPair(_PostedMonth earlier, _PostedMonth later, int tallest) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _bar(earlier, tallest, color.withValues(alpha: .4)),
                ),
                Expanded(child: _bar(later, tallest, color)),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                DateFormat.MMM().format(later.month),
                style: EText.caption.inChartFont,
              ),
            ),
          ],
        ),
      );

  Widget _bar(_PostedMonth posted, int tallest, Color fill) {
    double height(int cents) => _barHeight * math.max(0, cents) / tallest;
    final double oneOffHeight = height(
      math.min(posted.cents, posted.oneOffCents),
    );
    return Tooltip(
      // A span, so the tooltip keeps its own color and size.
      richMessage: TextSpan(
        text: posted.caption,
        style: const TextStyle().inChartFont,
      ),
      child: SizedBox(
        height: _barHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (oneOffHeight > 0)
              Container(
                height: oneOffHeight,
                decoration: BoxDecoration(border: Border.all(color: fill)),
              ),
            Container(
              height: math.max(1, height(posted.cents) - oneOffHeight),
              color: fill,
            ),
          ],
        ),
      ),
    );
  }

  /// The months [spending]'s period covers entirely, keyed by month of year
  /// in order; a later year's month replaces an earlier one. A month the
  /// refunds outweigh draws as empty.
  Map<int, _PostedMonth> _wholeMonths(CategorySpending spending) {
    final SpendingPeriod period = spending.period;
    final Set<String> oneOffIds = {
      for (final transaction in spending.transactions)
        if (spending.isOneOff(transaction)) transaction.id,
    };
    final months = <int, _PostedMonth>{};
    for (
      var first = period.firstDay.day == 1
          ? period.firstDay
          : period.firstDay.startOfNextMonth;
      !first.startOfNextMonth.plusDays(-1).isAfter(period.lastDay);
      first = first.startOfNextMonth
    ) {
      var cents = 0;
      var oneOffCents = 0;
      for (final entry in history) {
        if (entry.categoryId != category.categoryId) continue;
        if (entry.day.isBefore(first) ||
            !entry.day.isBefore(first.startOfNextMonth)) {
          continue;
        }
        cents += entry.lifestyleCents;
        if (oneOffIds.contains(entry.transactionId)) {
          oneOffCents += entry.lifestyleCents;
        }
      }
      months.remove(first.month);
      months[first.month] = _PostedMonth(
        first.localMidnight,
        cents,
        oneOffCents,
      );
    }
    return months;
  }
}

class const _PostedMonth(
  final DateTime month,
  final int cents,
  final int oneOffCents,
) {
  String get caption =>
      '${DateFormat.yMMM().format(month)} · ${formatCents(cents)}'
      '${oneOffCents == 0 ? '' : ' · ${formatCents(oneOffCents)} one-off'}';
}
