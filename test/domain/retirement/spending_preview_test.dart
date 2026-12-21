import 'dart:convert';

import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/residence_lifestyle.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/spending_preview.dart';
import 'package:flutter_test/flutter_test.dart';

import '../trends/dining_household.dart';

void main() {
  final assumptions = RetirementAssumptions(birthDate: DateTime(1990, 7));
  Retirement plan(DiningHousehold household, RetirementAssumptions settings) =>
      Retirement.fromLiveData(
        today: household.today,
        assumptions: settings,
        accounts: household.accounts,
        ownedAssets: [],
        transactions: household.transactions,
        categories: household.categories,
        lifeEvents: household.lifeEvents,
      );
  final Retirement baseline = plan(DiningHousehold.monthly, assumptions);

  for (final household in DiningHousehold.values) {
    test(
      '${household.name} dining is already in the last year and never counted twice',
      () {
        final Retirement saved = plan(household, assumptions);
        final preview = SpendingPreview.category(
          baseline: saved,
          category: household.comparison.categories.singleWhere(
            (change) => change.name == 'Dining',
          ),
        );
        expect(preview.annualChangeCents, 240000);
        expect(saved.baseNonHousingSpendingAnnual, 12000);
        expect(preview.recurring.years.first.spending, 12000);
        expect(preview.once.years.first.spending, 9600);
        expect(preview.recurring.years.first.housing, 26400);
        expect(preview.once.years.first.housing, 26400);
        expect(saved.assumptions.spendingOverrideAnnualDollars, isNull);
      },
    );
  }

  test('extra travel occurs once or each year after residence scaling', () {
    final Retirement saved = plan(
      DiningHousehold.trip,
      RetirementAssumptions(
        birthDate: DateTime(1990),
        spendingOverrideAnnualDollars: 30000,
        residences: const [
          PlannedRental(
            moveInYear: 2028,
            monthlyRent: 1800,
            lifestyle: ResidenceLifestyle(percent: 70),
          ),
        ],
      ),
    );
    final preview = SpendingPreview.extra(
      baseline: saved,
      label: 'Travel',
      annualChangeCents: 600000,
    );
    for (final Retirement choice in [preview.recurring, preview.once]) {
      expect(choice.years.first.year, 2027);
      expect(choice.years.first.spending, 36000);
      expect(choice.years.first.housing, 26400);
      expect(choice.years[1].housing, 21600);
    }
    expect(preview.recurring.years[1].spending, 27000);
    expect(preview.once.years[1].spending, 21000);
    expect(saved.years.first.spending, 30000);
    final restored = RetirementAssumptions.fromJson(
      jsonDecode(jsonEncode(preview.once.assumptions.toJson()))
          as Map<String, dynamic>,
    );
    expect(restored.spendingChanges.single.centsIn(2026), 0);
    expect(restored.spendingChanges.single.centsIn(2027), 600000);
    expect(restored.spendingChanges.single.centsIn(2028), 0);
    expect(restored.merged(saved.assumptions.toJson()), saved.assumptions);
  });

  test('a zero change preserves the savings path and the modeled age', () {
    final preview = SpendingPreview.extra(
      baseline: baseline,
      label: 'Travel',
      annualChangeCents: 0,
    );
    for (final choice in [preview.recurring, preview.once]) {
      expect(choice.earliestRetirementAge, baseline.earliestRetirementAge);
      expect(
        choice.years.map((year) => year.liquid),
        baseline.years.map((year) => year.liquid),
      );
    }
  });

  test('even the latest age has a shortfall under infeasible spending', () {
    final Retirement unaffordable = SpendingPreview.extra(
      baseline: baseline,
      label: 'Travel',
      annualChangeCents: 100000000,
    ).recurring;
    expect(unaffordable.earliestRetirementAge, isNull);
    expect(unaffordable.firstShortfallYear?.year, 2027);
    expect(TwoMoreWorkingYears.estimate(unaffordable), isNull);
  });

  test('working two years longer funds the estimate but not another dollar a month', () {
    final TwoMoreWorkingYears estimate = TwoMoreWorkingYears.estimate(
      baseline,
    )!;
    expect(estimate.retirementAge, baseline.earliestRetirementAge);
    expect(estimate.extraMonthlyLater, greaterThan(estimate.extraMonthlyNow));
    bool solvent(int extra) => plan(
      DiningHousehold.monthly,
      assumptions.merged({
        'spendingOverrideAnnualDollars': 12000 + extra * 12,
        'retirementAge': estimate.retirementAge + 2,
      }),
    ).years.every((year) => year.liquid >= 0);
    expect(solvent(estimate.extraMonthlyLater), isTrue);
    expect(solvent(estimate.extraMonthlyLater + 1), isFalse);
  });
}
