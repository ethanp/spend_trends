import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/accounts/mortgage_principal.dart';
import 'package:finances/domain/categories/cash_flow_breakdown.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';

part 'comparison_periods.dart';
part 'spending_history.dart';

/// Actual postings in each period. Unreliable history leaves the observed
/// totals inspectable, but changes are unknown and categories rank by cost.
class SpendingComparison._({
  required final CalendarDay asOf,
  required final CalendarDay? historyStart,
  required final CalendarDay? historyEnd,
  required final ComparisonPeriods periods,
  required final SpendingTotals earlier,
  required final SpendingTotals later,
  required final List<DailySpending> history,
  required final List<String> coverageWarnings,
  required final List<CategoryChange> categories,
}) {
  factory from({
    required CalendarDay today,
    required ComparisonPeriods periods,
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
    required List<Account> accounts,
    required List<AccountBalanceSnapshot> balanceSnapshots,
    required List<LifeEvent> lifeEvents,
  }) {
    final history = _SpendingHistory(
      today: today,
      periods: periods,
      accounts: accounts,
      categories: categories,
    );
    for (final transaction in transactions) {
      history.record(transaction);
    }
    final principal = MortgagePrincipal.from(
      through: today,
      accounts: accounts,
      balanceSnapshots: balanceSnapshots,
      transactions: transactions,
      lifeEvents: lifeEvents,
    );
    for (final payment in principal.payments) {
      history.recordPrincipal(payment);
    }
    final List<String> warnings = history.coverageWarnings;
    return SpendingComparison._(
      asOf: today,
      historyStart: history.historyStart,
      historyEnd: history.historyEnd,
      periods: periods,
      earlier: SpendingTotals._(history.earlier),
      later: SpendingTotals._(history.later),
      history: List.unmodifiable(history.lifestyle),
      coverageWarnings: List.unmodifiable(warnings),
      categories: history.rankedCategories(canCompare: warnings.isEmpty),
    );
  }

  /// The last day up to [today] that history speaks for: the newest posting,
  /// or a later successful refresh of an account that has postings, which
  /// confirms the quiet days in between. Null without any history.
  static CalendarDay? coveredThrough(
    CalendarDay today,
    Iterable<BankTransaction> transactions,
    Iterable<Account> accounts,
  ) {
    CalendarDay? end;
    final postingAccountIds = <String>{};
    for (final transaction in transactions) {
      final CalendarDay day = transaction.postedDay;
      if (day.isAfter(today)) continue;
      postingAccountIds.add(transaction.accountId);
      if (end == null || day.isAfter(end)) end = day;
    }
    if (end == null) return null;
    for (final account in accounts) {
      final CalendarDay? refreshed = account.lastSyncedAt?.calendarDay;
      if (refreshed != null &&
          account.status == AccountStatus.ok &&
          postingAccountIds.contains(account.id) &&
          refreshed.isAfter(end!) &&
          !refreshed.isAfter(today)) {
        end = refreshed;
      }
    }
    return end;
  }

  /// Set when history stops short of [asOf], so screens can say how old the
  /// newest data is.
  CalendarDay? get staleSince =>
      historyEnd != null && historyEnd!.isBefore(asOf) ? historyEnd : null;

  bool get canCompare => coverageWarnings.isEmpty;

  bool get usesAnnualRate => periods.usesAnnualRate;

  int? get lifestyleChangeCents =>
      changeCents(earlier.lifestyleCents, later.lifestyleCents);

  int? get annualLifestyleChangeCents => canCompare
      ? later.annualLifestyleCents - earlier.annualLifestyleCents
      : null;

  /// Unequal windows compare at the same 365-day rate. Equal windows use
  /// the observed totals, even for intervals shorter than a year.
  int? changeCents(int earlierCents, int laterCents) =>
      canCompare ? periods._change(earlierCents, laterCents) : null;
}

/// Principal builds equity, including principal on overlapping homes. It
/// stays in cash spending and moves to investments in the allocation of pay.
class SpendingTotals._(_PeriodActivity activity) {
  final SpendingPeriod period = activity.period;
  final int takeHomeCents = activity.tally.takeHomeCents;
  final int payrollContributionCents = activity.tally.payrollContributionCents;
  final int transferCents = activity.tally.transferCents;
  final int spendingCents = activity.tally.spendingCents;
  final int excludedCents = activity.tally.excludedFromLifestyleCents;
  final int principalCents = activity.tally.mortgagePrincipalCents;
  final int investmentCents = activity.tally.investmentCents;
  final int unclassifiedCents = activity.tally.unclassifiedCents;
  final List<BankTransaction> transactions = List.unmodifiable(
    activity.transactions,
  );
  final List<BankTransaction> excludedTransactions = List.unmodifiable(
    activity.excluded,
  );
  final List<MortgagePrincipalPayment> principalPayments = List.unmodifiable(
    activity.principalPayments,
  );

  int get payCents => takeHomeCents + payrollContributionCents;
  int get lifestyleCents => spendingCents - excludedCents - principalCents;
  int get annualLifestyleCents => period.annualCents(lifestyleCents);
  int get savingsCents =>
      payCents - lifestyleCents - excludedCents - investmentCents;
}

class CategoryChange._({
  required final String? categoryId,
  required final String name,
  required final CategorySpending earlier,
  required final CategorySpending later,
  required final int? changeCents,
}) {
  int? get annualChangeCents => changeCents == null
      ? null
      : later.annualLifestyleCents - earlier.annualLifestyleCents;

  static int _byMagnitude(CategoryChange left, CategoryChange right) {
    final int magnitude = (right.changeCents ?? right.later.lifestyleCents)
        .abs()
        .compareTo((left.changeCents ?? left.later.lifestyleCents).abs());
    return magnitude != 0 ? magnitude : left.name.compareTo(right.name);
  }
}

/// Counts distinct charges, never visits. Refunds are positive amounts that
/// reduce net cost. Only Housing can have a principal adjustment.
class CategorySpending._({
  required final SpendingPeriod period,
  required final List<BankTransaction> transactions,
  required final int purchaseCount,
  required final int purchaseCents,
  required final int refundCents,
  required final int principalCents,
}) {
  factory _in(_PeriodActivity activity, String? categoryId) {
    final List<BankTransaction> purchasesAndRefunds =
        activity.byCategory[categoryId] ?? const [];
    var purchaseCount = 0;
    var purchaseCents = 0;
    var refundCents = 0;
    for (final transaction in purchasesAndRefunds) {
      if (transaction.isOutflow) {
        purchaseCount++;
        purchaseCents -= transaction.amountCents;
      } else {
        refundCents += transaction.amountCents;
      }
    }
    return CategorySpending._(
      period: activity.period,
      transactions: List.unmodifiable(purchasesAndRefunds),
      purchaseCount: purchaseCount,
      purchaseCents: purchaseCents,
      refundCents: refundCents,
      principalCents: SpecialCategory.isHousingId(categoryId)
          ? activity.primaryHomePrincipalCents
          : 0,
    );
  }

  int get lifestyleCents => purchaseCents - refundCents - principalCents;

  /// Rounded across all categories so their sum equals the annual headline.
  late final int annualLifestyleCents;

  int? get averagePurchaseCents =>
      purchaseCount == 0 ? null : (purchaseCents / purchaseCount).round();
}
