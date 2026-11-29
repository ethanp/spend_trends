import 'dart:math' as math;

import 'package:ethan_utils/ethan_utils.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/domain/taxes/federal_income_tax.dart';
import 'package:spend_trends/domain/taxes/filing_status.dart';

/// Each Roth conversion choice run on the same start, life plan, and
/// assumptions, so only the drawdown differs.
class RothConversionComparison(final Retirement retirement) {
  /// Filling higher brackets than this converts at rates retirement never
  /// pays.
  static const _highestBracketCompared = 24;

  /// Heirs empty an inherited traditional account within ten years.
  static const _inheritedDistributionYears = 10;

  late final List<RothConversionOutcome> outcomes = [
    null,
    for (final int ratePercent
        in retirement.assumptions.filingStatus.fillableBracketPercents)
      if (ratePercent <= _highestBracketCompared) ratePercent,
  ].mapL(_outcomeFilling);

  /// The choice that lets you retire earliest, ties going to the most left
  /// to heirs. A choice that never reaches retirement loses to any that does.
  RothConversionOutcome get bestForFire => outcomes.reduce(
    (best, challenger) =>
        challenger.isBetterForFireThan(best) ? challenger : best,
  );

  /// Everything the Roth card shows, as one value that can cross isolates.
  RothConversionResults get results =>
      RothConversionResults(outcomes: outcomes, bestForFire: bestForFire);

  RothConversionOutcome _outcomeFilling(int? bracketPercent) {
    final Retirement filled =
        bracketPercent == retirement.assumptions.rothConversionBracketPercent
        ? retirement
        : Retirement(
            start: retirement.start,
            lifePlan: retirement.lifePlan,
            assumptions: retirement.assumptions.merged({
              'rothConversionBracketPercent': bracketPercent,
            }),
          );
    final RetirementYear? lastYear = filled.years.lastOrNull;
    return RothConversionOutcome(
      bracketPercent: bracketPercent,
      lifetimeTaxesPresentValue: _presentValueOfTaxes(filled.years),
      leftToHeirs: lastYear == null ? 0 : _afterHeirsTax(lastYear),
      earliestRetirementAge: filled.earliestRetirementAge,
    );
  }

  /// Each year's tax discounted at the real return: tax paid early also
  /// costs what it would have grown to, so this ranks the same way as
  /// [RothConversionOutcome.leftToHeirs].
  double _presentValueOfTaxes(List<RetirementYear> years) {
    final double growthFactor =
        1 + retirement.assumptions.realReturnPercent / 100;
    var presentValue = 0.0;
    for (var yearIndex = 0; yearIndex < years.length; yearIndex++) {
      presentValue +=
          years[yearIndex].taxes / math.pow(growthFactor, yearIndex + 1);
    }
    return presentValue;
  }

  /// Taxable gets a stepped-up basis and Roth passes tax-free; traditional
  /// is taxed as a single heir with no other income draws it evenly.
  double _afterHeirsTax(RetirementYear lastYear) {
    if (lastYear.liquid <= 0) return lastYear.liquid;
    const heirsTax = FederalIncomeTax(filingStatus: FilingStatus.single);
    final double yearlyDraw =
        lastYear.traditional / _inheritedDistributionYears;
    return lastYear.liquid -
        _inheritedDistributionYears *
            heirsTax.billFor(YearIncome(ordinaryIncome: yearlyDraw)).total;
  }
}

/// A comparison's outcomes and which of them [bestForFire] names, sent
/// together so the best one is still one of the outcomes after a copy
/// between isolates.
class const RothConversionResults({
  required final List<RothConversionOutcome> outcomes,
  required final RothConversionOutcome bestForFire,
});

/// What one conversion choice leads to, today's dollars.
class const RothConversionOutcome({
  /// Null: no conversions.
  required final int? bracketPercent,

  /// Federal tax and penalties over every simulated year, discounted to
  /// today at the real return.
  required final double lifetimeTaxesPresentValue,

  /// Liquid savings at the end age after the tax heirs would pay.
  required final double leftToHeirs,
  required final int? earliestRetirementAge,
}) {
  bool isBetterForFireThan(RothConversionOutcome other) {
    final int? age = earliestRetirementAge;
    final int? otherAge = other.earliestRetirementAge;
    if (age == null || otherAge == null) return age != null && otherAge == null;
    if (age != otherAge) return age < otherAge;
    return leftToHeirs > other.leftToHeirs;
  }

  String get label => bracketPercent == null ? 'None' : 'Fill $bracketPercent%';
}
