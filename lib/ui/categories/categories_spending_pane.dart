import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/categories/category_spend_pace.dart';
import 'package:finances/domain/categories/special_category.dart';

class const CategoriesSpendingPane({
  required final Map<String, CategorySpendPace> pacesByCategoryId,

  /// 1y average, spending its rule excludes from lifestyle costs.
  required final int excludedFromLifestyleMonthlyCents,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: ELayout.pagePadding.plusBottomInset(context),
      children: [_spendingOverview()],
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

  String _percentOf(int part, int whole) {
    if (whole <= 0) return '0%';
    final pct = ((part / whole) * 100).round();
    return '$pct%';
  }
}
