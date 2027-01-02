import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement_turning_point.dart';
import 'package:flutter_test/flutter_test.dart';

/// Without growth, inflation, premiums or Social Security, so balances can be
/// counted down by hand: 50,000 a year, and 6,000 more for Medicare from 65.
Retirement _plan({
  required Map<AccountTaxTreatment, double> savings,
  int birthYear = 1966,
  int retirementAge = 50,
  int endAge = 70,
  double spending = 50000,
  double realReturnPercent = 0,
  List<LifeEvent> lifeEvents = const [],
}) => Retirement(
  start: RetirementStartingPoint(
    today: DateTime(2027, 1, 2),
    balanceByTreatment: savings,
    taxBasisByTreatment: savings,
    balanceWithoutTaxBasisByTreatment: const {},
    treatmentByAccountId: const {},
    homeValue: 0,
    mortgageBalance: 0,
    takeHomeAnnual: 90000,
    nonHousingSpendingAnnual: spending,
    payrollContributionsAnnual: 0,
  ),
  lifePlan: LifePlan(lifeEvents),
  assumptions: RetirementAssumptions(
    birthDate: DateTime(birthYear),
    retirementAge: retirementAge,
    endAge: endAge,
    realReturnPercent: realReturnPercent,
    inflationPercent: 0,
    marketplacePremiumMonthlyDollars: 0,
    socialSecurityMonthlyDollars: 0,
  ),
);

List<String> _described(Retirement retirement) => [
  for (final point in RetirementTurningPoint.of(retirement))
    '${point.age} in ${point.year}: ${point.title}. ${point.whatPaysNext}',
];

void main() {
  const lastingSavings = {
    AccountTaxTreatment.taxable: 200000.0,
    AccountTaxTreatment.traditional: 150000.0,
    AccountTaxTreatment.roth: 600000.0,
  };

  test('each account that runs out says what is lived on next', () {
    expect(_described(_plan(savings: lastingSavings)), [
      '61 in 2027: Retire. Living on Taxable next',
      '65 in 2031: Taxable savings run out. Living on Traditional next',
      '68 in 2034: Traditional savings run out. Living on Roth next',
    ]);
  });

  test('retiring later is a turning point of its own, after paid years', () {
    expect(_described(_plan(savings: lastingSavings, retirementAge: 63)), [
      '61 in 2027: Today. Income covers the next year',
      '63 in 2029: Retire. Living on Taxable next',
      startsWith('69 in 2035: Taxable savings run out.'),
    ]);
  });

  test('a plan that never lasts ends where savings run out', () {
    final Retirement broke = _plan(
      savings: const {AccountTaxTreatment.taxable: 120000},
      retirementAge: 62,
      spending: 150000,
    );
    expect(broke.canRetire, isFalse);
    // 90,000 pay against 150,000: 60,000 a year from 120,000 leaves nothing
    // in 2029, and retired in 2029 the whole 150,000 is needed, plus a few
    // hundred in tax.
    expect(_described(broke), [
      '61 in 2027: Today. Living on Taxable next',
      matches(r'^63 in 2029: Savings run out\. \$90(\.\d)?k short that year$'),
    ]);
  });

  group('529 savings', () {
    // 19 in 2028, so college costs 30,000 a year from 2028 through 2031.
    final child = ChildBirth(
      id: 'child',
      title: 'Child',
      startedOn: DateTime(2009, 3),
    );
    List<String> withCollegeSavings(double college) => _described(
      _plan(
        savings: {
          AccountTaxTreatment.roth: 2000000,
          AccountTaxTreatment.college: college,
        },
        lifeEvents: [child],
      ),
    );

    test('running out early leaves costs for other savings', () {
      expect(withCollegeSavings(50000), [
        startsWith('61 in 2027: Retire.'),
        '63 in 2029: 529 savings run out. '
            'Other savings pay for college next',
      ]);
    });

    test('spent in the last year, nothing is left to pay', () {
      expect(
        withCollegeSavings(120000).last,
        '65 in 2031: 529 savings run out. No college costs after this',
      );
    });
  });

  test('without simulated years there are no turning points', () {
    final ageless = Retirement(
      start: _plan(savings: lastingSavings).start,
      lifePlan: LifePlan(const []),
      assumptions: const RetirementAssumptions(),
    );
    expect(RetirementTurningPoint.of(ageless), isEmpty);
  });

  test('whatever the plan, points are in order and accounts really empty', () {
    for (final birthYear in [1950, 1966, 1990]) {
      for (final retirementAge in [35, 50, 64, 70]) {
        for (final spending in [20000.0, 60000.0, 200000.0]) {
          for (final growth in [0.0, 6.0]) {
            final Retirement plan = _plan(
              savings: {
                ...lastingSavings,
                AccountTaxTreatment.traditional: 900000,
              },
              birthYear: birthYear,
              retirementAge: retirementAge,
              endAge: 95,
              spending: spending,
              realReturnPercent: growth,
            );
            final points = RetirementTurningPoint.of(plan);
            final reason = '$birthYear, $retirementAge, $spending, $growth';
            expect(points.first.changes, contains(PlanChange.today));
            for (var index = 1; index < points.length; index++) {
              expect(
                points[index].year,
                greaterThan(points[index - 1].year),
                reason: reason,
              );
            }
            final changes = [for (final point in points) ...point.changes];
            expect(changes.toSet(), hasLength(changes.length), reason: reason);
            expect(
              changes.contains(PlanChange.savingsRunOut),
              plan.years.any((year) => year.liquid < 0),
              reason: reason,
            );
            for (final point in points) {
              expect(point.title, isNotEmpty, reason: reason);
              for (final change in point.changes) {
                final treatment = change.emptiedSavings;
                if (treatment == null) continue;
                expect(
                  point.projectedYear!.balanceFor(treatment),
                  lessThan(1000),
                  reason: reason,
                );
              }
            }
          }
        }
      }
    }
  });
}
