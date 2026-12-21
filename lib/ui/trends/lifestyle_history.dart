import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:material_ui/material_ui.dart';

import 'annual_pace_smoother.dart';
import 'category_trend_chart.dart';
import 'explore_comparison_selection.dart';

class const LifestyleHistory({
  required final SpendingComparison comparison,
  required final List<BankTransaction> transactions,
  required final List<LifeEvent> lifeEvents,
  required final ValueChanged<LifeEvent> onLifeEventSelected,
  final SelectedSpendingCategory? selection,
  final String? categoryName,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final dailyCents = <CalendarDay, double>{};
    final contributorCents = <String, int>{};
    for (final entry in comparison.history) {
      if (selection != null && entry.categoryId != selection!.id) continue;
      dailyCents.update(
        entry.day,
        (cents) => cents + entry.lifestyleCents,
        ifAbsent: () => entry.lifestyleCents.toDouble(),
      );
      if (entry.transactionId case final String id) {
        contributorCents.update(
          id,
          (cents) => cents + entry.lifestyleCents,
          ifAbsent: () => entry.lifestyleCents,
        );
      }
    }
    final String seriesName = categoryName ?? 'Lifestyle cost';
    final List<DateTime> dates = _chartDates();
    return CategoryTrendChart(
      key: ValueKey(
        selection == null ? 'all-lifestyle' : 'lifestyle:${selection!.id}',
      ),
      title: categoryName == null
          ? 'Lifestyle cost over time'
          : '$seriesName over time',
      titleHelp:
          'The line estimates a yearly pace using nearby purchases and refunds. '
          'Comparison totals use entries posted on the exact selected dates. '
          'The shaded areas mark both periods. Select a life event label to compare around it.',
      subtitle: 'Smoothed pace · nominal dollars',
      seriesList: [
        if (dates.length >= 2 && dailyCents.isNotEmpty)
          AnnualPaceSmoother.standard.seriesFromDailyMap(
            id: '__lifestyle_comparison__',
            name: seriesName,
            lineColor: selection == null
                ? FinanceColors.accentPrimary
                : CategoryColor.forCategoryId(
                    selection!.id,
                    categoryName: categoryName,
                  ),
            dailyCents: dailyCents,
            chartDates: dates,
            historyFloor: dates.first,
          ),
      ],
      transactions: transactions,
      categories: const [],
      lifeEvents: lifeEvents,
      onLifeEventSelected: onLifeEventSelected,
      comparisonRanges: [
        for (final period in [
          comparison.periods.earlier,
          comparison.periods.later,
        ])
          DateTimeRange(
            start: period.firstDay.localMidnight,
            end: period.lastDay.localMidnight,
          ),
      ],
      contributorCents: contributorCents,
      showLegend: false,
      useSharedVisibleRange: false,
      // Shorter where the ranked changes stack under the chart, so they start
      // on the first screen.
      maxChartHeight: MediaQuery.sizeOf(context).width < 840 ? 220 : 320,
    );
  }

  List<DateTime> _chartDates() {
    final CalendarDay? start = comparison.historyStart;
    final CalendarDay? end = comparison.historyEnd;
    if (start == null || end == null || end.isBefore(start)) return const [];
    return List.generate(
      end.daysSince(start) + 1,
      (index) => start.plusDays(index).localMidnight,
    );
  }
}
