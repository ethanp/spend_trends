import 'dart:math' as math;

import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement_home.dart';
import 'package:finances/domain/retirement/retirement_savings.dart';
import 'package:finances/domain/retirement/savings_balances.dart';
import 'package:finances/domain/retirement/year_drawdown.dart';
import 'package:finances/domain/taxes/federal_income_tax.dart';
import 'package:finances/domain/taxes/marketplace_coverage.dart';
import 'package:finances/domain/taxes/retirement_account_rules.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// One simulated year, valued at the end of the year you turn [age], in
/// today's dollars.
class const RetirementYear({
  required final int age,
  required final int year,
  @override required final double taxable,
  @override required final double traditional,
  @override required final double roth,
  @override required final double college,
  @override required final double homeEquity,

  /// Take-home while working; Social Security (before tax) once retired.
  required final double income,
  required final double spending,

  /// Federal tax and penalties on the year's draws, Roth conversion, and
  /// realized gains, beyond what payroll withheld, less the marketplace
  /// premium tax credit (negative when the credit is larger).
  required final double taxes,

  /// Traditional money moved to Roth this year.
  final double rothConversion = 0,

  /// Mortgage principal and interest plus the home's carrying costs.
  required final double housing,

  /// The principal part of [housing]: it builds home equity, so the three
  /// numbers count it as Investments.
  required final double mortgagePrincipal,

  /// What goes to the mortgage servicer: principal and interest, plus tax
  /// and insurance when the loan has escrow.
  required final double mortgagePayment,

  /// A move's costs this year: selling the old home, carrying it until it
  /// sells, buyer closing costs, and movers (0 without a move).
  final double moveCosts = 0,

  /// What the year's costs took from savings, beyond [income].
  final SpentFromSavings spentFromSavings = const SpentFromSavings(),
}) extends SavingsBalances {
  double get netWorth => liquid + college + homeEquity;
}

/// What a retirement age asks of today's budget: the most you can spend
/// outside housing each year (kept for life) without running out, and the
/// investing that leaves (Three Numbers' Investments: brokerage deposits
/// from take-home, 401(k) payroll contributions, and mortgage principal).
class const RetirementSavingsTarget({
  required final int retirementAge,
  required final double maxNonHousingSpendingAnnual,
  required final double takeHomeAnnual,

  /// Housing including mortgage principal.
  required final double housingAnnual,
  required final double mortgagePrincipalAnnual,
  required final double payrollContributionsAnnual,
}) {
  /// Pay left after spending and housing, with principal counted as
  /// investing rather than housing, as the three numbers count it.
  double get requiredInvestingAnnual =>
      takeHomeAnnual -
      maxNonHousingSpendingAnnual -
      (housingAnnual - mortgagePrincipalAnnual) +
      payrollContributionsAnnual;

  /// Share of pay (take-home plus payroll contributions, the Three Numbers'
  /// denominator), rounded up; 0 when savings already cover the plan.
  int get requiredInvestingPercent {
    final payAnnual = takeHomeAnnual + payrollContributionsAnnual;
    if (payAnnual <= 0) return 0;
    return (math.max(0, requiredInvestingAnnual) / payAnnual * 100).ceil();
  }
}

/// A yearly model started from live data and run in today's dollars (real
/// returns; a fixed-rate mortgage shrinks with inflation).
///
/// Each year: accounts grow; while working, take-home pays spending and
/// housing, payroll contributions go to traditional, and the surplus goes to
/// taxable. A [YearDrawdown] pays any shortfall and the year's federal tax
/// (see it for the order and Roth conversions). Retired, Social Security
/// starts at 62; until Medicare at 65 the household buys the marketplace
/// benchmark plan, and the premium tax credit comes back on the return.
///
/// Life events change the plan from the first year they apply at mid-year:
/// a job sets take-home, a home is bought (selling the one before it), and
/// each child adds its yearly cost. College years are paid from 529 money
/// first; what is left there never funds retirement.
class Retirement({
  required final RetirementStartingPoint start,
  required final RetirementAssumptions assumptions,
  required final LifePlan lifePlan,
}) {
  /// From live accounts, homes, transactions, and life events, as of [today].
  factory fromLiveData({
    required DateTime today,
    required RetirementAssumptions assumptions,
    required List<Account> accounts,
    required List<OwnedAssetWithValuations> ownedAssets,
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
    required List<LifeEvent> lifeEvents,
  }) => Retirement(
    assumptions: assumptions,
    lifePlan: LifePlan(lifeEvents),
    start: RetirementStartingPoint.from(
      today: today,
      accounts: accounts,
      ownedAssets: ownedAssets,
      transactions: transactions,
      categories: categories,
    ),
  );

  static const _socialSecurityFromAge = 62;
  static const _medicareFromAge = 65;

  /// Part B, Part D, and a Medigap plan, per adult.
  static const _medicareMonthlyPerAdult = 500.0;

  /// Age today; null until [RetirementAssumptions.birthDate] is set.
  int? get currentAge {
    final birthDate = assumptions.birthDate;
    if (birthDate == null) return null;
    final today = start.today;
    final hadBirthdayThisYear =
        today.month > birthDate.month ||
        (today.month == birthDate.month && today.day >= birthDate.day);
    return today.year - birthDate.year - (hadBirthdayThisYear ? 0 : 1);
  }

  late final List<RetirementYear> years = yearsRetiringAt(
    assumptions.retirementAge,
  );

  /// Earliest retirement age whose liquid savings never run out before
  /// [RetirementAssumptions.endAge]; null if none does (or no birth date).
  ///
  /// Found by halving the range, assuming a later retirement never makes the
  /// plan less solvent (as [PlannedRetirementAge] does), so it simulates a
  /// handful of ages rather than every one.
  late final int? earliestRetirementAge = () {
    final DateTime? birthDate = assumptions.birthDate;
    if (birthDate == null) return null;
    final int firstAge = start.today.year - birthDate.year;
    final int lastAge = assumptions.endAge - 1;
    if (firstAge > lastAge) return null;
    if (_lastsRetiringAt(firstAge)) return firstAge;
    if (!_lastsRetiringAt(lastAge)) return null;
    var tooEarlyAge = firstAge;
    var lastingAge = lastAge;
    while (lastingAge - tooEarlyAge > 1) {
      final int middleAge = (tooEarlyAge + lastingAge) ~/ 2;
      if (_lastsRetiringAt(middleAge)) {
        lastingAge = middleAge;
      } else {
        tooEarlyAge = middleAge;
      }
    }
    return lastingAge;
  }();

  bool _lastsRetiringAt(int retirementAge) =>
      yearsRetiringAt(retirementAge).every((year) => year.liquid >= 0);

  /// The simulated year of [RetirementAssumptions.retirementAge], the last one
  /// worked; null when that is today's year or earlier, or past the plan's end.
  RetirementYear? get plannedRetirementYear =>
      years.where((year) => year.age == assumptions.retirementAge).firstOrNull;

  /// Whether some retirement age lasts to [RetirementAssumptions.endAge].
  /// When none does, [years] show the latest age in range as a best case
  /// for how soon the money runs out, not as a plan to retire then.
  bool get canRetire => earliestRetirementAge != null;

  /// The first simulated year liquid savings go negative, at the planned
  /// retirement age; null when they never do. When no retirement age lasts,
  /// this is when the money is gone.
  late final RetirementYear? firstShortfallYear = years
      .where((year) => year.liquid < 0)
      .firstOrNull;

  /// The simulated year [earliestRetirementAge] falls in; null with it.
  int? get earliestRetirementYear {
    final int? earliest = earliestRetirementAge;
    if (earliest == null) return null;
    return assumptions.birthDate!.year + earliest;
  }

  /// What retiring at [RetirementAssumptions.retirementAge] asks of today's
  /// budget. Null without a birth date or if no budget can last.
  late final RetirementSavingsTarget? savingsTarget = () {
    if (currentAge == null || years.isEmpty) return null;
    final int? maxAnnual = maximumSolventDollars(
      retirementAge: assumptions.retirementAge,
      assumptionsForDollars: (annual) =>
          assumptions.merged({'spendingOverrideAnnualDollars': annual}),
    );
    if (maxAnnual == null) return null;
    return RetirementSavingsTarget(
      retirementAge: assumptions.retirementAge,
      maxNonHousingSpendingAnnual: Retirement(
        start: start,
        lifePlan: lifePlan,
        assumptions: assumptions.merged({
          'spendingOverrideAnnualDollars': maxAnnual,
        }),
      ).lifestyleIn(years.first.year),
      takeHomeAnnual: _takeHomeAnnualOn(start.today),
      housingAnnual: years.first.housing,
      mortgagePrincipalAnnual: years.first.mortgagePrincipal,
      payrollContributionsAnnual: start.payrollContributionsAnnual,
    );
  }();

  /// [lifePlan] plus the assumptions' planned residences: the plan the years
  /// run on.
  late final LifePlan lifePlanWithPlannedResidences = lifePlan.withResidences(
    assumptions.residenceEvents(currentHome: lifePlan.homeOn(start.today)),
  );

  double get baseNonHousingSpendingAnnual =>
      assumptions.spendingOverrideAnnualDollars?.toDouble() ??
      start.nonHousingSpendingAnnual;

  late final Map<String, double> _plannedLifestyleSpending = {
    for (final (position, residence) in assumptions.residences.indexed)
      PlannedResidence.lifeEventId(position): residence.lifestyle.spendingFrom(
        baseNonHousingSpendingAnnual,
      ),
  };

  /// Non-housing lifestyle only, before children, insurance and taxes.
  double lifestyleIn(int year) {
    final LifeEvent? residence = lifePlanWithPlannedResidences.residenceOn(
      DateTime(year, 7, 1),
    );
    final double base =
        _plannedLifestyleSpending[residence?.id] ??
        baseNonHousingSpendingAnnual;
    if (assumptions.spendingChanges.isEmpty) return base;
    final int changeCents = assumptions.spendingChanges.fold(
      0,
      (total, change) => total + change.centsIn(year),
    );
    return base + changeCents / 100;
  }

  /// The job event's take-home on [day], or the last 365 days' without one.
  double _takeHomeAnnualOn(DateTime day) =>
      lifePlan.jobOn(day)?.takeHomeAnnual.toDouble() ?? start.takeHomeAnnual;

  /// Largest whole-dollar budget whose savings last through the end age.
  /// The caller supplies an increasing expense (annual or monthly). Null if
  /// even zero fails, or if there are no years left to model.
  int? maximumSolventDollars({
    required int retirementAge,
    required RetirementAssumptions Function(int) assumptionsForDollars,
  }) {
    if (years.isEmpty || retirementAge >= assumptions.endAge) return null;
    bool staysSolvent(int dollars) => Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: assumptionsForDollars(dollars),
    )._lastsRetiringAt(retirementAge);

    if (!staysSolvent(0)) return null;
    var solvent = 0;
    var insolvent = 10000;
    while (staysSolvent(insolvent)) {
      if (insolvent >= 1 << 48) {
        throw StateError('No upper bound found for spending.');
      }
      solvent = insolvent;
      insolvent *= 2;
    }
    while (insolvent - solvent > 1) {
      final int middle = (solvent + insolvent) ~/ 2;
      if (staysSolvent(middle)) {
        solvent = middle;
      } else {
        insolvent = middle;
      }
    }
    return solvent;
  }

  /// One entry per calendar year after today's, through the year of
  /// [RetirementAssumptions.endAge]. Each year's age is the one reached on
  /// that year's birthday, so a year keeps its age whether or not today is
  /// past this year's birthday. Retiring at an age works through that year.
  ///
  /// Each age is simulated once for every [Retirement] with the same start,
  /// life plan, and other assumptions (see [_SimulationCache]): [years], the
  /// earliest-age search, and a retirement whose age was only refitted share
  /// the runs.
  List<RetirementYear> yearsRetiringAt(int retirementAge) =>
      _yearsByRetirementAge.putIfAbsent(
        retirementAge,
        () => _simulateRetiringAt(retirementAge),
      );

  late final Map<int, List<RetirementYear>> _yearsByRetirementAge =
      _SimulationCache.yearsByRetirementAgeFor(this);

  List<RetirementYear> _simulateRetiringAt(int retirementAge) {
    final DateTime? birthDate = assumptions.birthDate;
    if (birthDate == null) return const [];
    final run = _YearByYear(retirement: this, retirementAge: retirementAge);
    return [
      for (
        var year = start.today.year + 1;
        year <= birthDate.year + assumptions.endAge;
        year++
      )
        run.advanceTo(year - birthDate.year, year: year),
    ];
  }
}

/// The simulated years of recently used plans, by retirement age.
///
/// A simulation depends on everything except the planned retirement age,
/// which only picks the age to simulate: so a retirement that differs from
/// another only by its age (a slider drag whose fit just landed), and a
/// value the slider was dragged back over, find their runs here instead of
/// repeating them. Plans are matched by the identity of their start and
/// life plan and by the value of their assumptions.
class _SimulationCache() {
  static const _plansKept = 32;

  /// Oldest first: a plan used again moves to the end.
  static final _yearsByPlan =
      <_SimulatedPlan, Map<int, List<RetirementYear>>>{};

  static Map<int, List<RetirementYear>> yearsByRetirementAgeFor(
    Retirement retirement,
  ) {
    final plan = _SimulatedPlan(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptionsExceptAge: retirement.assumptions.merged({'retirementAge': 0}),
    );
    final Map<int, List<RetirementYear>> yearsByAge =
        _yearsByPlan.remove(plan) ?? {};
    _yearsByPlan[plan] = yearsByAge;
    if (_yearsByPlan.length > _plansKept) {
      _yearsByPlan.remove(_yearsByPlan.keys.first);
    }
    return yearsByAge;
  }
}

class const _SimulatedPlan({
  required final RetirementStartingPoint start,
  required final LifePlan lifePlan,
  required final RetirementAssumptions assumptionsExceptAge,
}) {
  @override
  bool operator ==(Object other) =>
      other is _SimulatedPlan &&
      identical(other.start, start) &&
      identical(other.lifePlan, lifePlan) &&
      other.assumptionsExceptAge == assumptionsExceptAge;

  @override
  int get hashCode => Object.hash(
    identityHashCode(start),
    identityHashCode(lifePlan),
    assumptionsExceptAge,
  );
}

/// One simulation run, a year at a time.
class _YearByYear({
  required final Retirement retirement,
  required final int retirementAge,
}) {
  late RetirementSavings _savings = RetirementSavings.startingFrom(
    retirement.start,
    retirement.assumptions,
  );
  late final RetirementHome _home = RetirementHome(
    home: retirement.lifePlanWithPlannedResidences.homeLivedInOn(
      retirement.start.today,
    ),
    value: retirement.start.homeValue,
    mortgageBalanceNominal: retirement.start.mortgageBalance,
  );
  late final double _realReturn =
      retirement.assumptions.realReturnPercent / 100;
  late final double _inflation = retirement.assumptions.inflationPercent / 100;
  late final DateTime _penaltyFreeFrom = RetirementAccountRules.penaltyFreeFrom(
    retirement.assumptions.birthDate!,
  );
  int _yearsElapsed = 0;

  RetirementYear advanceTo(int age, {required int year}) {
    _yearsElapsed++;
    final isRetired = age > retirementAge;
    final midYear = DateTime(year, 7, 1);
    final double realizedGains = _savings.growOneYear(
      realReturn: _realReturn,
      inflation: _inflation,
    );
    final LifeEvent? residence = retirement.lifePlanWithPlannedResidences
        .residenceOn(midYear);
    final HomeMove? move = _home.moveTo(
      residence is HomeOwnership ? residence : null,
      priceLevel: _priceLevel,
    );
    final double takeHome = isRetired
        ? 0
        : retirement._takeHomeAnnualOn(midYear);
    final incomeTax = FederalIncomeTax(
      filingStatus: retirement.assumptions.filingStatus,
      priceLevel: _priceLevel,
      filersAreSixtyFiveOrOlder: age >= Retirement._medicareFromAge,
    );
    final MarketplaceCoverage? marketplaceCoverage = _marketplaceCoverageAt(
      age,
      year: year,
      isRetired: isRetired,
    );
    final double socialSecurity = _socialSecurityAt(age, isRetired: isRetired);
    if (!isRetired) {
      _savings.traditional += retirement.start.payrollContributionsAnnual;
    }
    final double spending =
        retirement.lifestyleIn(year) +
        retirement.lifePlanWithPlannedResidences.childCostsIn(year) +
        (marketplaceCoverage?.benchmarkPremiumAnnual ?? 0) +
        (age >= Retirement._medicareFromAge ? _medicareAnnual : 0);
    final MortgagePaidInAYear mortgagePaid = _home.payTheMortgageForAYear(
      priceLevel: _priceLevel,
    );
    final double principalAndInterest = mortgagePaid.principalAndInterest;
    final double housing =
        principalAndInterest +
        _home.carryingCostAnnual +
        (residence is Rental ? residence.rentAnnual : 0);
    final double paidFromCollege = math.min(
      _savings.college,
      retirement.lifePlanWithPlannedResidences.collegeCostsIn(year),
    );
    _savings.college -= paidFromCollege;

    final drawdown = YearDrawdown.plan(
      savings: _savings,
      cashNeed:
          spending +
          housing -
          takeHome -
          socialSecurity -
          paidFromCollege -
          (move?.cashFreed ?? 0),
      year: DrawdownYear(
        age: age,
        taxYear: year,
        isPastPenaltyFreeAge: !midYear.isBefore(_penaltyFreeFrom),
        isRetired: isRetired,
      ),
      incomeTax: incomeTax,
      rothConversionBracketPercent:
          retirement.assumptions.rothConversionBracketPercent,
      taxableWages: incomeTax.taxableWagesBehindTakeHome(
        takeHome,
        payrollContributions: retirement.start.payrollContributionsAnnual,
      ),
      socialSecurityBenefits: socialSecurity,
      realizedGains: realizedGains,
      marketplaceCoverage: marketplaceCoverage,
    );
    _savings = drawdown.savingsAfter;

    return RetirementYear(
      age: age,
      year: year,
      taxable: _savings.taxable.value,
      traditional: _savings.traditional,
      roth: _savings.roth.balance,
      college: _savings.college,
      homeEquity: _home.equity(priceLevel: _priceLevel),
      income: isRetired ? socialSecurity : takeHome,
      spending: spending,
      taxes: drawdown.taxes,
      rothConversion: drawdown.rothConversion,
      housing: housing,
      mortgagePrincipal: mortgagePaid.principal,
      mortgagePayment:
          principalAndInterest +
          _home.escrowedTaxAndInsurance(principalAndInterest),
      moveCosts: move?.costs ?? 0,
      spentFromSavings: drawdown.spentFromSavings,
    );
  }

  /// Nominal dollars per today's dollar this year.
  double get _priceLevel => math.pow(1 + _inflation, _yearsElapsed).toDouble();

  double _socialSecurityAt(int age, {required bool isRetired}) {
    if (!isRetired || age < Retirement._socialSecurityFromAge) {
      return 0;
    }
    return retirement.assumptions.socialSecurityMonthlyDollars * 12.0;
  }

  double get _medicareAnnual =>
      12 *
      Retirement._medicareMonthlyPerAdult *
      retirement.assumptions.filingStatus.adultCount;

  /// Retired before Medicare: the adults (your age) and dependent children
  /// on the benchmark plan.
  MarketplaceCoverage? _marketplaceCoverageAt(
    int age, {
    required int year,
    required bool isRetired,
  }) {
    if (!isRetired || age >= Retirement._medicareFromAge) {
      return null;
    }
    final int adults = retirement.assumptions.filingStatus.adultCount;
    final int dependents = retirement.lifePlanWithPlannedResidences
        .dependentsIn(year);
    final double knownPremium =
        retirement.assumptions.marketplacePremiumMonthlyDollars * 12.0;
    final int knownAge = retirement.currentAge!;
    return MarketplaceCoverage(
      householdSize: adults + dependents,
      benchmarkPremiumAnnual:
          adults *
              MarketplacePremiums.adultPremiumAt(
                age,
                knownPremium: knownPremium,
                knownAge: knownAge,
              ) +
          dependents *
              MarketplacePremiums.childPremium(
                knownPremium: knownPremium,
                knownAge: knownAge,
              ),
    );
  }
}
