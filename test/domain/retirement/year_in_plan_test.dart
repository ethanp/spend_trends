import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/year_in_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../trends/dining_household.dart';

void main() {
  const household = DiningHousehold.monthly;

  Retirement retirementWith(RetirementAssumptions assumptions) =>
      Retirement.fromLiveData(
        today: household.today,
        assumptions: assumptions,
        accounts: household.accounts,
        ownedAssets: const [],
        transactions: household.transactions,
        categories: household.categories,
        lifeEvents: household.lifeEvents,
      );

  YearInPlan? yearFor(Retirement retirement) => YearInPlan.of(
    retirement,
    transactions: household.transactions,
    categories: household.categories,
    accounts: household.accounts,
  );

  test('nothing to say without a birth date', () {
    expect(yearFor(retirementWith(const RetirementAssumptions())), isNull);
  });

  test('the room and the cut sit on either side of the FIRE age', () {
    final Retirement retirement = retirementWith(
      RetirementAssumptions(birthDate: DateTime(1990, 1, 1)),
    );
    final YearInPlan year = yearFor(retirement)!;
    final int spending = retirement.baseNonHousingSpendingAnnual.round();

    int? fireAgeSpending(int dollars) => retirementWith(
      retirement.assumptions.merged({'spendingOverrideAnnualDollars': dollars}),
    ).earliestRetirementAge;

    expect(year.fireAge, retirement.earliestRetirementAge);
    final int most = spending + year.spendingRoomDollars!;
    expect(fireAgeSpending(most), lessThanOrEqualTo(year.fireAge!));
    expect(fireAgeSpending(most + 1), greaterThan(year.fireAge!));
    final int enoughForSooner = spending - year.cutForAYearSoonerDollars!;
    expect(fireAgeSpending(enoughForSooner), year.fireAge! - 1);
    expect(fireAgeSpending(enoughForSooner + 1), year.fireAge);
  });

  test('two years of history give the age on the year before', () {
    final YearInPlan year = yearFor(
      retirementWith(RetirementAssumptions(birthDate: DateTime(1990, 1, 1))),
    )!;
    expect(year.fireAgeOnYearBefore, isNotNull);
    expect(year.fireAgeOnYearBefore, lessThanOrEqualTo(year.fireAge!));
  });
}
