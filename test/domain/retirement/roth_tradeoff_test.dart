import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:flutter_test/flutter_test.dart';

RothTradeoff _tradeoff({
  double traditional = 300000,
  double spending = 70000,
  double taxable = 900000,
  int? plannedBracket,
}) => RothConversionComparison(
  Retirement(
    start: RetirementStartingPoint(
      today: DateTime(2027),
      balanceByTreatment: {
        AccountTaxTreatment.taxable: taxable,
        AccountTaxTreatment.traditional: traditional,
        AccountTaxTreatment.roth: 90000,
      },
      treatmentByAccountId: const {},
      homeValue: 0,
      mortgageBalance: 0,
      takeHomeAnnual: 150000,
      nonHousingSpendingAnnual: spending,
      payrollContributionsAnnual: traditional == 0 ? 0 : 24000,
    ),
    lifePlan: LifePlan(const []),
    assumptions: RetirementAssumptions(
      birthDate: DateTime(1986, 5, 5),
      retirementAge: 41,
      rothConversionBracketPercent: plannedBracket,
    ),
  ),
).tradeoff;

RothConversionOutcome _outcome(
  Map<int, double> taxesByAge, {
  int? bracketPercent,
  double leftToHeirs = 0,
  int? age = 41,
}) => RothConversionOutcome(
  bracketPercent: bracketPercent,
  taxesByAge: taxesByAge,
  lifetimeTaxesPresentValue: 0,
  leftToHeirs: leftToHeirs,
  earliestRetirementAge: age,
);

int? _paysLessFrom(Map<int, double> leaving, Map<int, double> moving) {
  final leavingOutcome = _outcome(leaving);
  return RothTradeoff(
    leaving: leavingOutcome,
    moving: _outcome(moving, bracketPercent: 12),
    planned: leavingOutcome,
  ).paysLessFromAge;
}

void main() {
  test('moving loses when early tax outgrows the later saving', () {
    final tradeoff = _tradeoff();
    expect(tradeoff.isMovingBetter, isFalse);
    expect(tradeoff.heirsGainFromMoving, lessThan(-100000));
    expect(tradeoff.paysLessFromAge, 62);
    expect(tradeoff.planFollowsBetter, isTrue);
  });

  test('brackets that end up converting the same are told as the lowest', () {
    expect(_tradeoff().moving.bracketPercent, 12);
  });

  test('a plan that converts is off the better path until it stops', () {
    final tradeoff = _tradeoff(plannedBracket: 22);
    expect(tradeoff.planned.bracketPercent, 22);
    expect(tradeoff.planFollowsBetter, isFalse);
    expect(tradeoff.better.bracketPercent, isNull);
  });

  test('moving wins when required distributions would be taxed hard', () {
    final tradeoff = _tradeoff(traditional: 900000, spending: 58000);
    expect(tradeoff.isMovingBetter, isTrue);
    expect(tradeoff.better, tradeoff.moving);
    expect(tradeoff.planFollowsBetter, isFalse);
  });

  test('without traditional money there is nothing to move', () {
    final tradeoff = _tradeoff(traditional: 0);
    expect(tradeoff.movesNothing, isTrue);
    expect(tradeoff.isMovingBetter, isFalse);
  });

  test('the age it pays less from starts after the last dearer year', () {
    expect(
      _paysLessFrom(
        {60: 5, 61: 9000, 62: 0, 63: 9000, 64: 0},
        {60: 4000, 61: 0, 62: 3000, 63: 0, 64: 0},
      ),
      63,
    );
  });

  test('there is no such age when the last year is dearer', () {
    expect(_paysLessFrom({60: 9000, 61: 0}, {60: 0, 61: 3000}), isNull);
  });
}
