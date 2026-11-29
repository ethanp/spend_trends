import 'dart:math' as math;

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
/// plan less solvent. Given [ageToTryFirst] (the age that fit a nearby set of
/// assumptions) it first widens a bracket around that age, which takes two
/// runs when the age has not moved.
class PlannedRetirementAge({
  required final RetirementStartingPoint start,
  required final LifePlan lifePlan,
  required final RetirementAssumptions assumptions,
  final int? ageToTryFirst,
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

    // The ages just outside the range stand in as the end of each side: one
    // before the earliest does not last, one after the latest does. The
    // search narrows to the lasting age beside a too-early one; landing on
    // the stand-in past the latest means no age lasts.
    var tooEarlyAge = earliestAge - 1;
    var lastingAge = latestAge + 1;
    final int? firstAge = ageToTryFirst?.clamp(earliestAge, latestAge);
    if (firstAge != null) {
      if (lastsRetiringAt(firstAge)) {
        lastingAge = firstAge;
        for (var step = 1; lastingAge - tooEarlyAge > 1; step *= 2) {
          final int probeAge = math.max(lastingAge - step, tooEarlyAge + 1);
          if (!lastsRetiringAt(probeAge)) {
            tooEarlyAge = probeAge;
            break;
          }
          lastingAge = probeAge;
        }
      } else {
        tooEarlyAge = firstAge;
        for (var step = 1; lastingAge - tooEarlyAge > 1; step *= 2) {
          final int probeAge = math.min(tooEarlyAge + step, lastingAge - 1);
          if (lastsRetiringAt(probeAge)) {
            lastingAge = probeAge;
            break;
          }
          tooEarlyAge = probeAge;
        }
      }
    }
    while (lastingAge - tooEarlyAge > 1) {
      final int middleAge = (tooEarlyAge + lastingAge) ~/ 2;
      if (lastsRetiringAt(middleAge)) {
        lastingAge = middleAge;
      } else {
        tooEarlyAge = middleAge;
      }
    }
    return assumptions.merged({
      'retirementAge': math.min(lastingAge, latestAge),
    });
  }
}
