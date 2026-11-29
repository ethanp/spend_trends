import 'package:ethan_utils/ethan_utils.dart';
import 'package:spend_trends/domain/accounts/account.dart';
import 'package:spend_trends/domain/accounts/account_balance_snapshot.dart';
import 'package:spend_trends/domain/accounts/mortgage_principal.dart';
import 'package:spend_trends/domain/categories/cash_flow_breakdown.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/categories/special_category.dart';
import 'package:spend_trends/domain/transactions/transaction.dart';
import 'package:spend_trends/domain/trends/hann_annual_pace_kernel.dart';

/// Trailing windows a category's spend is averaged over, longest first.
enum CategorySpendWindow({
  required final int days,
  required final String label,
}) {
  twoYears(days: 730, label: '2y'),
  oneYear(days: 365, label: '1y'),
  sixMonths(days: 183, label: '6mo'),
  threeMonths(days: 91, label: '3mo'),
}

/// One category's average monthly lifestyle spend over each
/// [CategorySpendWindow] ending today. Counts spending the same way the
/// Trends three numbers do ([CashFlowBreakdown]): refunds net against their
/// category, rows excluded from lifestyle costs are left out, and mortgage
/// principal comes off Housing (it builds home equity, so Trends counts it
/// as Investments). A window reaching before chart history averages only the
/// days it covers.
class const CategorySpendPace({
  required final String categoryId,
  required final String categoryName,
  required final Map<CategorySpendWindow, int> monthlyCentsByWindow,
}) {
  int monthlyCents(CategorySpendWindow window) =>
      monthlyCentsByWindow[window] ?? 0;

  /// The pace yearly spending totals and ranking read.
  int get oneYearAnnualCents => monthlyCents(CategorySpendWindow.oneYear) * 12;
}

/// Every spend category's [CategorySpendPace], plus the monthly spending its
/// rule excludes from lifestyle costs, which belongs to no category's pace.
class const CategorySpendPaces({
  required final List<CategorySpendPace> paces,
  required final Map<CategorySpendWindow, int>
  excludedFromLifestyleMonthlyCentsByWindow,
}) {
  int excludedFromLifestyleMonthlyCents(CategorySpendWindow window) =>
      excludedFromLifestyleMonthlyCentsByWindow[window] ?? 0;

  static const none = CategorySpendPaces(
    paces: [],
    excludedFromLifestyleMonthlyCentsByWindow: {},
  );

  factory forCategories({
    required DateTime now,
    required List<BankTransaction> transactions,
    required List<SpendCategory> categories,
    required List<Account> accounts,
    required List<AccountBalanceSnapshot> balanceSnapshots,
    required List<LifeEvent> lifeEvents,
  }) {
    final DateTime today = now.startOfDay;
    final int nowMillis = now.millisecondsSinceEpoch;
    final cashFlowBreakdown = CashFlowBreakdown(
      categories: categories,
      accounts: accounts,
    );
    final mortgagePrincipal = MortgagePrincipal.from(
      through: today.calendarDay,
      accounts: accounts,
      balanceSnapshots: balanceSnapshots,
      transactions: transactions,
      lifeEvents: lifeEvents,
    );
    final windowTallies = CategorySpendWindow.values.mapL(
      (window) => _WindowTally(window: window, today: today),
    );

    for (final transaction in transactions) {
      if (transaction.postedAtMillis >= nowMillis) continue;
      final String? categoryId = transaction.categoryId;
      if (categoryId == null || SpecialCategory.isFlowId(categoryId)) continue;
      final CashFlowContribution contribution = cashFlowBreakdown
          .contributionOf(transaction);
      for (final windowTally in windowTallies) {
        if (windowTally.covers(transaction.postedAtMillis)) {
          windowTally.addSpend(categoryId, contribution);
        }
      }
    }
    for (final payment in mortgagePrincipal.payments) {
      for (final windowTally in windowTallies) {
        if (windowTally.covers(
          payment.day.localMidnight.millisecondsSinceEpoch,
        )) {
          windowTally.addMortgagePrincipal(payment);
        }
      }
    }

    return CategorySpendPaces(
      paces: [
        for (final category in categories)
          if (!category.isFlow)
            CategorySpendPace(
              categoryId: category.id,
              categoryName: category.name,
              monthlyCentsByWindow: {
                for (final windowTally in windowTallies)
                  if (windowTally.lifestyleCentsByCategoryId[category.id] !=
                      null)
                    windowTally.window: windowTally.monthlyCents(
                      windowTally.lifestyleCentsByCategoryId[category.id]!,
                    ),
              },
            ),
      ],
      excludedFromLifestyleMonthlyCentsByWindow: {
        for (final windowTally in windowTallies)
          windowTally.window: windowTally.monthlyCents(
            windowTally.excludedFromLifestyleCents,
          ),
      },
    );
  }
}

/// Running totals for one window while transactions and mortgage principal
/// are read.
class _WindowTally({
  required final CategorySpendWindow window,
  required final DateTime today,
}) {
  /// Chart history is shorter than the longest windows.
  late final DateTime firstDay = _firstDay();
  final Map<String, int> lifestyleCentsByCategoryId = {};
  int excludedFromLifestyleCents = 0;

  DateTime _firstDay() {
    final DateTime fullWindowStart = today.shiftedByDays(-(window.days - 1));
    final DateTime historyStart =
        BankTransaction.completeHistoryStart.startOfDay;
    return fullWindowStart.isBefore(historyStart)
        ? historyStart
        : fullWindowStart;
  }

  bool covers(int postedAtMillis) =>
      postedAtMillis >= firstDay.millisecondsSinceEpoch;

  void addSpend(String categoryId, CashFlowContribution contribution) {
    excludedFromLifestyleCents += contribution.excludedFromLifestyleCents;
    lifestyleCentsByCategoryId.update(
      categoryId,
      (priorCents) => priorCents + contribution.lifestyleSpendingCents,
      ifAbsent: () => contribution.lifestyleSpendingCents,
    );
  }

  /// Principal leaves what its payment filled: Housing, or excluded spending
  /// during a home overlap.
  void addMortgagePrincipal(MortgagePrincipalPayment payment) {
    if (payment.isHomeOverlap) {
      excludedFromLifestyleCents -= payment.cents;
      return;
    }
    lifestyleCentsByCategoryId.update(
      SpecialCategory.housing.id,
      (priorCents) => priorCents - payment.cents,
      ifAbsent: () => -payment.cents,
    );
  }

  int monthlyCents(int windowCents) {
    final int coveredDays = today.difference(firstDay).inDays + 1;
    return (windowCents *
            HannAnnualPaceKernel.defaultYearDays /
            coveredDays /
            12)
        .round();
  }
}
