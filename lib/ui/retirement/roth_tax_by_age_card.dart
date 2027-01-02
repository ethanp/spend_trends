import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:finances/use_cases/retirement/retirement_assumptions_editor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'retirement_providers.dart';
import 'roth_tax_by_age_chart.dart';

/// Tax at every age if traditional money stays put or moves to Roth, and
/// which of the two comes out ahead.
class const RothTaxByAgeCard({
  super.key,

  /// What tops the card, above the chart.
  required final Widget header,
  required final int endAge,
}) extends ConsumerWidget {
  static const _chartHeight = 290.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<RothTradeoff> tradeoffAsync = ref.watch(
      rothTradeoffProvider,
    );
    final RothTradeoff? tradeoff = tradeoffAsync.value;
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceSm,
        children: [
          header,
          if (tradeoff != null)
            ..._comparison(ref, tradeoff)
          else
            SizedBox(
              height: _chartHeight,
              child: tradeoffAsync.hasError
                  ? ELoadErrorView(
                      screenName: 'Tax each year',
                      error: tradeoffAsync.error!,
                      stackTrace: tradeoffAsync.stackTrace,
                    )
                  : const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  List<Widget> _comparison(WidgetRef ref, RothTradeoff tradeoff) => [
    Text('Tax you pay at each age, if you…', style: EText.caption),
    Wrap(
      spacing: ELayout.spaceMd,
      children: [
        _lineName(AccountTaxTreatment.traditional, 'Leave it traditional'),
        _lineName(AccountTaxTreatment.roth, 'Move it to Roth'),
      ],
    ),
    SizedBox(
      height: _chartHeight,
      child: RothTaxByAgeChart(tradeoff: tradeoff),
    ),
    Text(_verdict(tradeoff), style: EText.body.medium.primary.semibold),
    Text(_reason(tradeoff), style: EText.caption),
    if (!tradeoff.planFollowsBetter) _followBetterButton(ref, tradeoff),
    EBulletList(
      bullets: [
        if (!tradeoff.movesNothing)
          'Moving it means: each retired year, as much as is taxed at '
              '${tradeoff.moving.bracketPercent}% or less, stopping before you '
              'would lose the health insurance credit.',
        if (tradeoff.hasYearsWithCreditAboveTax)
          'Below \$0, the health insurance credit is more than your tax.',
        tradeoff.planned.bracketPercent == null
            ? 'Your plan leaves it traditional.'
            : 'Your plan moves it, taxed at up to '
                  '${tradeoff.planned.bracketPercent}%.',
      ],
    ),
  ];

  Widget _lineName(AccountTaxTreatment treatment, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: ELayout.spaceXs,
    children: [
      Container(width: 14, height: 3, color: treatment.color),
      Text(label, style: EText.caption),
    ],
  );

  String _verdict(RothTradeoff tradeoff) {
    final int? movingAge = tradeoff.moving.earliestRetirementAge;
    final int? leavingAge = tradeoff.leaving.earliestRetirementAge;
    if (tradeoff.movesNothing) return 'Moving it changes nothing';
    if (movingAge == null) {
      return leavingAge == null
          ? 'Savings run out either way'
          : 'Moving it means savings run out';
    }
    if (leavingAge == null) return 'Moving it lets you retire at $movingAge';
    if (movingAge != leavingAge) {
      return 'Moving it retires you at $movingAge, not $leavingAge';
    }
    if (tradeoff.heirsKeepAboutTheSame) return 'It comes out about even';
    return 'Moving it ${tradeoff.isMovingBetter ? 'wins' : 'loses'} by '
        '${_dollars(tradeoff.heirsGainFromMoving.abs())}';
  }

  String _reason(RothTradeoff tradeoff) {
    final int? movingAge = tradeoff.moving.earliestRetirementAge;
    if (tradeoff.movesNothing) {
      return 'No retired year has traditional money to move.';
    }
    if (movingAge != tradeoff.leaving.earliestRetirementAge) {
      return 'That is the earliest age your savings last.';
    }
    if (movingAge == null) {
      return 'No retirement age lasts, whichever you choose.';
    }
    return '${_whyHeirsKeepMoreOrLess(tradeoff)}'
        'Your heirs would keep ${_dollars(tradeoff.moving.leftToHeirs)} '
        'instead of ${_dollars(tradeoff.leaving.leftToHeirs)}. '
        'You retire at $movingAge either way.';
  }

  /// Ends in a space; empty when there is no gap worth explaining.
  String _whyHeirsKeepMoreOrLess(RothTradeoff tradeoff) {
    if (tradeoff.heirsKeepAboutTheSame) return '';
    final bool costsMoreTax =
        tradeoff.moving.lifetimeTaxesPresentValue >
        tradeoff.leaving.lifetimeTaxesPresentValue;
    final int? paysLessFromAge = tradeoff.paysLessFromAge;
    if (tradeoff.isMovingBetter) {
      if (costsMoreTax) {
        return 'You pay more tax, but your heirs then owe less. ';
      }
      return paysLessFromAge == null
          ? 'It lowers your tax over your life. '
          : 'What you save from $paysLessFromAge is worth more than the tax '
                'you pay early, growth included. ';
    }
    if (!costsMoreTax) return '';
    return paysLessFromAge == null
        ? 'It adds more tax than it saves. '
        : 'You pay less from $paysLessFromAge, but the money spent on early '
              'tax would have grown to more by $endAge. ';
  }

  Widget _followBetterButton(WidgetRef ref, RothTradeoff tradeoff) => Align(
    alignment: Alignment.centerLeft,
    child: FilledButton(
      onPressed: () => ref.read(retirementAssumptionsEditorProvider).apply({
        'rothConversionBracketPercent': tradeoff.better.bracketPercent,
      }),
      child: Text(
        tradeoff.isMovingBetter
            ? 'Move it to Roth in my plan'
            : 'Leave it traditional in my plan',
      ),
    ),
  );

  String _dollars(double dollars) =>
      formatCentsWholeDollars((dollars * 100).round());
}
