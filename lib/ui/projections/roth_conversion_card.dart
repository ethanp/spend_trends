import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/domain/projection/roth_conversion_comparison.dart';
import 'package:spend_trends/use_cases/projection/projection_assumptions_editor.dart';

/// Each Roth conversion choice on the same plan: lifetime tax, what heirs
/// keep at the end age, and the earliest retirement age. Choosing a row
/// saves it.
/// The selected row is shaded blue when it is the best one and red when not;
/// "best" marks the earliest retirement.
class const RothConversionCard({required final RetirementProjection projection})
    extends ConsumerWidget {
  static const _choiceWidth = 88.0;
  static const _figureWidth = 104.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparison = RothConversionComparison(projection);
    final List<RothConversionOutcome> outcomes = comparison.outcomes;
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ECardHeader(
            title: 'Roth conversions',
            blurb:
                'Each retired year, traditional money fills ordinary income '
                'to the top of the bracket; what spending does not use '
                'converts to Roth (before 59½, all of it). Heirs pay tax on '
                'traditional over ten years; taxable and Roth pass free. '
                'Lifetime tax is discounted at the real return, since tax '
                'paid early also costs its growth. Today’s dollars.',
          ),
          ELayout.vSpace.sm,
          _outcomeTable(ref, outcomes, comparison.bestForFire),
        ],
      ),
    );
  }

  /// As wide as its columns, so figures sit beside their choice however wide
  /// the card is; the chosen row's highlight spans just the table.
  Widget _outcomeTable(
    WidgetRef ref,
    List<RothConversionOutcome> outcomes,
    RothConversionOutcome bestForFire,
  ) {
    return EReadableMeasure(
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _headerRow(),
            for (final outcome in outcomes)
              _outcomeRow(ref, outcome, bestForFire),
          ],
        ),
      ),
    );
  }

  Widget _headerRow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceXs),
    child: _columns(
      choice: 'Convert',
      lifetimeTaxes: 'Lifetime tax (PV)',
      leftToHeirs: 'Heirs keep at ${projection.assumptions.endAge}',
      earliestAge: 'Earliest',
      style: EText.caption.copyWith(color: EColors.textMuted),
    ),
  );

  Widget _outcomeRow(
    WidgetRef ref,
    RothConversionOutcome outcome,
    RothConversionOutcome bestForFire,
  ) {
    final bool isChosen =
        outcome.bracketPercent ==
        projection.assumptions.rothConversionBracketPercent;
    return InkWell(
      onTap: isChosen
          ? null
          : () => ref.read(projectionAssumptionsEditorProvider).apply({
              'rothConversionBracketPercent': outcome.bracketPercent,
            }),
      child: Container(
        decoration: isChosen
            ? BoxDecoration(
                color: outcome == bestForFire
                    ? EColors.accentSoft
                    : EColors.dangerSoft,
                borderRadius: ELayout.borderRadiusSm,
              )
            : null,
        padding: const EdgeInsets.symmetric(
          horizontal: ELayout.spaceXs,
          vertical: 3,
        ),
        child: _columns(
          isBestForFire: outcome == bestForFire,
          choice: outcome.label,
          lifetimeTaxes: formatCentsWholeDollars(
            (outcome.lifetimeTaxesPresentValue * 100).round(),
          ),
          leftToHeirs: formatCentsWholeDollars(
            (outcome.leftToHeirs * 100).round(),
          ),
          earliestAge: '${outcome.earliestRetirementAge ?? '—'}',
          style: EText.caption.copyWith(
            color: EColors.textPrimary,
            fontWeight: isChosen ? FontWeight.w700 : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _columns({
    required String choice,
    required String lifetimeTaxes,
    required String leftToHeirs,
    required String earliestAge,
    bool isBestForFire = false,
    required TextStyle style,
  }) {
    // Full width when there is room; shares what is left on a phone.
    Widget figure(String text, {bool isBestForFire = false}) => Flexible(
      child: SizedBox(
        width: _figureWidth,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (isBestForFire) _bestForFirePill(),
            if (isBestForFire) ELayout.hSpace.sm,
            Flexible(
              child: Text(text, textAlign: TextAlign.right, style: style),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        SizedBox(
          width: _choiceWidth,
          child: Text(choice, style: style),
        ),
        figure(lifetimeTaxes),
        figure(leftToHeirs),
        figure(earliestAge, isBestForFire: isBestForFire),
      ],
    );
  }

  /// Marks the choice that retires earliest, in the gap left of its age.
  Widget _bestForFirePill() => DecoratedBox(
    decoration: const BoxDecoration(
      color: EColors.successSoft,
      borderRadius: ELayout.borderRadiusSm,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        'best',
        style: EText.caption.copyWith(
          color: EColors.success,
          fontSize: 11,
          fontWeight: FontWeight.w300,
        ),
      ),
    ),
  );
}
