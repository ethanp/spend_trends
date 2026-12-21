import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// What actually posted each month, both periods on one scale. The history
/// line is smoothed, so only this shows a single trip as a single month.
class const MonthlyPostedBars({
  required final CategoryChange category,
  required final List<DailySpending> history,
  required final Color color,
}) extends StatelessWidget {
  static const _barHeight = 40.0;

  @override
  Widget build(BuildContext context) {
    final Map<DateTime, int> earlier = _centsByMonth(category.earlier.period);
    final Map<DateTime, int> later = _centsByMonth(category.later.period);
    final int tallest = [
      ...earlier.values,
      ...later.values,
    ].fold(0, math.max);
    if (tallest == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Posted each month · tallest ${formatCents(tallest)}',
          style: EText.caption,
        ),
        ELayout.vSpace.xs,
        _periodBars('Earlier', earlier, tallest, color.withValues(alpha: .45)),
        ELayout.vSpace.sm,
        _periodBars('Later', later, tallest, color),
      ],
    );
  }

  Widget _periodBars(
    String label,
    Map<DateTime, int> centsByMonth,
    int tallest,
    Color barColor,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      SizedBox(
        width: 48 * ELayout.typeScale,
        child: Text(label, style: EText.caption, maxLines: 1, softWrap: false),
      ),
      for (final MapEntry(key: month, value: cents) in centsByMonth.entries)
        Expanded(
          child: Tooltip(
            message:
                '${DateFormat.yMMM().format(month)} · ${formatCents(cents)}',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: SizedBox(
                height: _barHeight,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    height: math.max(1, _barHeight * cents / tallest),
                    color: barColor,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  /// Every month the period touches, quiet ones included. A month the
  /// refunds outweigh draws as empty.
  Map<DateTime, int> _centsByMonth(SpendingPeriod period) {
    final DateTime last = period.lastDay.localMidnight;
    final centsByMonth = <DateTime, int>{
      for (
        var month = period.firstDay.startOfMonth.localMidnight;
        !month.isAfter(last);
        month = DateTime(month.year, month.month + 1)
      )
        month: 0,
    };
    for (final entry in history) {
      if (entry.categoryId != category.categoryId) continue;
      if (!period.contains(entry.day)) continue;
      final month = DateTime(entry.day.year, entry.day.month);
      centsByMonth[month] = centsByMonth[month]! + entry.lifestyleCents;
    }
    return centsByMonth;
  }
}
