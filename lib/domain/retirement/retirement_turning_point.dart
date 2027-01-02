import 'dart:math' as math;

import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/retirement.dart';

/// Something that changes where the money in a plan comes from. Each happens
/// at most once in a plan, so it also names the same moment after the plan is
/// edited.
enum PlanChange({final AccountTaxTreatment? emptiedSavings}) {
  today(),
  retirement(),
  taxableRunsOut(emptiedSavings: AccountTaxTreatment.taxable),
  traditionalRunsOut(emptiedSavings: AccountTaxTreatment.traditional),
  rothRunsOut(emptiedSavings: AccountTaxTreatment.roth),
  collegeRunsOut(emptiedSavings: AccountTaxTreatment.college),

  /// Liquid savings go below zero: the plan does not last.
  savingsRunOut(),
}

/// A year in the plan when one or more [changes] happen.
class RetirementTurningPoint._({
  required final Retirement _retirement,

  /// The simulated year; null for today, which comes before the first one.
  required final RetirementYear? projectedYear,

  /// In [PlanChange] order, never empty.
  required final List<PlanChange> changes,
}) {
  /// Today and every later year something changes, oldest first, with one
  /// point a year. Empty without simulated years.
  static List<RetirementTurningPoint> of(Retirement retirement) {
    if (retirement.years.isEmpty) return const [];
    final changesByYear = <RetirementYear?, List<PlanChange>>{};
    for (final change in PlanChange.values) {
      final RetirementYear? changeYear = switch (change) {
        PlanChange.today => null,
        PlanChange.retirement when retirement.canRetire =>
          retirement.plannedRetirementYear,
        PlanChange.retirement => null,
        PlanChange.savingsRunOut => retirement.firstShortfallYear,
        _ => _yearSavingsRunOut(retirement, change.emptiedSavings!),
      };
      if (changeYear == null && !_happensToday(change, retirement)) continue;
      changesByYear.putIfAbsent(changeYear, () => []).add(change);
    }
    return [
      for (final changeYear in [null, ...retirement.years])
        if (changesByYear[changeYear] case final changes?)
          RetirementTurningPoint._(
            retirement: retirement,
            projectedYear: changeYear,
            changes: changes,
          ),
    ];
  }

  /// A plan that retires at an age already reached retires today. One that
  /// never lasts has no retirement to show.
  static bool _happensToday(PlanChange change, Retirement retirement) =>
      switch (change) {
        PlanChange.today => true,
        PlanChange.retirement =>
          retirement.canRetire &&
              retirement.assumptions.retirementAge < retirement.years.first.age,
        _ => false,
      };

  /// Less than this is as good as empty on a chart of millions.
  static const _emptyBelow = 1000.0;

  /// Savings that never held this much since they were last empty do not count
  /// as running out: a year's surplus comes and goes.
  static const _worthNotingFrom = 10000.0;

  /// The year [treatment] savings emptied after holding the most, since a
  /// house or a required distribution can empty or refill them more than once.
  /// Ignores years after liquid savings are gone, when everything is debt.
  static RetirementYear? _yearSavingsRunOut(
    Retirement retirement,
    AccountTaxTreatment treatment,
  ) {
    RetirementYear? emptiedYear;
    var mostHeldBeforeEmptied = _worthNotingFrom;
    double mostHeld = retirement.start.balanceFor(treatment);
    for (final year in retirement.years) {
      final double balance = year.balanceFor(treatment);
      if (balance >= _emptyBelow) {
        mostHeld = math.max(mostHeld, balance);
      } else {
        if (mostHeld >= mostHeldBeforeEmptied) {
          emptiedYear = year;
          mostHeldBeforeEmptied = mostHeld;
        }
        mostHeld = 0;
      }
      if (year.liquid < 0) break;
    }
    return emptiedYear;
  }

  int get age => projectedYear?.age ?? _retirement.currentAge!;

  int get year => projectedYear?.year ?? _retirement.start.today.year;

  String get title {
    if (changes.contains(PlanChange.savingsRunOut)) return 'Savings run out';
    final List<String> emptied = [
      for (final change in changes)
        if (change.emptiedSavings case final treatment?)
          treatment == AccountTaxTreatment.college ? '529' : treatment.label,
    ];
    return [
      if (changes.contains(PlanChange.retirement))
        'Retire'
      else if (changes.contains(PlanChange.today))
        'Today',
      if (emptied.isNotEmpty) '${_joinedWithAnd(emptied)} savings run out',
    ].join(' · ');
  }

  static String _joinedWithAnd(List<String> names) => names.length == 1
      ? names.single
      : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

  /// What pays for life from here, or how short the money falls.
  String get whatPaysNext {
    final RetirementYear? projected = projectedYear;
    if (projected != null && projected.liquid < 0) {
      return '${formatCentsWholeDollars((-projected.liquid * 100).round())} '
          'short that year';
    }
    if (changes.every((change) => change == PlanChange.collegeRunsOut)) {
      return _retirement.years.any(
            (later) =>
                later.year > year &&
                _retirement.lifePlanWithPlannedResidences.collegeCostsIn(
                      later.year,
                    ) >
                    0,
          )
          ? 'Other savings pay for college next'
          : 'No college costs after this';
    }
    final RetirementYear? nextYear = _retirement.years
        .where((later) => later.year > year)
        .firstOrNull;
    if (nextYear == null) return 'The plan ends here';
    final AccountTaxTreatment? source = nextYear.spentFromSavings.mainSource;
    if (source == null) return 'Income covers the next year';
    return 'Living on ${source.label} next';
  }
}
