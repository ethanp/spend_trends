import 'package:flutter_test/flutter_test.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';

void main() {
  Retirement retirementFor(RetirementAssumptions assumptions) => Retirement(
    lifePlan: LifePlan(const []),
    assumptions: assumptions,
    start: RetirementStartingPoint(
      today: DateTime(2026, 10, 25),
      balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
      treatmentByAccountId: const {},
      homeValue: 560000,
      mortgageBalance: 0,
      takeHomeAnnual: 199000,
      nonHousingSpendingAnnual: 76500,
      payrollContributionsAnnual: 25000,
    ),
  );

  final savedAssumptions = RetirementAssumptions(
    birthDate: DateTime(1990, 11, 22),
    realReturnPercent: 4.5,
    spendingOverrideAnnualDollars: 60000,
    rothConversionBracketPercent: 22,
  );

  test('saving snapshots the assumptions, FIRE age, and trimmed note', () {
    final retirement = retirementFor(savedAssumptions);
    final scenario = RetirementScenario.fromRetirement(
      id: 'scenario-1',
      note: '  frugal  ',
      retirement: retirement,
      savedOn: DateTime(2026, 11, 29),
    );

    expect(scenario.note, 'frugal');
    expect(scenario.fireAge, retirement.earliestRetirementAge);
    expect(scenario.assumptions, savedAssumptions);
  });

  test('a blank note is rejected', () {
    expect(
      () => RetirementScenario.fromRetirement(
        id: 'scenario-1',
        note: '   ',
        retirement: retirementFor(savedAssumptions),
        savedOn: DateTime(2026, 11, 29),
      ),
      throwsArgumentError,
    );
  });

  test('recalling restores every assumption, clearing keys saved as null', () {
    final scenario = RetirementScenario.fromRetirement(
      id: 'scenario-1',
      note: 'frugal',
      retirement: retirementFor(savedAssumptions),
      savedOn: DateTime(2026, 11, 29),
    );
    final changedSince = RetirementAssumptions(
      birthDate: DateTime(1985, 1, 1),
      realReturnPercent: 7,
      endAge: 90,
    );

    expect(
      changedSince.merged(scenario.assumptionsToRestore),
      savedAssumptions,
    );

    final scenarioWithoutOverride = RetirementScenario(
      id: 'scenario-2',
      note: 'no override',
      fireAge: null,
      assumptions: const RetirementAssumptions(),
      savedOn: DateTime(2026, 11, 29),
    );
    expect(
      savedAssumptions.merged(scenarioWithoutOverride.assumptionsToRestore),
      const RetirementAssumptions(),
    );
  });

  test('changes are counted by assumption, without the fitted age', () {
    final sameAmount = RetirementAssumptions.fromJson({
      ...savedAssumptions.toJson(),
      'spendingOverrideAnnualDollars': 60000.0,
      'retirementAge': 61,
    });
    expect(sameAmount.changesFrom(savedAssumptions), 0);
    expect(
      savedAssumptions
          .merged({'endAge': 90, 'spendingOverrideAnnualDollars': null})
          .changesFrom(savedAssumptions),
      2,
    );
  });

  test('settings keep the scenario in use, and read rows from before it', () {
    final settings = RetirementSettings(
      assumptions: savedAssumptions,
      scenarioInUseId: 'scenario-1',
    );
    expect(RetirementSettings.fromJson(settings.toJson()), settings);
    expect(
      RetirementSettings.fromJson(savedAssumptions.toJson()),
      RetirementSettings(assumptions: savedAssumptions),
    );
  });
}
