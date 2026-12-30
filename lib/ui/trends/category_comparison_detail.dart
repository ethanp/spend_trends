import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:material_ui/material_ui.dart';

import 'compared_figures.dart';
import 'comparison_category_breakdown.dart';
import 'comparison_date_controls.dart';
import 'merchant_comparison.dart';
import 'monthly_posted_bars.dart';
import 'worth_it_question.dart';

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
        if (change != null) ..._repeatingAndOneOff(change),
        ELayout.vSpace.md,
        _categoryActions(context),
        if (comparison.canCompare)
          if (category.categoryId case final String categoryId)
            WorthItQuestion(
              categoryId: categoryId,
              yearlyCents: category.later.period.annualCents(
                category.later.lifestyleCents,
              ),
            ),
        if (!comparison.canCompare)
          Text(
            'Some history is incomplete. These are recorded amounts.',
            style: EText.caption,
          ),
        if (change != null && category.oneOffCents != 0 ||
            _hasOneOffs && comparison.canCompare) ...[
          ELayout.vSpace.md,
          _oneOffList(lifestyleCents),
        ],
        ELayout.vSpace.md,
        ComparedFigures(figures: _categoryFigures(earlier, later)),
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
        MerchantComparison(category: category, lifestyleCents: lifestyleCents),
        if (!comparison.canCompare) ...[
          ELayout.vSpace.md,
          _purchaseBreakdown(earlier, later, lifestyleCents),
        ],
      ],
    );
  }

  List<Widget> _repeatingAndOneOff(int change) => [
    ELayout.vSpace.md,
    Text(
      '${ComparisonCategoryBreakdown.signedAmount(change)} ${comparison.usesAnnualRate ? '/ year' : 'change'}',
      style: EText.cardTitle,
    ),
    Text(
      'Repeats ${ComparisonCategoryBreakdown.signedAmount(category.repeatingCents!)} · '
      'One-off ${ComparisonCategoryBreakdown.signedAmount(category.oneOffCents!)}',
      style: EText.body.medium,
    ),
    for (final RepeatingDifference difference in category.differences)
      Text(difference.caption, style: EText.body.small),
  ];

  bool get _hasOneOffs => [
    category.earlier,
    category.later,
  ].any((spending) => spending.transactions.any(spending.isOneOff));

  List<ComparedFigure> _categoryFigures(
    CategorySpending earlier,
    CategorySpending later,
  ) => [
    if (comparison.canCompare) ...[
      ComparedFigure.money(
        'Repeating',
        earlier.repeatingCents,
        later.repeatingCents,
      ),
      ComparedFigure.money('One-off', earlier.oneOffCents, later.oneOffCents),
    ],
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
      'Average charge',
      _averageCharge(earlier),
      _averageCharge(later),
    ),
    if (earlier.refundCents != 0 || later.refundCents != 0)
      ComparedFigure.money('Refunds', earlier.refundCents, later.refundCents),
    if (earlier.principalCents != 0 || later.principalCents != 0)
      ComparedFigure.money(
        'Principal removed',
        earlier.principalCents,
        later.principalCents,
      ),
  ];

  /// Every one-off by name, later period first, so a wrong call is visible.
  Widget _oneOffList(Map<String, int> lifestyleCents) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('One-off charges', style: EText.cardTitle),
      ELayout.vSpace.xs,
      Text(
        'Large for this category, with no regular pattern.',
        style: EText.caption,
      ),
      for (final (String label, CategorySpending spending) in [
        ('Later period', category.later),
        ('Earlier period', category.earlier),
      ])
        if (spending.transactions.any(spending.isOneOff)) ...[
          ELayout.vSpace.sm,
          _CategoryPurchases(
            label: label,
            transactions: spending.transactions.whereL(spending.isOneOff),
            lifestyleCents: lifestyleCents,
          ),
        ],
    ],
  );

  Widget _categoryActions(BuildContext context) => Wrap(
    spacing: ELayout.spaceSm,
    runSpacing: ELayout.spaceXs,
    children: [
      FilledButton(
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
      for (final (String label, CategorySpending spending) in [
        ('Later period', later),
        ('Earlier period', earlier),
      ]) ...[
        ELayout.vSpace.sm,
        _CategoryPurchases(
          label: label,
          transactions: spending.transactions,
          lifestyleCents: lifestyleCents,
          previewCount: 6,
        ),
      ],
    ],
  );

  Map<String, int> _lifestyleCentsByTransaction() => {
    for (final entry in comparison.history)
      if (entry.transactionId case final String id)
        if (entry.categoryId == category.categoryId) id: entry.lifestyleCents,
  };

  String _averageCharge(CategorySpending spending) =>
      spending.averagePurchaseCents == null
      ? '—'
      : formatCents(spending.averagePurchaseCents!);
}

class const _CategoryPurchases({
  required final String label,
  required final List<BankTransaction> transactions,
  required final Map<String, int> lifestyleCents,
  final int? previewCount,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final List<BankTransaction> ranked =
        transactions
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
        if (ranked.isEmpty)
          Text('No recorded purchases or refunds.', style: EText.caption)
        else
          for (final BankTransaction transaction in ranked.take(
            previewCount ?? ranked.length,
          ))
            _purchase(transaction),
        if (previewCount != null && ranked.length > previewCount!)
          Text(
            'Showing $previewCount of ${ranked.length}. View all in Activity.',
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
      title: Text(transaction.merchantLabel, style: EText.body.small),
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
