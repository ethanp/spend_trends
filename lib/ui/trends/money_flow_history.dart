import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:material_ui/material_ui.dart';

import 'annual_pace_smoother.dart';
import 'category_trend_chart.dart';
import 'category_trend_series.dart';
import 'trend_chart_catalog.dart';

/// Money coming in against money going out, on one scale.
class const MoneyFlowHistory({
  required final SpendingComparison comparison,
  required final List<LifeEvent> lifeEvents,
  required final ValueChanged<LifeEvent> onLifeEventSelected,
  required final double maxChartHeight,
}) extends StatelessWidget {
  /// The newest dates whose pace still lacks a fifth or more of its weighting,
  /// the part that falls after today.
  static const _provisionalDays = 182;

  @override
  Widget build(BuildContext context) {
    final List<DateTime> dates = comparison.historyDates;
    return CategoryTrendChart(
      key: const ValueKey('money-flow'),
      title: 'Money in and out over time',
      titleHelp:
          'Each line estimates a yearly pace from the months before and after '
          'each date, so a bonus or a big bill reads as a gradual rise rather '
          'than a cliff. The last six months are dashed because what comes next '
          'will still move them. It will not match the figures above, '
          'which are what posted on exact dates. Money in is take-home pay plus '
          'payroll investments. Money out is spending, without the mortgage '
          'principal that becomes home equity. Select a life event label to '
          'compare around it.',
      subtitle:
          'Smoothed pace · nominal dollars\n'
          'Dashed: money in can dip between paychecks',
      seriesList: dates.length < 2
          ? const []
          : [
              _pace(
                id: '__money_in__',
                name: 'Money in',
                color: TrendChartCatalog.incomeLineColor,
                dates: dates,
                centsOf: (flow) => flow.inCents,
              ),
              _pace(
                id: '__money_out__',
                name: 'Money out',
                color: TrendChartCatalog.spendingLineColor,
                dates: dates,
                centsOf: (flow) => flow.outCents,
              ),
            ],
      transactions: const [],
      categories: const [],
      lifeEvents: lifeEvents,
      onLifeEventSelected: onLifeEventSelected,
      enableContributors: false,
      showLegend: false,
      useSharedVisibleRange: false,
      maxChartHeight: maxChartHeight,
    );
  }

  /// The centered-kernel pace of one side of the cash flow. A posting counts
  /// in full on the day it lands, so the newest values follow today's money.
  CategoryTrendSeries _pace({
    required String id,
    required String name,
    required Color color,
    required List<DateTime> dates,
    required int Function(DailyCashFlow flow) centsOf,
  }) {
    final dailyCents = <CalendarDay, double>{};
    for (final flow in comparison.cashFlow) {
      final double cents = centsOf(flow).toDouble();
      dailyCents.update(
        flow.day,
        (total) => total + cents,
        ifAbsent: () => cents,
      );
    }
    return AnnualPaceSmoother.standard.seriesFromDailyMap(
      id: id,
      name: name,
      lineColor: color,
      dailyCents: dailyCents,
      chartDates: dates,
      historyFloor: dates.first,
      provisionalFrom: dates.last.calendarDay
          .plusDays(-_provisionalDays)
          .localMidnight,
    );
  }
}
