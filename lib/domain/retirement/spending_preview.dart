import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/trends/spending_comparison.dart';

import 'planned_retirement_age.dart';
import 'retirement.dart';
import 'retirement_assumptions.dart';

/// Two independent changes to the same saved plan, starting in its first
/// full calendar year. A category comparison replaces spending already
/// embedded in the live base. An extra expense adds to it.
class SpendingPreview._({
  required final Retirement baseline,
  required final String label,
  required final int annualChangeCents,
  final CategoryChange? category,
}) {
  factory extra({
    required Retirement baseline,
    required String label,
    required int annualChangeCents,
  }) => SpendingPreview._(
    baseline: baseline,
    label: label,
    annualChangeCents: annualChangeCents,
  );

  static String? unavailableReason(CategoryChange category) {
    if (SpecialCategory.isHousingId(category.categoryId)) {
      return 'Housing comes from homes, rentals and mortgages in Plan.';
    }
    if (category.annualChangeCents == null) {
      return 'Coverage is insufficient to compare these spending rates.';
    }
    return null;
  }

  factory category({
    required Retirement baseline,
    required CategoryChange category,
  }) {
    final String? reason = unavailableReason(category);
    if (reason != null) throw ArgumentError(reason);
    return SpendingPreview._(
      baseline: baseline,
      label: category.name,
      annualChangeCents: category.annualChangeCents!,
      category: category,
    );
  }

  late final Retirement recurring = _option(recurring: true);
  late final Retirement once = _option(recurring: false);

  Retirement _option({required bool recurring}) {
    final RetirementAssumptions assumptions;
    if (category case final CategoryChange observed) {
      // The one-time cost already occurred. Keep every other category at
      // its live amount. Freeze the resulting annual base when saved.
      final int live = (baseline.start.nonHousingSpendingAnnual * 100).round();
      final int embedded =
          baseline.start.nonHousingCentsByCategoryId[observed.categoryId] ?? 0;
      final int rate =
          (recurring ? observed.later : observed.earlier).annualLifestyleCents;
      assumptions = baseline.assumptions.merged({
        'spendingOverrideAnnualDollars': (live - embedded + rate) / 100,
      });
    } else {
      assumptions = baseline.assumptions.withSpendingChange(
        PlannedSpending(
          label: label,
          firstYear: baseline.start.today.year + 1,
          annualCents: annualChangeCents,
          recurring: recurring,
        ),
      );
    }
    if (identical(assumptions, baseline.assumptions)) return baseline;
    return Retirement(
      start: baseline.start,
      lifePlan: baseline.lifePlan,
      assumptions: PlannedRetirementAge(
        start: baseline.start,
        lifePlan: baseline.lifePlan,
        assumptions: assumptions,
      ).fittedAssumptions,
    );
  }
}

/// Whole dollars per month above the existing budget, from the next full year.
/// Compares the two limits to isolate the effect of working longer from
/// money that was already available at the earlier retirement age.
class const TwoMoreWorkingYears({
  required final int retirementAge,
  required final int extraMonthlyNow,
  required final int extraMonthlyLater,
}) {
  static TwoMoreWorkingYears? estimate(Retirement baseline) {
    final int? age = baseline.earliestRetirementAge;
    if (age == null || age + 2 >= baseline.assumptions.endAge) return null;
    int? extraAt(int retirementAge) => baseline.maximumSolventDollars(
      retirementAge: retirementAge,
      assumptionsForDollars: (monthly) =>
          baseline.assumptions.withSpendingChange(
            PlannedSpending(
              label: 'Extra spending',
              firstYear: baseline.start.today.year + 1,
              annualCents: monthly * 1200,
              recurring: true,
            ),
          ),
    );
    final int? now = extraAt(age);
    final int? later = extraAt(age + 2);
    if (now == null || later == null) return null;
    return TwoMoreWorkingYears(
      retirementAge: age,
      extraMonthlyNow: now,
      extraMonthlyLater: later,
    );
  }
}
