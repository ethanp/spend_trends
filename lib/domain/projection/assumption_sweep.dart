import 'package:spend_trends/domain/projection/assumption_responder.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';

/// Which assumption a sweep moves, and across what range.
class const AssumptionSweepRange({
  required final String assumptionKey,
  required final double min,
  required final double max,
  required final double step,

  /// Whether a higher value leaves more savings at the end of the plan
  /// (a later retirement age, a higher return) or less (more spending, more
  /// inflation). It says which way a responder moves to stay solvent.
  final bool higherLeavesMore = true,
}) {
  static const retirementAge = AssumptionSweepRange(
    assumptionKey: 'retirementAge',
    min: 35,
    max: 70,
    step: 1,
  );
  static const nonHousingSpending = AssumptionSweepRange(
    assumptionKey: 'spendingOverrideAnnualDollars',
    min: 30000,
    max: 150000,
    step: 1000,
    higherLeavesMore: false,
  );
  static const realReturn = AssumptionSweepRange(
    assumptionKey: 'realReturnPercent',
    min: 2,
    max: 9,
    step: 0.1,
  );
  static const inflation = AssumptionSweepRange(
    assumptionKey: 'inflationPercent',
    min: 1,
    max: 6,
    step: 0.1,
    higherLeavesMore: false,
  );
  static const taxableCost = AssumptionSweepRange(
    assumptionKey: 'taxableCostPercent',
    min: 0,
    max: 100,
    step: 1,
  );
  static const rothContributions = AssumptionSweepRange(
    assumptionKey: 'rothContributionsPercent',
    min: 0,
    max: 100,
    step: 1,
  );
  static const marketplacePremium = AssumptionSweepRange(
    assumptionKey: 'marketplacePremiumMonthlyDollars',
    min: 200,
    max: 1500,
    step: 10,
    higherLeavesMore: false,
  );
  static const socialSecurity = AssumptionSweepRange(
    assumptionKey: 'socialSecurityMonthlyDollars',
    min: 0,
    max: 5000,
    step: 50,
  );
  static const planThroughAge = AssumptionSweepRange(
    assumptionKey: 'endAge',
    min: 80,
    max: 105,
    step: 1,
    higherLeavesMore: false,
  );

  /// The assumptions that can be the responder, by key.
  static const Map<String, AssumptionSweepRange> responderCandidates = {
    'retirementAge': retirementAge,
    'spendingOverrideAnnualDollars': nonHousingSpending,
    'realReturnPercent': realReturn,
    'inflationPercent': inflation,
    'taxableCostPercent': taxableCost,
    'rothContributionsPercent': rothContributions,
    'marketplacePremiumMonthlyDollars': marketplacePremium,
    'socialSecurityMonthlyDollars': socialSecurity,
    'endAge': planThroughAge,
  };

  int get stepCount => ((max - min) / step).round();

  /// The value [stepIndex] steps up from [min], as the assumption is
  /// stored: whole numbers for whole steps.
  Object storedValueAt(int stepIndex) {
    final double value = min + stepIndex * step;
    if (step >= 1) return value.round();
    return double.parse(value.toStringAsFixed(2));
  }

  @override
  bool operator ==(Object other) =>
      other is AssumptionSweepRange &&
      other.assumptionKey == assumptionKey &&
      other.min == min &&
      other.max == max &&
      other.step == step &&
      other.higherLeavesMore == higherLeavesMore;

  @override
  int get hashCode =>
      Object.hash(assumptionKey, min, max, step, higherLeavesMore);
}

/// One sampled value of the swept assumption and where the responder
/// settled for it.
class const SweepPoint({
  required final double value,
  required final double responderValue,
});

/// How the responder moves as a single assumption moves across its range,
/// every other assumption held where it is: the landscape a slider drags
/// through. Each sample re-solves the responder, so it is the slowest
/// computation on the Projections tab.
class AssumptionSweep({
  required final RetirementProjection projection,
  required final String assumptionKey,
  required final double min,
  required final double max,

  /// The slider's step; samples land on its values.
  required final double step,
}) {
  /// Enough points to read the curve without solving hundreds of times per
  /// slider.
  static const _maxSampleCount = 24;

  /// Empty for the responder's own slider: its value is worked out, not
  /// swept.
  late final List<SweepPoint> points = _sample();

  List<SweepPoint> _sample() {
    if (assumptionKey == projection.assumptions.responder) return const [];
    final stepCount = ((max - min) / step).round();
    final stride = (stepCount / (_maxSampleCount - 1)).ceil();
    return [
      for (var stepIndex = 0; stepIndex < stepCount; stepIndex += stride)
        _pointAt(min + stepIndex * step),
      _pointAt(max),
    ];
  }

  SweepPoint _pointAt(double value) {
    final ProjectionAssumptions responded = AssumptionResponder(
      start: projection.start,
      lifePlan: projection.lifePlan,
      assumptions: projection.assumptions.merged({
        assumptionKey: _jsonValue(value),
      }),
    ).solved;
    return SweepPoint(
      value: value,
      responderValue: (responded.toJson()[responded.responder] as num)
          .toDouble(),
    );
  }

  /// Whole-number assumptions are stored as ints.
  Object _jsonValue(double value) =>
      projection.assumptions.toJson()[assumptionKey] is double
      ? value
      : value.round();
}
