import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/ui/retirement/retirement_assumptions_card.dart';
import 'package:finances/ui/retirement/plan_chart_card.dart';
import 'package:finances/ui/retirement/scenario_bar.dart';
import 'package:finances/ui/retirement/retirement_starting_point_card.dart';
import 'package:finances/ui/retirement/fire_outlook_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:finances/ui/trends/conscious_spending_numbers_card.dart';
import 'package:finances/ui/trends/historical_charts_screen.dart';
import 'package:finances/ui/widgets/docked_at_scroll_bottom.dart';

/// Retirement from live balances and last year's flows, with the
/// assumptions that drive it.
class const RetirementScreen() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Retirement> retirementAsync = ref.watch(
      draftedRetirementProvider,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const EAppHeader(
        title: 'Plan',
        extraActionLines: 1,
        leading: ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
        actions: [FireOutlookCard()],
      ),
      body: SafeArea(
        bottom: false,
        child: retirementAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => ELoadErrorView(
            screenName: 'Plan',
            error: error,
            stackTrace: stackTrace,
          ),
          data: (retirement) => _retirementBody(context, retirement),
        ),
      ),
    );
  }

  /// Results beside the assumptions that drive them, so dragging a slider
  /// moves the chart in view; stacked when the window is narrow. The
  /// scenario bar stays at the bottom while the assumptions are on screen.
  Widget _retirementBody(BuildContext context, Retirement retirement) {
    final double coveredBottom = MediaQuery.paddingOf(context).bottom;
    return ESplitPanes(
      kind: ESplitPanesKind.columns,
      breakpoint: EWidthClass.wide.minPhoneWidth * ELayout.typeScale,
      initialSizedWidth: _assumptionsPaneWidth * ELayout.typeScale,
      maxSizedWidth: _assumptionsPaneMaxWidth * ELayout.typeScale,
      columnPadding: ELayout.pagePadding.copyWith(bottom: coveredBottom),
      left: _results(context, retirement),
      right: DockedAtScrollBottom(
        coveredBottom: coveredBottom,
        sideOutset: ELayout.pagePadding.left,
        content: RetirementAssumptionsCard(retirement: retirement),
        dock: ScenarioBar(
          retirement: retirement,
          sidePadding: ELayout.pagePadding.left,
        ),
      ),
    );
  }

  static const _assumptionsPaneWidth = 520.0;
  static const _assumptionsPaneMaxWidth = 720.0;

  /// The chart, then where things stand today.
  Widget _results(BuildContext context, Retirement retirement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ELayout.spaceLg,
      children: [
        if (retirement.years.isNotEmpty) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: PreviewSpendingChangeButton(),
          ),
          PlanChartCard(retirement: retirement),
        ],
        RetirementStartingPointCard(retirement: retirement),
        const IncomeAllocation(),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const HistoricalChartsScreen()),
            ),
            child: const Text('Net worth and other charts'),
          ),
        ),
        const SizedBox.shrink(),
      ],
    );
  }
}
