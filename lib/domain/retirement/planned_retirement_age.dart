import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';

/// The planned retirement age is not set by hand: it is the earliest age at
/// which liquid savings never go negative before the plan's end age (the
/// same test as [Retirement.earliestRetirementAge]), so it moves
/// whenever another assumption does.
///
/// The search halves the range, assuming a later retirement never makes the
/// plan less solvent.
class PlannedRetirementAge({
  required final RetirementStartingPoint start,
  required final LifePlan lifePlan,
  required final RetirementAssumptions assumptions,
}) {
  /// [assumptions] with the retirement age fitted to the others. When no
  /// age in the slider's range lasts, the latest one; unchanged without a
  /// birth date, which every retirement needs.
  late final RetirementAssumptions fittedAssumptions = _fit();

  RetirementAssumptions _fit() {
    final DateTime? birthDate = assumptions.birthDate;
    if (birthDate == null) return assumptions;
    // An age before today's is already past.
    final int earliestAge = [
      start.today.year - birthDate.year,
      AssumptionSweepRange.retirementAge.min.round(),
    ].reduce((age, floor) => age > floor ? age : floor);
    final int latestAge = AssumptionSweepRange.retirementAge.max.round();

    bool lastsRetiringAt(int age) => Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptions.merged({'retirementAge': age}),
    ).years.every((year) => year.liquid >= 0);

    if (lastsRetiringAt(earliestAge)) return _retiringAt(earliestAge);
    if (!lastsRetiringAt(latestAge)) return _retiringAt(latestAge);
    var tooEarlyAge = earliestAge;
    var lastingAge = latestAge;
    while (lastingAge - tooEarlyAge > 1) {
      final int middleAge = (tooEarlyAge + lastingAge) ~/ 2;
      if (lastsRetiringAt(middleAge)) {
        lastingAge = middleAge;
      } else {
        tooEarlyAge = middleAge;
      }
    }
    return _retiringAt(lastingAge);
  }

  RetirementAssumptions _retiringAt(int age) =>
      assumptions.merged({'retirementAge': age});
}
