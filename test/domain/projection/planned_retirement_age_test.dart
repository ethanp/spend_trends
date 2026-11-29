import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/planned_retirement_age.dart';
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

  ProjectionAssumptions fitted(ProjectionAssumptions tried) =>
      PlannedRetirementAge(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: tried,
      ).fittedAssumptions;

  test('the planned age is the earliest retirement age that lasts', () {
    expect(
      fitted(assumptions).retirementAge,
      RetirementProjection(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: assumptions,
      ).earliestRetirementAge,
    );
  });

  test('the planned age follows the other assumptions', () {
    final ProjectionAssumptions poorerMarkets = fitted(
      assumptions.merged({'realReturnPercent': 3}),
    );

    expect(
      poorerMarkets.retirementAge,
      greaterThan(fitted(assumptions).retirementAge),
    );
  });
}
