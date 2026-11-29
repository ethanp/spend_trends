import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/theme/finance_colors.dart';

/// What the retirement reads from live data: the last 365 days, the home,
/// and each tax bucket's total. The accounts behind a bucket are on Banks.
class const RetirementStartingPointCard({required final Retirement retirement})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final start = retirement.start;
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ECardHeader(title: 'Starting point (live)'),
          ELayout.vSpace.sm,
          ELabelValueTable(
            rows: [
              _figure('Take-home, last 365 days', start.takeHomeAnnual),
              _figure(
                'Non-housing spending, last 365 days',
                start.nonHousingSpendingAnnual,
              ),
              _figure(
                '401(k) payroll contributions, last 365 days',
                start.payrollContributionsAnnual,
              ),
              _figure('Mortgage balance', start.mortgageBalance),
              _figure('Home value', start.homeValue),
              ..._lifeEventsApplyingToday(),
              ELayout.vSpace.md,
              for (final treatment in AccountTaxTreatment.values)
                if (treatment != AccountTaxTreatment.excluded)
                  ..._taxBucket(treatment),
            ],
          ),
          ELayout.vSpace.sm,
          Text(
            'Each account’s balance and tax type are on Banks.',
            style: EText.caption,
          ),
        ],
      ),
    );
  }

  /// The job and home life events in effect today, which replace live
  /// take-home and set housing costs.
  List<Widget> _lifeEventsApplyingToday() {
    final Job? job = retirement.lifePlan.jobOn(retirement.start.today);
    final HomeOwnership? home = retirement.lifePlan.homeOn(
      retirement.start.today,
    );
    return [
      if (job != null)
        _figure('Take-home at ${job.title}', job.takeHomeAnnual.toDouble()),
      if (home != null)
        _figure(
          'Carrying costs / year at ${home.title}',
          home.carryingCostAnnual(retirement.start.homeValue),
        ),
    ];
  }

  /// The bucket total; for Roth and taxable, how much of it has a
  /// recorded tax basis.
  List<Widget> _taxBucket(AccountTaxTreatment treatment) {
    return [
      _figure(
        treatment.label,
        retirement.start.balanceFor(treatment),
        color: treatment.color,
        bold: true,
      ),
      if (treatment == AccountTaxTreatment.taxable ||
          treatment == AccountTaxTreatment.roth)
        _figure(
          '${treatment == AccountTaxTreatment.roth ? 'Contributions' : 'Cost'}'
          ' recorded · '
          '${formatCentsWholeDollars((retirement.start.balanceWithoutTaxBasisFor(treatment) * 100).round())}'
          ' unknown',
          retirement.start.taxBasisByTreatment[treatment] ?? 0,
          indent: true,
        ),
    ];
  }

  Widget _figure(
    String label,
    double dollars, {
    Color? color,
    bool bold = false,
    bool indent = false,
  }) {
    final weight = bold ? FontWeight.w700 : null;
    return Padding(
      padding: EdgeInsets.only(
        left: indent ? ELayout.spaceMd : 0,
        top: 2,
        bottom: 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: EText.caption.copyWith(color: color, fontWeight: weight),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ELayout.hSpace.md,
          Text(
            formatCentsWholeDollars((dollars * 100).round()),
            style: EText.caption.copyWith(
              color: EColors.textPrimary,
              fontWeight: weight,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
