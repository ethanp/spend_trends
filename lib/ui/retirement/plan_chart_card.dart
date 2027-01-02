import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:material_ui/material_ui.dart';

import 'retirement_chart_card.dart';
import 'roth_tax_by_age_card.dart';

enum _PlanChart({required final String label, required final IconData icon}) {
  accountTotals(label: 'Account totals', icon: Icons.show_chart),
  taxEachYear(label: 'Tax each year', icon: Icons.account_balance_outlined),
}

/// Plan's main chart: what the accounts grow to, or the tax paid at each age
/// with and without moving traditional money to Roth.
class const PlanChartCard({super.key, required final Retirement retirement})
    extends StatefulWidget {
  @override
  State<PlanChartCard> createState() => _PlanChartCardState();
}

class _PlanChartCardState() extends State<PlanChartCard> {
  _PlanChart _shown = _PlanChart.accountTotals;

  @override
  Widget build(BuildContext context) {
    final Widget chartPicker = ESegmentedControl(
      segments: [
        for (final chart in _PlanChart.values)
          ESegment(icon: chart.icon, label: chart.label),
      ],
      selectedIndex: _shown.index,
      onSelected: (index) => setState(() => _shown = _PlanChart.values[index]),
    );
    return switch (_shown) {
      _PlanChart.accountTotals => RetirementChartCard(
        retirement: widget.retirement,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ELayout.spaceSm,
          children: [
            chartPicker,
            Text('In today’s dollars', style: EText.caption),
          ],
        ),
      ),
      _PlanChart.taxEachYear => RothTaxByAgeCard(
        header: chartPicker,
        endAge: widget.retirement.assumptions.endAge,
      ),
    };
  }
}
