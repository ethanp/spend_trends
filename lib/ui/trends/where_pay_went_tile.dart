import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:finances/ui/widgets/help_tooltip.dart';

/// Where pay went over 2y · 1y · 6mo, one donut per window, sliced by the
/// three areas, excluded spending, and what was saved. A window that drew
/// cash down has no savings slice; the Savings tile says by how much. Null
/// [consciousSpendingNumbers] (still computing) shows empty rings, so the
/// tile keeps its shape. The area tiles' colored headings name the slices.
class const WherePayWentTile({
  required final ConsciousSpendingNumbers? consciousSpendingNumbers,
}) extends StatelessWidget {
  static const _maxDonutDiameter = 112.0;

  @override
  Widget build(BuildContext context) {
    final EWidthTypeScale typeScale = EWidthScaledType.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceSm,
      children: [
        Row(
          spacing: ELayout.spaceXs,
          children: [
            Text(
              'Monthly pay',
              style: typeScale.apply(
                EText.body.medium.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const HelpTooltip(
              message:
                  'How each paycheck was split, over the last 2 years, 1 year '
                  'and 6 months, so a drift shows as rings that differ.\n\n'
                  'Pay is take-home plus payroll contributions. Ring colors '
                  'match the card headings. A ring with no savings slice drew '
                  'cash down.',
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: ELayout.spaceSm,
          children: ConsciousSpendingWindow.values.mapL(
            (window) => Expanded(
              child: _windowDonut(
                typeScale,
                window,
                consciousSpendingNumbers?.totalsFor(window),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The ring with its window inside, average pay beneath.
  Widget _windowDonut(
    EWidthTypeScale typeScale,
    ConsciousSpendingWindow window,
    ConsciousSpendingWindowTotals? totals,
  ) {
    final TextStyle labelStyle = typeScale.apply(
      EText.caption.inChartFont.copyWith(color: EColors.textMuted),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceXs,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: typeScale.length(_maxDonutDiameter * ELayout.typeScale),
          ),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              alignment: Alignment.center,
              children: [
                EDonut(
                  slices: _slices(totals),
                  thickness: typeScale.length(11 * ELayout.typeScale),
                  gapRadians: 0.05,
                ),
                Text(
                  window.label,
                  style: typeScale.apply(
                    EText.body.medium.inChartFont.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: _payCaption(totals, labelStyle: labelStyle),
        ),
      ],
    );
  }

  /// Average pay per month over the window.
  Widget _payCaption(
    ConsciousSpendingWindowTotals? totals, {
    required TextStyle labelStyle,
  }) {
    final String monthlyPay = totals == null
        ? '—'
        : formatCentsWholeDollars((totals.annualPayCents / 12).round());
    return Text(
      '$monthlyPay/mo pay',
      style: labelStyle.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  /// Same order as the tiles beside it.
  List<EDonutSlice> _slices(ConsciousSpendingWindowTotals? totals) {
    if (totals == null) {
      return const [EDonutSlice(value: 1, color: EColors.surfaceRaised)];
    }
    return [
      for (final area in ConsciousSpendingArea.values)
        EDonutSlice(
          value: totals.centsByArea[area]!.toDouble(),
          color: area.color,
        ),
      EDonutSlice(
        value: totals.unclassifiedCents.toDouble(),
        color: EColors.textMuted,
      ),
      EDonutSlice(
        value: totals.excludedFromLifestyleCents.toDouble(),
        color: FinanceColors.excludedFromLifestyleCosts,
      ),
      if (totals.savingsCents > 0)
        EDonutSlice(
          value: totals.savingsCents.toDouble(),
          color: FinanceColors.savings,
        ),
    ].whereL((slice) => slice.value > 0);
  }
}
