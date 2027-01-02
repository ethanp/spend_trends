import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/retirement/fire_outlook_card.dart';
import 'package:finances/ui/retirement/retirement_chart_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'explore_comparison_selection.dart';
import 'left_over_by_period.dart';
import 'money_flow_history.dart';
import 'spending_comparison_provider.dart';
import 'year_in_plan_card.dart';

/// Is money coming in well against money going out, and where does that leave
/// the financial plan.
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
        extraActionLines: 1,
        leading: ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
        actions: [FireOutlookCard()],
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
    final ExploreComparisonSelection selection = ref.read(
      exploreComparisonSelectionProvider.notifier,
    );
    final Retirement? retirement = ref.watch(draftedRetirementProvider).value;
    return EPageList(
      key: const PageStorageKey('overview'),
      children: [
        LeftOverByPeriod(
          comparison: comparison,
          onColumnsSelected: () {
            selection.clearCategory();
            onExploreSelected();
          },
        ),
        // Without any history the chart is empty and the outlook would be a
        // verdict on zeros.
        if (comparison.history.isNotEmpty) ...[
          const YearInPlanCard(),
          ELayout.vSpace.xl,
          _flowAndPlan(
            flow: (chartHeight) => MoneyFlowHistory(
              comparison: comparison,
              maxChartHeight: chartHeight,
              lifeEvents: ref.watch(lifeEventsProvider).value ?? const [],
              onLifeEventSelected: (event) {
                selection.clearCategory();
                selection.selectEvent(event);
                onExploreSelected();
              },
            ),
            plan: retirement == null ? null : _planCard(retirement),
          ),
        ],
      ],
    );
  }

  /// Side by side the money chart grows to stand as tall as the plan card.
  Widget _flowAndPlan({
    required Widget Function(double chartHeight) flow,
    required Widget? plan,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      if (plan == null || constraints.maxWidth < 900) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ELayout.spaceLg,
          children: [flow(320), ?plan],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ELayout.spaceLg,
        children: [
          Expanded(child: flow(430)),
          Expanded(child: plan),
        ],
      );
    },
  );

  /// Null until there are simulated years to draw; the outlook in the top bar
  /// says what is missing.
  Widget? _planCard(Retirement retirement) => retirement.years.isEmpty
      ? null
      : RetirementChartCard(
          retirement: retirement,
          heading: const ECardHeader(title: 'Financial plan (today’s dollars)'),
        );
}
