import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/activity/activity_screen.dart';
import 'package:finances/ui/trends/comparison_cash_flow.dart';
import 'package:finances/ui/trends/comparison_category_breakdown.dart';
import 'package:finances/ui/trends/comparison_date_controls.dart';
import 'package:finances/ui/trends/explore_comparison_selection.dart';
import 'package:finances/ui/trends/explore_screen.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The comparison tables for the time before and after a life event, on the
/// periods [ExploreComparisonSelection.selectEvent] chose.
class const LifeEventComparisonScreen({required final LifeEvent lifeEvent})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: EAppHeader(eyebrow: 'Before & after', title: lifeEvent.title),
    body: ref
        .watch(spendingComparisonProvider)
        .when(
          data: (comparison) => _tables(context, comparison),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => ELoadErrorView(
            screenName: lifeEvent.title,
            error: error,
            stackTrace: stackTrace,
          ),
        ),
  );

  Widget _tables(BuildContext context, SpendingComparison comparison) =>
      EPageList(
        children: [
          ComparisonDates(periods: comparison.periods),
          if (comparison.staleSince case final staleSince?)
            StaleHistoryCaption(staleSince: staleSince),
          for (final String warning in comparison.coverageWarnings)
            Text(warning, style: EText.caption),
          ELayout.vSpace.xl,
          ComparisonCashFlow(comparison: comparison),
          ELayout.vSpace.xl,
          ComparisonCategoryBreakdown(
            comparison: comparison,
            onCategorySelected: (category) => _showCategory(context, category),
          ),
          ELayout.vSpace.md,
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => _showActivity(context, null),
              child: const Text('View both periods in Activity'),
            ),
          ),
        ],
      );

  void _showCategory(BuildContext context, CategoryChange category) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CategoryComparisonScreen(
          selection: SelectedSpendingCategory(category.categoryId),
          title: category.name,
          onActivitySelected: (selection) => _showActivity(context, selection),
        ),
      ),
    );
  }

  void _showActivity(BuildContext context, SelectedSpendingCategory? category) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ActivityScreen(comparison: true, category: category),
      ),
    );
  }
}
