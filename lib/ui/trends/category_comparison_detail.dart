import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'compared_figures.dart';
import 'comparison_category_breakdown.dart';
import 'comparison_date_controls.dart';
import 'merchant_comparison.dart';
import 'monthly_posted_bars.dart';

class const CategoryComparisonDetail({
  required final CategoryChange category,
  required final SpendingComparison comparison,
  required final VoidCallback onActivitySelected,
  final bool showTitle = true,
  final bool showDates = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final CategorySpending earlier = category.earlier;
    final CategorySpending later = category.later;
    final int? change = category.changeCents;
    final Map<String, int> lifestyleCents = _lifestyleCentsByTransaction();
    final String? monthlyPattern = _monthlyChangePattern();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTitle) ...[
          Text(
            category.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EText.section.copyWith(
              color: CategoryColor.forCategoryId(
                category.categoryId,
                categoryName: category.name,
              ),
            ),
          ),
          ELayout.vSpace.sm,
        ],
        if (showDates) ComparisonDates(periods: comparison.periods),
        if (change != null) ...[
          ELayout.vSpace.md,
          Text(
            '${ComparisonCategoryBreakdown.signedAmount(change)} ${comparison.usesAnnualRate ? '/ year' : 'change'}',
            style: EText.cardTitle,
          ),
        ],
        if (monthlyPattern != null)
          Text(monthlyPattern, style: EText.body.small),
        if (!comparison.canCompare)
          Text(
            'Some history is incomplete. These are recorded amounts.',
            style: EText.caption,
          ),
        ELayout.vSpace.sm,
        ComparedFigures(
          figures: _categoryFigures(earlier, later, lifestyleCents),
        ),
        ELayout.vSpace.md,
        MonthlyPostedBars(
          category: category,
          history: comparison.history,
          color: CategoryColor.forCategoryId(
            category.categoryId,
            categoryName: category.name,
          ),
        ),
        ELayout.vSpace.md,
        MerchantComparison(
          category: category,
          lifestyleCents: lifestyleCents,
        ),
        ELayout.vSpace.md,
        _categoryActions(context),
        ELayout.vSpace.md,
        _purchaseBreakdown(earlier, later, lifestyleCents),
      ],
    );
  }

  List<ComparedFigure> _categoryFigures(
    CategorySpending earlier,
    CategorySpending later,
    Map<String, int> lifestyleCents,
  ) => [
    ComparedFigure.money(
      'Lifestyle cost',
      earlier.lifestyleCents,
      later.lifestyleCents,
    ),
    if (comparison.canCompare && comparison.usesAnnualRate)
      ComparedFigure.money(
        '365-day equivalent',
        earlier.period.annualCents(earlier.lifestyleCents),
        later.period.annualCents(later.lifestyleCents),
      ),
    ComparedFigure(
      'Purchase charges',
      '${earlier.purchaseCount}',
      '${later.purchaseCount}',
    ),
    ComparedFigure(
      'Months with charges',
      '${_monthsWithPurchases(earlier, lifestyleCents)}',
      '${_monthsWithPurchases(later, lifestyleCents)}',
    ),
    ComparedFigure(
      'Average charge',
      _averageCharge(earlier),
      _averageCharge(later),
    ),
    ComparedFigure.money('Refunds', earlier.refundCents, later.refundCents),
    if (earlier.principalCents != 0 || later.principalCents != 0)
      ComparedFigure.money(
        'Principal removed',
        earlier.principalCents,
        later.principalCents,
      ),
  ];

  Widget _categoryActions(BuildContext context) => Wrap(
    spacing: ELayout.spaceSm,
    runSpacing: ELayout.spaceXs,
    children: [
      OutlinedButton(
        onPressed: onActivitySelected,
        child: const Text('View in Activity'),
      ),
      if (category.annualChangeCents != null &&
          !SpecialCategory.isHousingId(category.categoryId) &&
          !SpecialCategory.isHousingName(category.name))
        OutlinedButton(
          onPressed: () => SpendingPreviewScreen.show(
            context,
            label: category.name,
            category: category,
          ),
          child: const Text('Preview in Plan'),
        ),
    ],
  );

  Widget _purchaseBreakdown(
    CategorySpending earlier,
    CategorySpending later,
    Map<String, int> lifestyleCents,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Largest purchases and refunds', style: EText.cardTitle),
      ELayout.vSpace.xs,
      Text(
        'Charges count posted transactions. Several charges can come from one visit.',
        style: EText.caption,
      ),
      ELayout.vSpace.sm,
      _CategoryPurchases(
        label: 'Later period',
        spending: later,
        lifestyleCents: lifestyleCents,
      ),
      ELayout.vSpace.sm,
      _CategoryPurchases(
        label: 'Earlier period',
        spending: earlier,
        lifestyleCents: lifestyleCents,
      ),
    ],
  );

  String? _monthlyChangePattern() {
    if (!comparison.canCompare) return null;
    final List<DateTime> earlierMonths = _fullMonths(category.earlier.period);
    final List<DateTime> laterMonths = _fullMonths(category.later.period);
    if (earlierMonths.length < 2 ||
        earlierMonths.length != laterMonths.length) {
      return null;
    }
    final monthlyCents = <(int, int), int>{};
    for (final entry in comparison.history) {
      if (entry.categoryId != category.categoryId) continue;
      monthlyCents.update(
        (entry.day.year, entry.day.month),
        (cents) => cents + entry.lifestyleCents,
        ifAbsent: () => entry.lifestyleCents,
      );
    }
    final changes = <DateTime, int>{
      for (final (int index, DateTime month) in laterMonths.indexed)
        month:
            (monthlyCents[(month.year, month.month)] ?? 0) -
            (monthlyCents[(
                  earlierMonths[index].year,
                  earlierMonths[index].month,
                )] ??
                0),
    };
    final changed = changes.entries.where((entry) => entry.value != 0).toList();
    if (changed.isEmpty) {
      return 'Same net cost in each of ${changes.length} matched months.';
    }
    if (changed.length == 1) {
      final int cents = changed.single.value;
      final String month = DateFormat.yMMMM().format(changed.single.key);
      return '${formatCents(cents.abs())} ${cents > 0 ? 'more' : 'less'} in $month. '
          'Other ${changes.length - 1} matched months unchanged.';
    }
    final int firstChange = changed.first.value;
    if (changed.length == changes.length &&
        changed.every((entry) => entry.value == firstChange)) {
      return '${formatCents(firstChange.abs())} ${firstChange > 0 ? 'more' : 'less'} '
          'in each of ${changes.length} matched months.';
    }
    final int increases = changed.where((entry) => entry.value > 0).length;
    return 'Among ${changes.length} matched months, '
        '$increases increased and ${changed.length - increases} decreased.';
  }

  List<DateTime> _fullMonths(SpendingPeriod period) {
    final DateTime start = period.firstDay.localMidnight;
    final DateTime end = period.lastDay.localMidnight;
    if (start.day != 1 || end.day != DateTime(end.year, end.month + 1, 0).day) {
      return const [];
    }
    return [
      for (
        var month = start;
        !month.isAfter(end);
        month = DateTime(month.year, month.month + 1)
      )
        month,
    ];
  }

  Map<String, int> _lifestyleCentsByTransaction() => {
    for (final entry in comparison.history)
      if (entry.transactionId case final String id)
        if (entry.categoryId == category.categoryId) id: entry.lifestyleCents,
  };

  int _monthsWithPurchases(CategorySpending spending, Map<String, int> cents) =>
      {
        for (final BankTransaction transaction in spending.transactions)
          if ((cents[transaction.id] ?? 0) > 0)
            (transaction.postedDay.year, transaction.postedDay.month),
      }.length;

  String _averageCharge(CategorySpending spending) =>
      spending.averagePurchaseCents == null
      ? '—'
      : formatCents(spending.averagePurchaseCents!);
}

class const _CategoryPurchases({
  required final String label,
  required final CategorySpending spending,
  required final Map<String, int> lifestyleCents,
}) extends StatelessWidget {
  static const _previewCount = 6;

  @override
  Widget build(BuildContext context) {
    final List<BankTransaction> transactions =
        spending.transactions
            .where((transaction) => lifestyleCents.containsKey(transaction.id))
            .toList()
          ..sort((first, second) {
            final int byAmount = lifestyleCents[second.id]!.abs().compareTo(
              lifestyleCents[first.id]!.abs(),
            );
            return byAmount != 0
                ? byAmount
                : second.postedAtMillis.compareTo(first.postedAtMillis);
          });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: EText.label.medium),
        if (transactions.isEmpty)
          Text('No recorded purchases or refunds.', style: EText.caption)
        else
          for (final BankTransaction transaction in transactions.take(
            _previewCount,
          ))
            _purchase(transaction),
        if (transactions.length > _previewCount)
          Text(
            'Showing $_previewCount of ${transactions.length}. View all in Activity.',
            style: EText.caption,
          ),
      ],
    );
  }

  Widget _purchase(BankTransaction transaction) {
    final int cents = lifestyleCents[transaction.id]!;
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.zero,
      title: Text(
        transaction.merchantLabel,
        style: EText.body.small,
      ),
      subtitle: Text(
        [
          transaction.postedDay.localMidnight.monthDayCaption,
          if (cents < 0) 'Refund',
          if (transaction.note case final String note when note.isNotEmpty)
            note,
        ].join(' · '),
        style: EText.caption,
      ),
      trailing: Text(formatCents(cents), style: EText.label.medium),
    );
  }
}
