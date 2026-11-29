import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/app_identity.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/retirement_assumptions_card.dart';
import 'package:spend_trends/ui/retirement/retirement_chart_card.dart';
import 'package:spend_trends/ui/retirement/retirement_scenarios_card.dart';
import 'package:spend_trends/ui/retirement/retirement_starting_point_card.dart';
import 'package:spend_trends/ui/retirement/fire_outlook_card.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';
import 'package:spend_trends/ui/retirement/roth_conversion_card.dart';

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
        eyebrow: AppIdentity.displayName,
        title: 'Retirement',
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
            screenName: 'Retirement',
            error: error,
            stackTrace: stackTrace,
          ),
          data: (retirement) => _retirementBody(context, retirement),
        ),
      ),
    );
  }

  /// Results beside the assumptions that drive them, so dragging a slider
  /// moves the chart in view; stacked when the window is narrow.
  Widget _retirementBody(BuildContext context, Retirement retirement) {
    return ESplitPanes(
      kind: ESplitPanesKind.columns,
      breakpoint: EWidthClass.wide.minPhoneWidth * ELayout.typeScale,
      initialSizedWidth: _assumptionsPaneWidth * ELayout.typeScale,
      maxSizedWidth: _assumptionsPaneMaxWidth * ELayout.typeScale,
      columnPadding: ELayout.pagePadding.plusBottomInset(context),
      left: _results(retirement),
      right: RetirementAssumptionsCard(retirement: retirement),
    );
  }

  static const _assumptionsPaneWidth = 520.0;
  static const _assumptionsPaneMaxWidth = 720.0;

  /// The chart, then Roth conversions beside the starting point when there
  /// is room.
  Widget _results(Retirement retirement) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ELayout.spaceLg,
      children: [
        if (retirement.currentAge != null)
          RetirementChartCard(retirement: retirement),
        EBalancedRowsTileGrid(
          minTileWidth: 400,
          tiles: [
            if (retirement.currentAge != null)
              RothConversionCard(retirement: retirement),
            RetirementStartingPointCard(retirement: retirement),
          ],
        ),
        RetirementScenariosCard(retirement: retirement),
      ],
    );
  }
}
