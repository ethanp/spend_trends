import 'package:spend_trends/domain/retirement/planned_retirement_age.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';

/// Which assumption a sweep moves, and across what range.
class const AssumptionSweepRange({
  required final String assumptionKey,
  required final double min,
  required final double max,
  required final double step,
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
  );

  /// The range for one figure of the planned residence at [position]; its
  /// key names the figure, so each slider has its own sweep.
  factory residence({
    required int position,
    required PlannedResidenceFigure figure,
    required double min,
    required double max,
    required double step,
  }) => AssumptionSweepRange(
    assumptionKey: 'residences.$position.${figure.name}',
    min: min,
    max: max,
    step: step,
  );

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
      other.step == step;

  @override
  int get hashCode => Object.hash(assumptionKey, min, max, step);
}

/// A figure of a planned residence that a slider sets.
enum PlannedResidenceFigure() {
  moveInYear,
  monthlyRent,
  price,
  downPayment,
  mortgageRatePercent,
}

/// One sampled value of the swept assumption and the planned retirement age
/// that fits it.
class const SweepPoint({
  required final double value,
  required final int plannedRetirementAge,
});

/// How the planned retirement age moves as a single assumption moves across
/// its range, every other assumption held where it is: the landscape a
/// slider drags through. Each sample re-fits the age, so it is the slowest
/// computation on the Retirement tab.
class AssumptionSweep({
  required final Retirement retirement,
  required final String assumptionKey,
  required final double min,
  required final double max,

  /// The slider's step; samples land on its values.
  required final double step,
}) {
  /// Enough points to read the curve without solving hundreds of times per
  /// slider.
  static const _maxSampleCount = 24;

  /// Empty for the retirement age's own slider: its value is worked out,
  /// not swept.
  late final List<SweepPoint> points = _sample();

  List<SweepPoint> _sample() {
    if (assumptionKey == 'retirementAge') return const [];
    final stepCount = ((max - min) / step).round();
    final stride = (stepCount / (_maxSampleCount - 1)).ceil();
    return [
      for (var stepIndex = 0; stepIndex < stepCount; stepIndex += stride)
        _pointAt(min + stepIndex * step),
      _pointAt(max),
    ];
  }

  SweepPoint _pointAt(double value) {
    final RetirementAssumptions fitted = PlannedRetirementAge(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions.merged(_changeFor(value)),
    ).fittedAssumptions;
    return SweepPoint(value: value, plannedRetirementAge: fitted.retirementAge);
  }

  /// The assumption change that sets the swept figure to [value]: one key,
  /// or the saved residences with one figure of one of them replaced.
  Map<String, dynamic> _changeFor(double value) {
    final List<String> keyParts = assumptionKey.split('.');
    if (keyParts.first != 'residences') {
      return {assumptionKey: _jsonValue(value)};
    }
    final int position = int.parse(keyParts[1]);
    final String figure = keyParts[2];
    final residences = [
      for (final residence
          in retirement.assumptions.toJson()['residences'] as List<dynamic>)
        {...residence as Map<String, Object?>},
    ];
    residences[position][figure] =
        figure == PlannedResidenceFigure.mortgageRatePercent.name
        ? value
        : value.round();
    return {'residences': residences};
  }

  /// Whole-number assumptions are stored as ints.
  Object _jsonValue(double value) =>
      retirement.assumptions.toJson()[assumptionKey] is double
      ? value
      : value.round();
}
