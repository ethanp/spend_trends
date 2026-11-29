import 'package:spend_trends/domain/retirement/planned_retirement_age.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';

/// A stretch of a slider's range, up to [upTo], moved in steps of [step].
class const SteppedBand({
  required final double upTo,
  required final double step,
}) {
  @override
  bool operator ==(Object other) =>
      other is SteppedBand && other.upTo == upTo && other.step == step;

  @override
  int get hashCode => Object.hash(upTo, step);
}

/// Which assumption a sweep moves, and across what range.
///
/// A slider moves one step at a time and its track is divided evenly into
/// steps. With [bands] the steps get wider up the range (each band starts
/// where the one before ended, and the last ends at [max]), so the track
/// spends its room where the values people choose are. [step] is then the
/// finest step.
class const AssumptionSweepRange({
  required final String assumptionKey,
  required final double min,
  required final double max,
  required final double step,
  final List<SteppedBand> bands = const [],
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
    min: 2,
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
    max: 2950,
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
    List<SteppedBand> bands = const [],
  }) => AssumptionSweepRange(
    assumptionKey: 'residences.$position.${figure.name}',
    min: min,
    max: max,
    step: step,
    bands: bands,
  );

  /// A planned home's price. Steps widen as the price climbs, close to
  /// exponentially: about a third of the track each for $150k to $500k,
  /// $500k to $1.5M, and $1.5M to $4M.
  factory homePrice({required int position}) => AssumptionSweepRange.residence(
    position: position,
    figure: PlannedResidenceFigure.price,
    min: 150000,
    max: 4000000,
    step: 10000,
    bands: const [
      SteppedBand(upTo: 500000, step: 10000),
      SteppedBand(upTo: 1500000, step: 25000),
      SteppedBand(upTo: 4000000, step: 100000),
    ],
  );

  List<SteppedBand> get _bands =>
      bands.isEmpty ? [SteppedBand(upTo: max, step: step)] : bands;

  int get stepCount {
    var count = 0;
    var bandStart = min;
    for (final SteppedBand band in _bands) {
      count += ((band.upTo - bandStart) / band.step).round();
      bandStart = band.upTo;
    }
    return count;
  }

  /// How many steps up from [min] [value] sits (fractional between steps).
  double stepIndexOf(double value) {
    final double clamped = value.clamp(min, max);
    var stepsBefore = 0.0;
    var bandStart = min;
    for (final SteppedBand band in _bands) {
      if (clamped <= band.upTo) {
        return stepsBefore + (clamped - bandStart) / band.step;
      }
      stepsBefore += ((band.upTo - bandStart) / band.step).round();
      bandStart = band.upTo;
    }
    return stepsBefore;
  }

  /// How far along the track [value] sits: 0 at [min], 1 at [max]. The
  /// track is divided evenly into steps, so wide bands take no more room
  /// than their step count.
  double positionOf(double value) => stepIndexOf(value) / stepCount;

  /// The value [stepIndex] steps up from [min].
  double valueAtStep(int stepIndex) {
    var stepsBefore = 0;
    var bandStart = min;
    for (final SteppedBand band in _bands) {
      final int bandSteps = ((band.upTo - bandStart) / band.step).round();
      if (stepIndex <= stepsBefore + bandSteps) {
        return double.parse(
          (bandStart + (stepIndex - stepsBefore) * band.step)
              .clamp(min, max)
              .toStringAsFixed(2),
        );
      }
      stepsBefore += bandSteps;
      bandStart = band.upTo;
    }
    return max;
  }

  /// From a saved value between steps, moves to the next step in the given
  /// direction. An off-range value can move back to the nearest endpoint.
  double? adjacentValue(double value, {required bool increase}) {
    if (min == max || (increase ? value >= max : value <= min)) return null;
    if (value < min || value > max) return value.clamp(min, max);
    final double stepIndex = double.parse(
      stepIndexOf(value).toStringAsFixed(8),
    );
    return valueAtStep(increase ? stepIndex.floor() + 1 : stepIndex.ceil() - 1);
  }

  @override
  bool operator ==(Object other) =>
      other is AssumptionSweepRange &&
      other.assumptionKey == assumptionKey &&
      other.min == min &&
      other.max == max &&
      other.step == step &&
      other.bands.length == bands.length &&
      [
        for (var index = 0; index < bands.length; index++)
          bands[index] == other.bands[index],
      ].every((same) => same);

  @override
  int get hashCode =>
      Object.hash(assumptionKey, min, max, step, Object.hashAll(bands));
}

/// A figure of a planned residence that a slider sets.
enum PlannedResidenceFigure() {
  moveInYear,
  monthlyRent,
  price,
  downPayment,
  mortgageRatePercent,
  lifestyleSpendingPercent,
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

  /// The slider's range; samples land on its steps.
  required final AssumptionSweepRange range,
}) {
  /// Enough points to read the curve without solving hundreds of times per
  /// slider.
  static const _maxSampleCount = 24;

  /// Empty for the retirement age's own slider: its value is worked out,
  /// not swept.
  late final List<SweepPoint> points = _sample();

  List<SweepPoint> _sample() {
    if (range.assumptionKey == 'retirementAge') return const [];
    final int stride = (range.stepCount / (_maxSampleCount - 1)).ceil();
    final sampledValues = [
      for (var stepIndex = 0; stepIndex < range.stepCount; stepIndex += stride)
        range.valueAtStep(stepIndex),
      range.max,
    ];
    // Neighboring values fit nearly the same age, so each starts its search
    // from the one before.
    final points = <SweepPoint>[];
    for (final double value in sampledValues) {
      points.add(
        _pointAt(value, ageToTryFirst: points.lastOrNull?.plannedRetirementAge),
      );
    }
    return points;
  }

  SweepPoint _pointAt(double value, {required int? ageToTryFirst}) {
    final RetirementAssumptions fitted = PlannedRetirementAge(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions.merged(_changeFor(value)),
      ageToTryFirst: ageToTryFirst ?? retirement.assumptions.retirementAge,
    ).fittedAssumptions;
    return SweepPoint(value: value, plannedRetirementAge: fitted.retirementAge);
  }

  /// The assumption change that sets the swept figure to [value]: one key,
  /// or the saved residences with one figure of one of them replaced.
  Map<String, dynamic> _changeFor(double value) {
    final List<String> keyParts = range.assumptionKey.split('.');
    if (keyParts.first != 'residences') {
      return {range.assumptionKey: _jsonValue(value)};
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
      retirement.assumptions.toJson()[range.assumptionKey] is double
      ? value
      : value.round();
}
