import 'package:finances/domain/categories/cash_flow_breakdown.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/trends/category_trend_series.dart';
import 'package:finances/ui/trends/annual_pace_smoother.dart';
import 'package:finances/ui/trends/trend_chart_catalog.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';

/// Daily spend totals keyed by category (and rollups).
class const CategorySpendDailyMaps({
  required final Map<String, Map<CalendarDay, double>> byCategoryId,
  required final Map<CalendarDay, double> uncategorizedByDay,
  required final Map<CalendarDay, double> totalByDay,
}) {
  static CategorySpendDailyMaps fromTransactions({
    required List<BankTransaction> transactions,
    required CashFlowBreakdown breakdown,
  }) {
    final byCategoryId = <String, Map<CalendarDay, double>>{};
    final uncategorizedByDay = <CalendarDay, double>{};
    final totalByDay = <CalendarDay, double>{};

    for (final transaction in transactions) {
      final double spendCents = breakdown
          .contributionOf(transaction)
          .spendingCents
          .toDouble();
      if (spendCents == 0) continue;
      final categoryId = transaction.categoryId;
      final CalendarDay day = transaction.postedDay;
      totalByDay.update(
        day,
        (priorSpendCents) => priorSpendCents + spendCents,
        ifAbsent: () => spendCents,
      );

      if (categoryId == null) {
        uncategorizedByDay.update(
          day,
          (priorSpendCents) => priorSpendCents + spendCents,
          ifAbsent: () => spendCents,
        );
        continue;
      }

      byCategoryId
          .putIfAbsent(categoryId, () => {})
          .update(
            day,
            (priorSpendCents) => priorSpendCents + spendCents,
            ifAbsent: () => spendCents,
          );
    }

    return CategorySpendDailyMaps(
      byCategoryId: byCategoryId,
      uncategorizedByDay: uncategorizedByDay,
      totalByDay: totalByDay,
    );
  }
}

/// Builds spending-area rollup / category / all-spend / affordability guide
/// series.
class const CategorySpendTrendBuilder({
  required final CategorySpendDailyMaps spendMaps,
  required final Map<CalendarDay, double> incomeByDay,
  required final List<SpendCategory> categories,
  required final Set<String> flowCategoryIds,
  required final List<DateTime> chartDates,
  required final DateTime historyFloor,
}) {
  List<CategoryTrendSeries> build() {
    if (spendMaps.totalByDay.isEmpty) return const [];

    final allSpendSeries = _paceSeries(
      id: TrendChartCatalog.allSpendSeriesId,
      name: 'All spending',
      lineColor: TrendChartCatalog.allSpendLineColor,
      dotted: true,
      dailyCents: spendMaps.totalByDay,
    );

    final housingAffordabilitySeries = _housingAffordabilitySeries();
    final partitioned = _partitionCategories();
    final rankedSeries = _rankedAreaAndCategorySeries(partitioned);
    final uncategorizedSeries = _uncategorizedSeries();

    return [
      allSpendSeries,
      ?housingAffordabilitySeries,
      ...rankedSeries,
      ?uncategorizedSeries,
    ];
  }

  CategoryTrendSeries? _housingAffordabilitySeries() {
    if (incomeByDay.isEmpty) return null;
    final affordabilityDaily = {
      for (final entry in incomeByDay.entries)
        entry.key: entry.value * TrendChartCatalog.housingIncomeShareCap,
    };
    final built = _paceSeries(
      id: TrendChartCatalog.housingAffordabilitySeriesId,
      name: '30% of income',
      lineColor: TrendChartCatalog.housingAffordabilityLineColor,
      guide: true,
      dailyCents: affordabilityDaily,
    );
    return built.hasMeaningfulTrend ? built : null;
  }

  _CategoryPartition _partitionCategories() {
    final membersByArea = <ConsciousSpendingArea, List<SpendCategory>>{};
    final categoriesWithoutArea = <SpendCategory>[];

    for (final category in categories) {
      if (flowCategoryIds.contains(category.id)) continue;
      final ConsciousSpendingArea? area = category.consciousSpendingArea;
      if (area != null) {
        membersByArea.putIfAbsent(area, () => []).add(category);
      } else {
        categoriesWithoutArea.add(category);
      }
    }
    return _CategoryPartition(
      membersByArea: membersByArea,
      categoriesWithoutArea: categoriesWithoutArea,
    );
  }

  List<CategoryTrendSeries> _rankedAreaAndCategorySeries(
    _CategoryPartition partitioned,
  ) {
    final seriesBlocks = <List<CategoryTrendSeries>>[];

    for (final area in ConsciousSpendingArea.values) {
      final members = partitioned.membersByArea[area];
      if (members == null || members.isEmpty) continue;

      final areaDaily = <CalendarDay, double>{};
      final memberSeries = <CategoryTrendSeries>[];
      for (final member in members) {
        final memberDaily = spendMaps.byCategoryId[member.id];
        if (memberDaily == null || memberDaily.isEmpty) continue;
        _mergeDailyMaps(areaDaily, memberDaily);

        final memberIsHousing = member.isHousing;
        final builtMember = _paceSeries(
          id: member.id,
          name: member.name,
          lineColor: memberIsHousing
              ? CategoryColor.housing
              : CategoryColor.forCategory(member),
          dailyCents: memberDaily,
        );
        if (!builtMember.hasMeaningfulTrend) {
          continue;
        }
        memberSeries.add(builtMember);
      }
      if (areaDaily.isEmpty) continue;

      final areaSeries = _paceSeries(
        id: TrendChartCatalog.areaSpendSeriesId(area),
        name: area.displayName,
        lineColor: area.color,
        dailyCents: areaDaily,
      );
      if (!areaSeries.hasMeaningfulTrend) continue;

      memberSeries.sort(
        (left, right) =>
            right.latestSmoothedCents.compareTo(left.latestSmoothedCents),
      );
      seriesBlocks.add([areaSeries, ...memberSeries]);
    }

    for (final category in partitioned.categoriesWithoutArea) {
      final dailySpendCents = spendMaps.byCategoryId[category.id];
      if (dailySpendCents == null || dailySpendCents.isEmpty) continue;

      final categorySeries = _paceSeries(
        id: category.id,
        name: category.name,
        lineColor: CategoryColor.forCategory(category),
        dailyCents: dailySpendCents,
      );
      if (!categorySeries.hasMeaningfulTrend) {
        continue;
      }
      seriesBlocks.add([categorySeries]);
    }

    seriesBlocks.sort(
      (left, right) => right.first.latestSmoothedCents.compareTo(
        left.first.latestSmoothedCents,
      ),
    );

    return [for (final block in seriesBlocks) ...block];
  }

  CategoryTrendSeries? _uncategorizedSeries() {
    if (spendMaps.uncategorizedByDay.isEmpty) return null;

    final built = _paceSeries(
      id: TrendChartCatalog.uncategorizedSeriesId,
      name: 'Uncategorized',
      lineColor: CategoryColor.uncategorized,
      dailyCents: spendMaps.uncategorizedByDay,
    );
    return built.hasMeaningfulTrend ? built : null;
  }

  CategoryTrendSeries _paceSeries({
    required String id,
    required String name,
    required Color lineColor,
    required Map<CalendarDay, double> dailyCents,
    bool dotted = false,
    bool guide = false,
  }) {
    return AnnualPaceSmoother.standard.seriesFromDailyMap(
      id: id,
      name: name,
      lineColor: lineColor,
      dotted: dotted,
      guide: guide,
      dailyCents: dailyCents,
      chartDates: chartDates,
      historyFloor: historyFloor,
    );
  }

  static void _mergeDailyMaps(
    Map<CalendarDay, double> into,
    Map<CalendarDay, double> from,
  ) {
    for (final entry in from.entries) {
      into.update(
        entry.key,
        (priorCents) => priorCents + entry.value,
        ifAbsent: () => entry.value,
      );
    }
  }
}

class const _CategoryPartition({
  required final Map<ConsciousSpendingArea, List<SpendCategory>> membersByArea,
  required final List<SpendCategory> categoriesWithoutArea,
});
