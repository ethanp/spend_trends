import 'package:spend_trends/domain/projection/assumption_sweep.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/projection_starting_point.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';

/// Moves the responder, the one assumption not set by hand, to the value
/// that leaves the least savings at the end of the plan without ever running
/// out: the latest retirement age, or the highest spending, that still
/// works; the lowest return that still works; and so on.
///
/// Solvent means liquid savings never go negative in any year, the same
/// test as the earliest retirement age. The search assumes that moving the
/// responder one way never makes the plan less solvent, so it halves the
/// range instead of trying every step.
class AssumptionResponder({
  required final ProjectionStartingPoint start,
  required final LifePlan lifePlan,
  required final ProjectionAssumptions assumptions,
}) {
  /// [assumptions] with the responder at the edge of solvency. When even
  /// the safest value runs out, the responder sits at that safest value; when
  /// even the riskiest works, at the riskiest. Unchanged without a birth
  /// date, which every projection needs.
  late final ProjectionAssumptions solved = _solve();

  ProjectionAssumptions _solve() {
    final DateTime? birthDate = assumptions.birthDate;
    if (birthDate == null) return assumptions;
    final AssumptionSweepRange range =
        AssumptionSweepRange.responderCandidates[assumptions.responder]!;
    final int lastStep = range.stepCount;
    final int firstStep = _firstStepNotInThePast(range, birthDate);
    final int safestStep = range.higherLeavesMore ? lastStep : firstStep;
    final int riskiestStep = range.higherLeavesMore ? firstStep : lastStep;

    bool isSolventAt(int step) => RetirementProjection(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptions.merged({
        range.assumptionKey: range.storedValueAt(step),
      }),
    ).years.every((year) => year.liquid >= 0);

    ProjectionAssumptions assumptionsAt(int step) =>
        assumptions.merged({range.assumptionKey: range.storedValueAt(step)});

    if (!isSolventAt(safestStep)) return assumptionsAt(safestStep);
    if (isSolventAt(riskiestStep)) return assumptionsAt(riskiestStep);
    var solventStep = safestStep;
    var insolventStep = riskiestStep;
    while ((solventStep - insolventStep).abs() > 1) {
      final int middleStep = (solventStep + insolventStep) ~/ 2;
      if (isSolventAt(middleStep)) {
        solventStep = middleStep;
      } else {
        insolventStep = middleStep;
      }
    }
    return assumptionsAt(solventStep);
  }

  /// A retirement age before today's age is already past, so the range
  /// starts at today's age.
  int _firstStepNotInThePast(AssumptionSweepRange range, DateTime birthDate) {
    if (range.assumptionKey != 'retirementAge') return 0;
    final int ageToday = start.today.year - birthDate.year;
    return (ageToday - range.min).clamp(0, range.stepCount).round();
  }
}
