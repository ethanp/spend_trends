import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/projection/assumption_responder.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/projection_starting_point.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';

void main() {
  final start = ProjectionStartingPoint(
    today: DateTime(2026, 10, 25),
    balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
    treatmentByAccountId: const {},
    homeValue: 560000,
    mortgageBalance: 0,
    takeHomeAnnual: 199000,
    nonHousingSpendingAnnual: 76500,
    payrollContributionsAnnual: 25000,
  );
  final assumptions = ProjectionAssumptions(birthDate: DateTime(1990, 11, 22));

  bool staysSolvent(ProjectionAssumptions tried) => RetirementProjection(
    start: start,
    lifePlan: LifePlan(const []),
    assumptions: tried,
  ).years.every((year) => year.liquid >= 0);

  ProjectionAssumptions respondedWith(ProjectionAssumptions tried) =>
      AssumptionResponder(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: tried,
      ).solved;

  test('the responder retirement age is the earliest one that lasts', () {
    final ProjectionAssumptions responded = respondedWith(assumptions);

    expect(
      responded.retirementAge,
      RetirementProjection(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: assumptions,
      ).earliestRetirementAge,
    );
  });

  test('responding spending is the most that still lasts', () {
    final ProjectionAssumptions responded = respondedWith(
      assumptions.merged({
        'responder': 'spendingOverrideAnnualDollars',
        'retirementAge': 37,
        'realReturnPercent': 3,
      }),
    );
    final int spending = responded.spendingOverrideAnnualDollars!;

    expect(staysSolvent(responded), isTrue);
    expect(
      staysSolvent(
        responded.merged({'spendingOverrideAnnualDollars': spending + 1000}),
      ),
      isFalse,
    );
  });

  test('the responder follows the other assumptions', () {
    final ProjectionAssumptions base = respondedWith(assumptions);
    final ProjectionAssumptions poorerMarkets = respondedWith(
      assumptions.merged({'realReturnPercent': 3}),
    );

    expect(poorerMarkets.retirementAge, greaterThan(base.retirementAge));
  });
}
