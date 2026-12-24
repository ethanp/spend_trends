import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/historical_cpi.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'compared_figures.dart';

class const ComparisonCashFlow({required final SpendingComparison comparison})
    extends StatefulWidget {
  @override
  State<ComparisonCashFlow> createState() => _ComparisonCashFlowState();
}

class _ComparisonCashFlowState() extends State<ComparisonCashFlow> {
  bool _show365DayRate = false;

  @override
  Widget build(BuildContext context) {
    final SpendingTotals earlier = widget.comparison.earlier;
    final SpendingTotals later = widget.comparison.later;
    final bool useRate =
        widget.comparison.usesAnnualRate && widget.comparison.canCompare;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cash flow on these dates', style: EText.section),
        if (useRate) ...[
          ELayout.vSpace.sm,
          Wrap(
            spacing: ELayout.spaceSm,
            children: [
              ChoiceChip(
                label: const Text('Actual totals'),
                selected: !_show365DayRate,
                onSelected: (_) => setState(() => _show365DayRate = false),
              ),
              ChoiceChip(
                label: const Text('365-day equivalent'),
                selected: _show365DayRate,
                onSelected: (_) => setState(() => _show365DayRate = true),
              ),
            ],
          ),
        ],
        ELayout.vSpace.sm,
        ComparedFigures(
          figures: _cashFlowFigures(earlier, later, useRate && _show365DayRate),
        ),
        _spendingReconciliation(earlier, later),
        _InflationComparison(comparison: widget.comparison),
      ],
    );
  }

  List<ComparedFigure> _cashFlowFigures(
    SpendingTotals earlier,
    SpendingTotals later,
    bool useRate,
  ) {
    ComparedFigure amount(
      String label,
      int Function(SpendingTotals) cents, {
      String? explanation,
    }) => ComparedFigure.money(
      label,
      useRate ? earlier.period.annualCents(cents(earlier)) : cents(earlier),
      useRate ? later.period.annualCents(cents(later)) : cents(later),
      explanation: explanation,
    );

    return [
      amount(
        'Income',
        (total) => total.payCents,
        explanation: 'Take-home + payroll investments',
      ),
      amount('Lifestyle cost', (total) => total.lifestyleCents),
      amount('Total spending', (total) => total.spendingCents),
      amount(
        'Investments',
        (total) => total.investmentCents,
        explanation: 'Includes principal paid to equity',
      ),
      amount('Payroll investments', (total) => total.payrollContributionCents),
      amount(
        'Cash savings',
        (total) => total.savingsCents,
        explanation: 'Cash remaining after spending and investments',
      ),
      amount('Transfers', (total) => total.transferCents),
    ];
  }

  Widget _spendingReconciliation(
    SpendingTotals earlier,
    SpendingTotals later,
  ) => ExpansionTile(
    key: const PageStorageKey('spending-included'),
    tilePadding: EdgeInsets.zero,
    childrenPadding: const EdgeInsets.only(bottom: ELayout.spaceMd),
    title: Text('What’s included in spending?', style: EText.body.medium),
    children: [
      ComparedFigures(
        figures: [
          ComparedFigure.money(
            'Lifestyle cost',
            earlier.lifestyleCents,
            later.lifestyleCents,
          ),
          ComparedFigure.money(
            'Left out of plan',
            earlier.excludedCents,
            later.excludedCents,
          ),
          ComparedFigure.money(
            'Principal paid',
            earlier.principalCents,
            later.principalCents,
          ),
          ComparedFigure.money(
            'Total spending',
            earlier.spendingCents,
            later.spendingCents,
          ),
        ],
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Observed spending includes the three amounts above. Rules decide '
          'what is left out of the plan. Mortgage principal converts cash to '
          'equity.',
          style: EText.caption,
        ),
      ),
      _SpendingAdjustments(label: 'Later period entries', totals: later),
      _SpendingAdjustments(label: 'Earlier period entries', totals: earlier),
    ],
  );
}

class const _SpendingAdjustments({
  required final String label,
  required final SpendingTotals totals,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ExpansionTile(
    key: PageStorageKey(label),
    tilePadding: EdgeInsets.zero,
    title: Text(label, style: EText.label.medium),
    children: [
      if (totals.excludedTransactions.isEmpty &&
          totals.principalPayments.isEmpty)
        Text(
          'Nothing left out and no principal payments.',
          style: EText.caption,
        ),
      for (final BankTransaction transaction in totals.excludedTransactions)
        _entry(
          transaction.merchantLabel,
          '${transaction.postedDay.localMidnight.monthDayCaption} · Left out',
          -transaction.amountCents,
        ),
      for (final payment in totals.principalPayments)
        _entry(
          'Mortgage principal',
          payment.isHomeOverlap
              ? '${payment.day.localMidnight.monthDayCaption} · Prior home'
              : payment.day.localMidnight.monthDayCaption,
          payment.cents,
        ),
    ],
  );

  Widget _entry(String title, String date, int cents) => ListTile(
    dense: true,
    visualDensity: VisualDensity.compact,
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: EText.body.small),
    subtitle: Text(date, style: EText.caption),
    trailing: Text(formatCents(cents), style: EText.label.medium),
  );
}

class const _InflationComparison({required final SpendingComparison comparison})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final int? earlier = _adjustedLifestyleCents(comparison.earlier.period);
    final int? later = _adjustedLifestyleCents(comparison.later.period);
    final String baseMonth = DateFormat.yMMMM().format(HistoricalCpi.baseMonth);
    return ExpansionTile(
      key: const PageStorageKey('inflation-adjusted'),
      tilePadding: EdgeInsets.zero,
      title: Text(
        'Inflation-adjusted lifestyle cost',
        style: EText.body.medium,
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Base month $baseMonth. Monthly CPI-U is available from January 2021 '
            'through $baseMonth, with no October 2025 observation.',
            style: EText.caption,
          ),
        ),
        if (earlier == null || later == null || !comparison.canCompare)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Requires comparable history and a published index for every month in both periods.',
              style: EText.caption,
            ),
          )
        else
          ComparedFigures(
            figures: [
              ComparedFigure.money('$baseMonth dollars', earlier, later),
              if (comparison.usesAnnualRate)
                ComparedFigure.money(
                  '365-day equivalent',
                  comparison.earlier.period.annualCents(earlier),
                  comparison.later.period.annualCents(later),
                ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => launchUrl(Uri.parse(HistoricalCpi.sourceUrl)),
            child: const Text('BLS CPI-U · U.S. city average'),
          ),
        ),
      ],
    );
  }

  int? _adjustedLifestyleCents(SpendingPeriod period) {
    final DateTime first = period.firstDay.localMidnight;
    final DateTime last = period.lastDay.localMidnight;
    final Map<(int, int), double> factorByMonth = {};
    final double? baseIndex = HistoricalCpi.indexFor(HistoricalCpi.baseMonth);
    if (baseIndex == null) return null;
    for (
      var month = DateTime(first.year, first.month);
      !month.isAfter(last);
      month = DateTime(month.year, month.month + 1)
    ) {
      final double? index = HistoricalCpi.indexFor(month);
      if (index == null) return null;
      factorByMonth[(month.year, month.month)] = baseIndex / index;
    }
    double adjusted = 0;
    for (final entry in comparison.history) {
      if (!period.contains(entry.day)) continue;
      adjusted +=
          entry.lifestyleCents *
          factorByMonth[(entry.day.year, entry.day.month)]!;
    }
    return adjusted.round();
  }
}
