import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'category_comparison_detail.dart';
import 'comparison_cash_flow.dart';
import 'comparison_category_breakdown.dart';
import 'comparison_date_controls.dart';
import 'conscious_spending_numbers_card.dart';
import 'explore_comparison_selection.dart';
import 'lifestyle_history.dart';
import 'spending_comparison_provider.dart';
import 'trends_providers.dart';
import 'historical_charts_screen.dart';

class const ExploreScreen({
  required final ValueChanged<SelectedSpendingCategory?> onActivitySelected,
  final VoidCallback? onBack,
  final bool showSelectedCategoryFirst = false,
}) extends ConsumerWidget {
  static const _threePaneWidth = 1060.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SpendingComparison> comparison = ref.watch(
      spendingComparisonProvider,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        title: 'Explore',
        leading: onBack == null
            ? const ESyncPhaseIcon()
            : BackButton(onPressed: onBack),
        automaticallyImplyLeading: false,
      ),
      body: comparison.when(
        data: (data) => _comparisonPage(context, ref, data),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ELoadErrorView(
          screenName: 'Explore',
          error: error,
          stackTrace: stackTrace,
        ),
      ),
    );
  }

  Widget _comparisonPage(
    BuildContext context,
    WidgetRef ref,
    SpendingComparison comparison,
  ) {
    final SelectedSpendingCategory? selection = ref.watch(
      exploreComparisonSelectionProvider,
    );
    final CategoryChange? selectedCategory = selection == null
        ? null
        : comparison.categories
              .where((category) => category.categoryId == selection.id)
              .firstOrNull;
    final history = _ExploreHistory(
      comparison: comparison,
      category: selectedCategory,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool wide = constraints.maxWidth >= _threePaneWidth;
        final breakdown = ComparisonCategoryBreakdown(
          comparison: comparison,
          selection: selection,
          onCategorySelected: (category) =>
              _selectCategory(context, ref, category, wide: wide),
        );
        final CategoryComparisonDetail? detail = selectedCategory == null
            ? null
            : CategoryComparisonDetail(
                category: selectedCategory,
                comparison: comparison,
                showDates: false,
                onActivitySelected: () => onActivitySelected(selection),
              );
        return ListView(
          key: const PageStorageKey('explore'),
          padding: ELayout.pagePadding.plusBottomInset(context),
          children: [
            ComparisonDateControls(periods: comparison.periods),
            if (comparison.staleSince case final CalendarDay staleSince)
              StaleHistoryCaption(staleSince: staleSince),
            for (final String warning in comparison.coverageWarnings)
              Padding(
                padding: const EdgeInsets.only(top: ELayout.spaceXs),
                child: Text(warning, style: EText.caption),
              ),
            ELayout.vSpace.xl,
            if (wide)
              _linkedComparisonPanes(
                history: history,
                breakdown: breakdown,
                detail: detail,
              )
            else ...[
              if (showSelectedCategoryFirst && detail != null) ...[
                detail,
                ELayout.vSpace.xl,
              ],
              breakdown,
              ELayout.vSpace.xl,
              history,
            ],
            ELayout.vSpace.xl,
            ComparisonCashFlow(comparison: comparison),
            ELayout.vSpace.md,
            _comparisonActions(context),
            ELayout.vSpace.xl,
            const _IncomeAllocation(),
          ],
        );
      },
    );
  }

  Widget _linkedComparisonPanes({
    required Widget history,
    required Widget breakdown,
    required Widget? detail,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 4, child: history),
      ELayout.hSpace.lg,
      Expanded(flex: 3, child: breakdown),
      ELayout.hSpace.lg,
      Expanded(
        flex: 4,
        child:
            detail ??
            Text(
              'Select a category to inspect purchases and refunds.',
              style: EText.caption,
            ),
      ),
    ],
  );

  Widget _comparisonActions(BuildContext context) => Wrap(
    spacing: ELayout.spaceSm,
    runSpacing: ELayout.spaceXs,
    children: [
      OutlinedButton(
        onPressed: () => onActivitySelected(null),
        child: const Text('View both periods in Activity'),
      ),
      OutlinedButton(
        onPressed: () => SpendingPreviewScreen.show(context, label: 'Travel'),
        child: const Text('Preview spending in Plan'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => const HistoricalChartsScreen()),
        ),
        child: const Text('Net worth and other charts'),
      ),
    ],
  );

  void _selectCategory(
    BuildContext context,
    WidgetRef ref,
    CategoryChange category, {
    required bool wide,
  }) {
    ref
        .read(exploreComparisonSelectionProvider.notifier)
        .selectCategory(category.categoryId);
    if (wide) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _CategoryComparisonScreen(
          selection: SelectedSpendingCategory(category.categoryId),
          title: category.name,
          onActivitySelected: onActivitySelected,
        ),
      ),
    );
  }
}

class const _CategoryComparisonScreen({
  required final SelectedSpendingCategory selection,
  required final String title,
  required final ValueChanged<SelectedSpendingCategory?> onActivitySelected,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SpendingComparison> comparison = ref.watch(
      spendingComparisonProvider,
    );
    return Scaffold(
      appBar: EAppHeader(title: title),
      body: comparison.when(
        data: (data) => _categoryPage(context, data),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ELoadErrorView(
          screenName: title,
          error: error,
          stackTrace: stackTrace,
        ),
      ),
    );
  }

  Widget _categoryPage(BuildContext context, SpendingComparison comparison) {
    final CategoryChange? category = comparison.categories
        .where((category) => category.categoryId == selection.id)
        .firstOrNull;
    return ListView(
      padding: ELayout.pagePadding.plusBottomInset(context),
      children: [
        if (category != null) ...[
          CategoryComparisonDetail(
            category: category,
            comparison: comparison,
            showTitle: false,
            onActivitySelected: () => onActivitySelected(selection),
          ),
          ELayout.vSpace.xl,
        ] else ...[
          ComparisonDates(periods: comparison.periods),
          ELayout.vSpace.sm,
          Text(
            'No recorded lifestyle costs for this category on these dates.',
            style: EText.caption,
          ),
          ELayout.vSpace.lg,
        ],
        _ExploreHistory(comparison: comparison, category: category),
      ],
    );
  }
}

class const _ExploreHistory({
  required final SpendingComparison comparison,
  required final CategoryChange? category,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<BankTransaction> transactions =
        ref.watch(transactionsListProvider).value ?? const [];
    final List<LifeEvent> events =
        ref.watch(lifeEventsProvider).value ?? const [];
    return LifestyleHistory(
      comparison: comparison,
      transactions: transactions,
      lifeEvents: events,
      selection: category == null
          ? null
          : SelectedSpendingCategory(category!.categoryId),
      categoryName: category?.name,
      onLifeEventSelected: ref
          .read(exploreComparisonSelectionProvider.notifier)
          .selectEvent,
    );
  }
}

class const _IncomeAllocation() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ConsciousSpendingNumbers> numbers = ref.watch(
      consciousSpendingNumbersProvider,
    );
    if (numbers.hasError && !numbers.hasValue) {
      return ELoadErrorView(
        screenName: 'Where my income goes',
        error: numbers.error!,
        stackTrace: numbers.stackTrace,
      );
    }
    return ConsciousSpendingNumbersCard(
      consciousSpendingNumbers: numbers.value,
    );
  }
}
