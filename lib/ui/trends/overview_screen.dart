import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/retirement/fire_outlook_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'comparison_category_breakdown.dart';
import 'comparison_date_controls.dart';
import 'explore_comparison_selection.dart';
import 'lifestyle_history.dart';
import 'spending_comparison_provider.dart';

class const OverviewScreen({required final VoidCallback onExploreSelected})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SpendingComparison> comparison = ref.watch(
      spendingComparisonProvider,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const EAppHeader(
        title: 'Overview',
        leading: ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
      ),
      body: comparison.when(
        data: (data) => _comparisonPage(context, ref, data),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ELoadErrorView(
          screenName: 'Overview',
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
    final List<BankTransaction> transactions =
        ref.watch(transactionsListProvider).value ?? const [];
    final List<LifeEvent> events =
        ref.watch(lifeEventsProvider).value ?? const [];
    final ExploreComparisonSelection selection = ref.read(
      exploreComparisonSelectionProvider.notifier,
    );
    return ListView(
      key: const PageStorageKey('overview'),
      padding: ELayout.pagePadding.plusBottomInset(context),
      children: [
        _LifestyleHeadline(comparison: comparison),
        ELayout.vSpace.xl,
        _historyAndCategories(
          history: LifestyleHistory(
            comparison: comparison,
            transactions: transactions,
            lifeEvents: events,
            onLifeEventSelected: (event) {
              selection.clearCategory();
              selection.selectEvent(event);
              onExploreSelected();
            },
          ),
          breakdown: ComparisonCategoryBreakdown(
            comparison: comparison,
            maxCategories: 6,
            onCategorySelected: (category) {
              selection.selectCategory(category.categoryId);
              onExploreSelected();
            },
          ),
        ),
        ELayout.vSpace.lg,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () {
              selection.clearCategory();
              onExploreSelected();
            },
            child: const Text('Explore comparison'),
          ),
        ),
        // Without any history the outlook would be a verdict on zeros.
        if (comparison.history.isNotEmpty) ...[
          ELayout.vSpace.xl,
          const Align(
            alignment: Alignment.centerLeft,
            child: FireOutlookCard(),
          ),
        ],
      ],
    );
  }

  Widget _historyAndCategories({
    required Widget history,
    required Widget breakdown,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 840) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [history, ELayout.vSpace.xl, breakdown],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: history),
          ELayout.hSpace.xl,
          Expanded(flex: 2, child: breakdown),
        ],
      );
    },
  );
}

class const _LifestyleHeadline({required final SpendingComparison comparison})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final int? change = comparison.lifestyleChangeCents;
    final bool canCompare = comparison.canCompare;
    final bool showAnnualRate =
        canCompare &&
        (comparison.usesAnnualRate || comparison.later.period.days == 365);
    final int amount = showAnnualRate
        ? comparison.later.period.annualCents(comparison.later.lifestyleCents)
        : comparison.later.lifestyleCents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          showAnnualRate ? 'Annual lifestyle cost' : 'Recorded lifestyle cost',
          style: EText.cardTitle,
        ),
        ELayout.vSpace.xs,
        if (comparison.history.isEmpty)
          Text(
            'Sync or import transactions to see your spending history.',
            style: EText.caption,
          )
        else
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ELayout.spaceMd,
            runSpacing: ELayout.spaceXs,
            children: [
              Text(
                ComparisonCategoryBreakdown.wholeDollars(amount),
                style: EText.headline.large.copyWith(fontSize: ELayout.typeSize(42)),
              ),
              if (showAnnualRate)
                Text(
                  '${ComparisonCategoryBreakdown.wholeDollars((amount / 12).round())} / month',
                  style: EText.body.large,
                ),
              if (change != null)
                Text(
                  change == 0
                      ? 'No net change'
                      : '${ComparisonCategoryBreakdown.signedAmount(change)} ${comparison.usesAnnualRate ? 'per year' : 'vs earlier'}',
                  style: EText.label.medium,
                ),
            ],
          ),
        ELayout.vSpace.md,
        ComparisonDates(periods: comparison.periods),
        if (comparison.staleSince case final CalendarDay staleSince)
          StaleHistoryCaption(staleSince: staleSince),
        for (final String warning in comparison.coverageWarnings)
          Padding(
            padding: const EdgeInsets.only(top: ELayout.spaceXs),
            child: Text(warning, style: EText.caption),
          ),
      ],
    );
  }
}
