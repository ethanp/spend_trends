import 'dart:math' as math;

import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/taxes/federal_income_tax.dart';
import 'package:finances/domain/taxes/filing_status.dart';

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

  /// Leaving traditional money alone against the best way of moving it, as one
  /// value that can cross isolates.
  RothTradeoff get tradeoff => RothTradeoff(
    leaving: outcomes.first,
    // Ties keep the lower bracket: filling past the point where conversions
    // stop anyway changes nothing.
    moving: outcomes
        .skip(1)
        .reduce(
          (best, challenger) =>
              challenger.isBetterForFireThan(best) ? challenger : best,
        ),
    planned: outcomes.firstWhere(
      (outcome) =>
          outcome.bracketPercent ==
          retirement.assumptions.rothConversionBracketPercent,
      orElse: () =>
          _outcomeFilling(retirement.assumptions.rothConversionBracketPercent),
    ),
  );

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
      taxesByAge: {for (final year in filled.years) year.age: year.taxes},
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

/// Whether to move traditional money to Roth while retired: pay the tax early,
/// or leave it and pay later.
class const RothTradeoff({
  required final RothConversionOutcome leaving,

  /// The best of the conversion brackets.
  required final RothConversionOutcome moving,

  /// What the plan does now; can be a bracket other than [moving]'s.
  required final RothConversionOutcome planned,
}) {
  /// Heirs' figures closer than this read the same once rounded.
  static const _tooCloseToCallDollars = 1000;

  bool get isMovingBetter => moving.isBetterForFireThan(leaving);

  RothConversionOutcome get better => isMovingBetter ? moving : leaving;

  /// True too when the plan's bracket differs but comes out no worse, as
  /// brackets above the one where conversions stop do.
  bool get planFollowsBetter => !better.isBetterForFireThan(planned);

  /// No year has traditional money that could be moved.
  bool get movesNothing => leaving.taxesByAge.entries.every(
    (taxAtAge) => (taxAtAge.value - moving.taxesByAge[taxAtAge.key]!).abs() < 1,
  );

  double get heirsGainFromMoving => moving.leftToHeirs - leaving.leftToHeirs;

  bool get heirsKeepAboutTheSame =>
      heirsGainFromMoving.abs() < _tooCloseToCallDollars;

  /// The age from which moving never costs more tax in a year again; null when
  /// it costs more in the last year, or never costs less.
  int? get paysLessFromAge {
    int? fromAge;
    for (final int age in leaving.taxesByAge.keys) {
      final double saved = leaving.taxesByAge[age]! - moving.taxesByAge[age]!;
      if (saved < -1) fromAge = null;
      if (saved > 1) fromAge ??= age;
    }
    return fromAge;
  }

  bool get hasYearsWithCreditAboveTax => [
    ...leaving.taxesByAge.values,
    ...moving.taxesByAge.values,
  ].any((taxes) => taxes < 0);
}

/// What one conversion choice leads to, today's dollars.
class const RothConversionOutcome({
  /// Null: no conversions.
  required final int? bracketPercent,

  /// Each simulated year's federal tax and penalties less the premium tax
  /// credit, in age order; negative when the credit is larger.
  required final Map<int, double> taxesByAge,

  /// Federal tax and penalties over every simulated year, discounted to
  /// today at the real return.
  required final double lifetimeTaxesPresentValue,

  /// Liquid savings at the end age after the tax heirs would pay.
  required final double leftToHeirs,
  required final int? earliestRetirementAge,
}) {
  /// Retires earlier or, at the same age, leaves heirs more.
  bool isBetterForFireThan(RothConversionOutcome other) {
    final int? age = earliestRetirementAge;
    final int? otherAge = other.earliestRetirementAge;
    if (age == null || otherAge == null) return age != null && otherAge == null;
    if (age != otherAge) return age < otherAge;
    return leftToHeirs > other.leftToHeirs;
  }
}
