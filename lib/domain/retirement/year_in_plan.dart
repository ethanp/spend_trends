import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// What the past year's money means for the plan, on today's balances and
/// assumptions. Spending amounts are non-housing, per year, today's dollars.
class const YearInPlan({
  /// Null when no retirement age lasts.
  required final int? fireAge,

  /// The FIRE age had the year before's money flows continued instead; null
  /// when the history does not cover that year or no age lasts.
  final int? fireAgeOnYearBefore,

  /// How much more could be spent each year and still retire at [fireAge].
  final int? spendingRoomDollars,

  /// How much less would have to be spent each year to retire a year before
  /// [fireAge]; null when that is not possible or already past.
  final int? cutForAYearSoonerDollars,
}) {
  /// Null without a birth date. Re-runs the retirement many times.
  static YearInPlan? of(
    Retirement retirement, {
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
    required List<Account> accounts,
  }) {
    final int? currentAge = retirement.currentAge;
    if (currentAge == null) return null;
    final int? fireAge = retirement.earliestRetirementAge;
    if (fireAge == null) return const YearInPlan(fireAge: null);
    int? mostSpendingFor(int age) => retirement.maximumSolventDollars(
      retirementAge: age,
      assumptionsForDollars: (annual) => retirement.assumptions.merged({
        'spendingOverrideAnnualDollars': annual,
      }),
    );
    final int spending = retirement.baseNonHousingSpendingAnnual.round();
    final int? most = mostSpendingFor(fireAge);
    final int? mostForAYearSooner = fireAge > currentAge
        ? mostSpendingFor(fireAge - 1)
        : null;
    return YearInPlan(
      fireAge: fireAge,
      fireAgeOnYearBefore: _fireAgeOnYearBefore(
        retirement,
        transactions: transactions,
        categories: categories,
        accounts: accounts,
      ),
      spendingRoomDollars: most == null || most < spending
          ? null
          : most - spending,
      cutForAYearSoonerDollars:
          mostForAYearSooner == null || mostForAYearSooner >= spending
          ? null
          : spending - mostForAYearSooner,
    );
  }

  static int? _fireAgeOnYearBefore(
    Retirement retirement, {
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
    required List<Account> accounts,
  }) {
    final DateTime today = retirement.start.today;
    final CalendarDay yearBeforeStarts = today.calendarDay.plusDays(-729);
    if (!transactions.any(
      (transaction) => !yearBeforeStarts.isBefore(transaction.postedDay),
    )) {
      return null;
    }
    final yearBefore = RetirementStartingPoint.from(
      today: today.calendarDay.plusDays(-365).localMidnight,
      accounts: accounts,
      ownedAssets: const [],
      transactions: transactions,
      categories: categories,
    );
    return Retirement(
      start: retirement.start.withFlowsOf(yearBefore),
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions,
    ).earliestRetirementAge;
  }
}
