import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/data/repositories/categories_repository.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/categories/category_spend_pace.dart';
import 'package:spend_trends/domain/categories/special_category.dart';
import 'package:spend_trends/ui/widgets/app_primary_button.dart';

import 'category_spend_windows_row.dart';
import 'rule_match_caption_line.dart';

class const CategoriesSpendingPane({
  required final String? selectedCategoryId,
  required final Map<String, SpendCategory> categoriesById,
  required final Map<String, CategorySpendPace> pacesByCategoryId,

  /// 1y average, spending its rule excludes from lifestyle costs.
  required final int excludedFromLifestyleMonthlyCents,
  required final void Function(SpendCategory category) onCategoryOpened,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = selectedCategoryId == null
        ? null
        : categoriesById[selectedCategoryId];
    return ListView(
      padding: ELayout.pagePadding.plusBottomInset(context),
      children: [
        if (selected == null)
          _spendingOverview()
        else
          _categoryDetail(ref, selected),
      ],
    );
  }

  int get _totalYearlySpendCents {
    var total = 0;
    for (final entry in pacesByCategoryId.entries) {
      if (SpecialCategory.isFlowId(entry.key)) continue;
      total += entry.value.oneYearAnnualCents;
    }
    return total;
  }

  Widget _spendingOverview() {
    final totalYearlySpend = _totalYearlySpendCents;
    final ranked =
        [
          for (final entry in pacesByCategoryId.entries)
            if (!SpecialCategory.isFlowId(entry.key) &&
                entry.value.oneYearAnnualCents > 0)
              entry.value,
        ]..sort(
          (left, right) =>
              right.oneYearAnnualCents.compareTo(left.oneYearAnnualCents),
        );
    final top = ranked.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Spending per year', style: EText.sectionTitle),
        ELayout.vSpace.sm,
        Text(
          totalYearlySpend == 0 ? '—' : formatCents(totalYearlySpend),
          style: EText.headline.small,
        ),
        Text('a year, based on the last 12 months', style: EText.caption),
        if (excludedFromLifestyleMonthlyCents > 0) ...[
          ELayout.vSpace.xs,
          Text(
            'Not counted: ${formatCents(excludedFromLifestyleMonthlyCents * 12)} '
            'a year of one-offs, like a closing.',
            style: EText.caption,
          ),
        ],
        ELayout.vSpace.lg,
        Text(
          'Biggest categories',
          style: EText.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        ELayout.vSpace.sm,
        if (top.isEmpty)
          Text('No spending yet.', style: EText.caption)
        else
          for (final row in top) ...[
            Text(
              totalYearlySpend == 0
                  ? row.categoryName
                  : '${row.categoryName} · '
                        '${_percentOf(row.oneYearAnnualCents, totalYearlySpend)} · '
                        '${formatCents(row.oneYearAnnualCents)} / yr',
              style: EText.body.medium,
            ),
            ELayout.vSpace.xs,
          ],
      ],
    );
  }

  Widget _categoryDetail(WidgetRef ref, SpendCategory category) {
    final CategorySpendPace? spendPace = pacesByCategoryId[category.id];
    final int annual = spendPace?.oneYearAnnualCents ?? 0;
    final totalYearlySpend = _totalYearlySpendCents;
    final rules =
        ref.watch(categorizationRulesProvider).asData?.value ??
        const <CategorizationRule>[];
    final categoryRules = [
      for (final rule in rules)
        if (rule.categoryId == category.id) rule,
    ];

    final builtInCaption = category.builtInCaption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(category.name, style: EText.sectionTitle),
        if (builtInCaption != null) ...[
          ELayout.vSpace.xs,
          Text(builtInCaption, style: EText.caption),
        ],
        ELayout.vSpace.lg,
        Text(
          'Average spend per month',
          style: EText.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        ELayout.vSpace.xs,
        CategorySpendWindowsRow(
          monthlyCents: (window) => spendPace?.monthlyCents(window) ?? 0,
        ),
        ELayout.vSpace.md,
        Text(
          'Per year, based on the last 12 months',
          style: EText.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        ELayout.vSpace.xs,
        Text(
          annual == 0 ? '—' : '${formatCents(annual)} / yr',
          style: EText.section.copyWith(fontWeight: FontWeight.w600),
        ),
        if (!category.isFlow && totalYearlySpend > 0) ...[
          ELayout.vSpace.xs,
          Text(
            '${_percentOf(annual, totalYearlySpend)} of yearly spending',
            style: EText.caption,
          ),
        ],
        ELayout.vSpace.lg,
        Text(
          'Rules',
          style: EText.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        ELayout.vSpace.xs,
        if (categoryRules.isEmpty)
          Text('No merchant rules yet.', style: EText.caption)
        else ...[
          Text(
            categoryRules.length == 1
                ? '1 rule'
                : '${categoryRules.length} rules',
            style: EText.body.medium,
          ),
          for (final rule in categoryRules) RuleMatchCaptionLine(rule: rule),
        ],
        ELayout.vSpace.lg,
        AppPrimaryButton(
          onPressed: () => onCategoryOpened(category),
          child: const Text('Edit'),
        ),
      ],
    );
  }

  String _percentOf(int part, int whole) {
    if (whole <= 0) return '0%';
    final pct = ((part / whole) * 100).round();
    return '$pct%';
  }
}
