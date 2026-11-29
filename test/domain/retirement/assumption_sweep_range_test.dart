import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';

void main() {
  final homePrice = AssumptionSweepRange.homePrice(position: 0);

  test('a home price runs from 150k to 4M in steps that widen', () {
    expect(homePrice.valueAtStep(0), 150000);
    expect(homePrice.valueAtStep(homePrice.stepCount), 4000000);
    expect(homePrice.valueAtStep(35), 500000);
    expect(homePrice.valueAtStep(36), 525000);
    expect(homePrice.valueAtStep(75), 1500000);
    expect(homePrice.valueAtStep(76), 1600000);
  });

  test('every step reads back as its own index', () {
    for (var stepIndex = 0; stepIndex <= homePrice.stepCount; stepIndex++) {
      expect(
        homePrice.stepIndexOf(homePrice.valueAtStep(stepIndex)),
        closeTo(stepIndex, 1e-9),
      );
    }
  });

  test('each price band takes the track share its step count gives it', () {
    expect(homePrice.positionOf(500000), closeTo(0.35, 1e-9));
    expect(homePrice.positionOf(1500000), closeTo(0.75, 1e-9));
    expect(homePrice.positionOf(4000000), 1);
  });

  test('stepping from a price between steps lands on the next step', () {
    expect(homePrice.adjacentValue(705000, increase: true), 725000);
    expect(homePrice.adjacentValue(705000, increase: false), 700000);
    expect(homePrice.adjacentValue(4000000, increase: true), isNull);
  });

  test('an even range steps as it always did', () {
    const range = AssumptionSweepRange.planThroughAge;
    expect(range.stepCount, 25);
    expect(range.valueAtStep(7), 87);
    expect(range.positionOf(92.5), closeTo(0.5, 1e-9));
  });
}
