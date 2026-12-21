import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'explore_comparison_selection.dart';

class const ComparisonCategoryBreakdown({
  required final SpendingComparison comparison,
  required final ValueChanged<CategoryChange> onCategorySelected,
  final SelectedSpendingCategory? selection,
  final int? maxCategories,
}) extends StatelessWidget {
  /// Grouped, never compacted: "$2.4k" would hide what a comparison is for.
  static String wholeDollars(int cents) =>
      _wholeDollarFormat.format((cents / 100).round());

  static String signedAmount(int cents) =>
      cents > 0 ? '+${wholeDollars(cents)}' : wholeDollars(cents);

  static final _wholeDollarFormat = NumberFormat.currency(
    symbol: r'$',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final List<CategoryChange> categories = comparison.categories
        .take(maxCategories ?? comparison.categories.length)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          comparison.canCompare
              ? 'What changed'
              : 'Lifestyle costs by category',
          style: EText.section,
        ),
        ELayout.vSpace.xs,
        if (categories.isEmpty)
          Text('No lifestyle purchases in these periods.', style: EText.caption)
        else ...[
          Text(
            !comparison.canCompare
                ? 'Recorded later-period totals'
                : comparison.usesAnnualRate
                ? 'Ranked by change at a common yearly rate'
                : 'Ranked by contribution to the change',
            style: EText.caption,
          ),
          ELayout.vSpace.sm,
          for (final CategoryChange category in categories)
            _categoryRow(category),
        ],
      ],
    );
  }

  Widget _categoryRow(CategoryChange category) {
    final int? change = category.changeCents;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: ELayout.spaceXs),
      selected: selection != null && selection!.id == category.categoryId,
      leading: SizedBox(
        width: 4,
        height: 24,
        child: ColoredBox(
          color: CategoryColor.forCategoryId(
            category.categoryId,
            categoryName: category.name,
          ),
        ),
      ),
      title: Text(category.name, style: EText.body.medium),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            change == null
                ? wholeDollars(category.later.lifestyleCents)
                : signedAmount(change),
            style: EText.body.medium.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          ELayout.hSpace.sm,
          const Icon(Icons.chevron_right, size: 16, color: EColors.textMuted),
        ],
      ),
      onTap: () => onCategorySelected(category),
    );
  }
}
