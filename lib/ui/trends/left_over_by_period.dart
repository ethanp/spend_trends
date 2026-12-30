import 'dart:math';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'comparison_category_breakdown.dart';
import 'comparison_date_controls.dart';
import 'trend_chart_catalog.dart';

/// One column a period, what was left over above the axis and what went out
/// below it.
class const LeftOverByPeriod({
  required final SpendingComparison comparison,
  required final VoidCallback onColumnsSelected,
}) extends StatelessWidget {
  static const _barsHeight = 180.0;
  static const _amountHeight = 26.0;
  static const _barGap = EdgeInsets.symmetric(horizontal: ELayout.spaceXs);
  static const _widestColumn = 200.0;

  bool get _isPerYear =>
      comparison.canCompare &&
      (comparison.usesAnnualRate || comparison.later.period.days == 365);

  @override
  Widget build(BuildContext context) =>
      ECard(kind: ESurfaceKind.row, child: _summary());

  Widget _summary() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _titleAndKey(),
      ELayout.vSpace.md,
      if (comparison.history.isEmpty)
        Text(
          'Sync or import transactions to see your money in and out.',
          style: EText.caption,
        )
      else ...[
        _openableColumns(),
        ELayout.vSpace.sm,
        Text('Select a column to see what changed.', style: EText.caption),
      ],
      ELayout.vSpace.md,
      _dates(),
      if (comparison.staleSince case final CalendarDay staleSince)
        StaleHistoryCaption(staleSince: staleSince),
      for (final String warning in comparison.coverageWarnings)
        Padding(
          padding: const EdgeInsets.only(top: ELayout.spaceXs),
          child: Text(warning, style: EText.caption),
        ),
    ],
  );

  /// The key follows the title, and drops under it on a narrow screen.
  Widget _titleAndKey() => Wrap(
    spacing: ELayout.spaceLg,
    runSpacing: ELayout.spaceXs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        _isPerYear ? 'What each year left you' : 'Recorded money in and out',
        style: EText.cardTitle,
      ),
      if (comparison.history.isNotEmpty)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: ELayout.spaceMd,
          children: [
            _keyEntry('Left over', FinanceColors.savings),
            _keyEntry('Money out', TrendChartCatalog.spendingLineColor),
          ],
        ),
    ],
  );

  Widget _keyEntry(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: ELayout.spaceXs,
    children: [
      SizedBox.square(dimension: 9, child: ColoredBox(color: color)),
      Text(label, style: EText.caption),
    ],
  );

  Widget _openableColumns() => Center(
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onColumnsSelected,
        child: _columns(),
      ),
    ),
  );

  /// What was left over stands on a shared axis and what went out hangs
  /// below it, both on one scale.
  Widget _columns() {
    final List<PeriodCashFlow> periods = comparison.periodsSideBySide;
    var mostSaved = 0;
    var mostSpent = 1;
    for (final flow in periods) {
      final int spent = _basis(flow.period, flow.moneyOutCents);
      mostSpent = max(mostSpent, spent);
      mostSaved = max(
        mostSaved,
        _basis(flow.period, flow.moneyInCents) - spent,
      );
    }
    final double pointsPerCent = _barsHeight / (mostSaved + mostSpent);
    // No gap between columns, so their axis segments join into one line.
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: periods.mapL(
        (flow) => Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _widestColumn),
            child: _column(
              flow,
              pointsPerCent: pointsPerCent,
              savedRoom: mostSaved * pointsPerCent,
              spentRoom: mostSpent * pointsPerCent,
              isLatest: identical(flow, periods.last),
            ),
          ),
        ),
      ),
    );
  }

  Widget _column(
    PeriodCashFlow flow, {
    required double pointsPerCent,
    required double savedRoom,
    required double spentRoom,
    required bool isLatest,
  }) {
    final int moneyIn = _basis(flow.period, flow.moneyInCents);
    final int moneyOut = _basis(flow.period, flow.moneyOutCents);
    return Opacity(
      opacity: isLatest ? 1 : 0.95,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _saved(
            moneyIn - moneyOut,
            height: max(0, moneyIn - moneyOut) * pointsPerCent,
            room: savedRoom,
            isLatest: isLatest,
            marked: flow.hasEmptyMonth && !isLatest,
          ),
          const Divider(height: 1, thickness: 1, color: EColors.textMuted),
          _spent(
            moneyOut,
            coveredHeight: max(0, min(moneyIn, moneyOut)) * pointsPerCent,
            shortHeight: max(0, moneyOut - max(0, moneyIn)) * pointsPerCent,
            room: spentRoom,
            isLatest: isLatest,
          ),
          const SizedBox(height: ELayout.spaceXs),
          Text(
            _columnName(flow.period),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isLatest ? EText.label.medium : EText.caption,
          ),
        ],
      ),
    );
  }

  Widget _saved(
    int leftOver, {
    required double height,
    required double room,
    required bool isLatest,
    required bool marked,
  }) => SizedBox(
    height: room + _amountHeight,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _amount(
          '${ComparisonCategoryBreakdown.wholeDollars(leftOver)}'
          '${marked ? ' *' : ''}',
          color: FinanceColors.savings,
          isLatest: isLatest,
        ),
        Container(
          height: height,
          margin: _barGap,
          decoration: const BoxDecoration(
            color: FinanceColors.savings,
            borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ),
      ],
    ),
  );

  /// Spending beyond money in had to be found elsewhere, so that part is
  /// outlined rather than filled.
  Widget _spent(
    int moneyOut, {
    required double coveredHeight,
    required double shortHeight,
    required double room,
    required bool isLatest,
  }) => SizedBox(
    height: room + _amountHeight,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: coveredHeight,
          margin: _barGap,
          color: TrendChartCatalog.spendingLineColor,
        ),
        if (shortHeight > 0)
          Container(
            height: shortHeight,
            margin: _barGap,
            decoration: BoxDecoration(
              border: Border.all(color: TrendChartCatalog.spendingLineColor),
            ),
          ),
        _amount(
          ComparisonCategoryBreakdown.wholeDollars(moneyOut),
          color: TrendChartCatalog.spendingLineColor,
          isLatest: isLatest,
        ),
      ],
    ),
  );

  Widget _amount(
    String amount, {
    required Color color,
    required bool isLatest,
  }) => SizedBox(
    height: _amountHeight,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        amount,
        style: (isLatest ? EText.headline.small : EText.label.medium).copyWith(
          color: color,
        ),
      ),
    ),
  );

  /// Back-to-back years go by the year they end in.
  String _columnName(SpendingPeriod period) {
    if (comparison.periods.areBackToBackYears) return '${period.lastDay.year}';
    return period.title ??
        (identical(period, comparison.later.period) ? 'Later' : 'Earlier');
  }

  int _basis(SpendingPeriod period, int cents) =>
      _isPerYear ? period.annualCents(cents) : cents;

  Widget _dates() {
    if (!comparison.periods.areBackToBackYears) {
      return ComparisonDates(periods: comparison.periods);
    }
    final SpendingPeriod later = comparison.later.period;
    return Text(
      'Each column is 365 days ending ${DateFormat.MMMd().format(later.lastDay.localMidnight)}. '
      'Latest: ${ComparisonDates.caption(later)}.'
      '${comparison.periodsSideBySide.any((flow) => flow.hasEmptyMonth) ? '\n* A month has no transactions.' : ''}',
      style: EText.caption,
    );
  }
}
