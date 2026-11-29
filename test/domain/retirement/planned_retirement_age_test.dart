import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/planned_retirement_age.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';

void main() {
  final start = RetirementStartingPoint(
    today: DateTime(2026, 10, 25),
    balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
    treatmentByAccountId: const {},
    homeValue: 560000,
    mortgageBalance: 0,
    takeHomeAnnual: 199000,
    nonHousingSpendingAnnual: 76500,
    payrollContributionsAnnual: 25000,
  );
  final assumptions = RetirementAssumptions(birthDate: DateTime(1990, 11, 22));

  RetirementAssumptions fitted(RetirementAssumptions tried) =>
      PlannedRetirementAge(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: tried,
      ).fittedAssumptions;

  test('the planned age is the earliest retirement age that lasts', () {
    expect(
      fitted(assumptions).retirementAge,
      Retirement(
        start: start,
        lifePlan: LifePlan(const []),
        assumptions: assumptions,
      ).earliestRetirementAge,
    );
  });

  test('the planned age follows the other assumptions', () {
    final RetirementAssumptions poorerMarkets = fitted(
      assumptions.merged({'realReturnPercent': 3}),
    );

    expect(
      poorerMarkets.retirementAge,
      greaterThan(fitted(assumptions).retirementAge),
    );
  });

  group('starting the search at an age', () {
    final scenarios = {
      'lasts early': assumptions.merged({'realReturnPercent': 9}),
      'lasts late': assumptions.merged({'realReturnPercent': 3}),
      'never lasts': assumptions.merged({
        'spendingOverrideAnnualDollars': 5000000,
      }),
    };
    for (final scenario in scenarios.entries) {
      test('finds the same age as the plain search when ${scenario.key}', () {
        final int plainAge = fitted(scenario.value).retirementAge;

        for (final int firstAge in [20, 35, 40, plainAge, 55, 70, 90]) {
          expect(
            PlannedRetirementAge(
              start: start,
              lifePlan: LifePlan(const []),
              assumptions: scenario.value,
              ageToTryFirst: firstAge,
            ).fittedAssumptions.retirementAge,
            plainAge,
            reason: 'tried $firstAge first',
          );
        }
      });
    }
  });

  test('retirements that differ only in age share simulated years', () {
    final lifePlan = LifePlan(const []);
    final Retirement retiringAt45 = Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptions.merged({'retirementAge': 45}),
    );
    final Retirement retiringAt55 = Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptions.merged({'retirementAge': 55}),
    );
    final Retirement poorerMarkets = Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptions.merged({'realReturnPercent': 3}),
    );

    expect(
      identical(
        retiringAt45.yearsRetiringAt(50),
        retiringAt55.yearsRetiringAt(50),
      ),
      isTrue,
    );
    expect(
      identical(
        retiringAt45.yearsRetiringAt(50),
        poorerMarkets.yearsRetiringAt(50),
      ),
      isFalse,
    );
  });
}
