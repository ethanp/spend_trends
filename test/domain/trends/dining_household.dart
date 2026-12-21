import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_kind.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';

/// Two full 365-day periods, December 2024 through November 2026.
enum DiningHousehold() {
  trip,
  monthly;

  DateTime get today => DateTime(2026, 11, 30);

  List<Account> get accounts => const [
    Account(
      id: 'checking',
      externalId: 'checking',
      name: 'Checking',
      currency: 'USD',
      balanceCents: 1250000,
      status: AccountStatus.ok,
      kind: AccountKind.checking,
    ),
  ];

  List<SpendCategory> get categories => [
    for (final category in SpecialCategory.values) category.asSpendCategory(),
    const SpendCategory(
      id: 'cat_dining',
      name: 'Dining',
      sortOrder: 1,
      archived: false,
      consciousSpendingArea: ConsciousSpendingArea.guiltFree,
    ),
    const SpendCategory(
      id: 'cat_groceries',
      name: 'Groceries',
      sortOrder: 2,
      archived: false,
      consciousSpendingArea: ConsciousSpendingArea.fixedCosts,
    ),
    const SpendCategory(
      id: 'cat_transit',
      name: 'Transportation',
      sortOrder: 4,
      archived: false,
      consciousSpendingArea: ConsciousSpendingArea.fixedCosts,
    ),
  ];

  List<LifeEvent> get lifeEvents => [
    Rental(
      id: 'lease',
      title: 'City apartment',
      startedOn: DateTime(2024, 12),
      monthlyRent: 2200,
    ),
    Job(
      id: 'job',
      title: 'New job',
      startedOn: DateTime(2025, 12),
      takeHomeSalaryAnnual: 96000,
      takeHomeBonusAnnual: 0,
    ),
    if (this == trip)
      Milestone(
        id: 'trip',
        title: 'Coast trip',
        startedOn: DateTime(2026, 8, 9),
        endedOn: DateTime(2026, 8, 14),
      ),
  ];

  List<BankTransaction> get transactions {
    final activity = <BankTransaction>[];
    for (var month = 0; month < 24; month++) {
      final DateTime first = DateTime(2024, 12 + month);
      final DateTime last = DateTime(2024, 13 + month, 0);
      final bool secondYear = month >= 12;
      void post(int day, int dollars, String categoryId, String merchant) {
        final String id = '${first.yearMonthKey}-$day-$merchant';
        activity.add(
          BankTransaction(
            id: id,
            accountId: 'checking',
            externalId: id,
            postedAtMillis: DateTime(
              first.year,
              first.month,
              day,
            ).millisecondsSinceEpoch,
            amountCents: dollars * 100,
            rawDescription: merchant,
            normalizedMerchant: merchant,
            pending: false,
            categoryId: categoryId,
          ),
        );
      }

      post(1, secondYear ? 8000 : 7500, SpecialCategory.income.id, 'Payroll');
      post(2, -2200, SpecialCategory.housing.id, 'Monthly rent');
      post(5, -1000, SpecialCategory.investments.id, 'Brokerage deposit');
      post(7, -100, 'cat_dining', 'Oak Street Cafe');
      post(17, -(500 + month % 3 * 50), 'cat_groceries', 'Central Market');
      post(last.day, secondYear ? -150 : -200, 'cat_transit', 'Train pass');
      if (!secondYear) continue;
      if (this == monthly) {
        post(12, -100, 'cat_dining', 'Orchard Kitchen');
        post(23, -100, 'cat_dining', 'Elm Street Bistro');
      } else if (first.month == 8) {
        for (var day = 9; day <= 14; day++) {
          post(day, -400, 'cat_dining', 'Coast trip · Harbor Grill');
        }
      }
    }
    return activity..sort(
      (left, right) => right.postedAtMillis.compareTo(left.postedAtMillis),
    );
  }

  SpendingComparison get comparison => SpendingComparison.from(
    today: today.calendarDay,
    periods: ComparisonPeriods.endingOn(today.calendarDay),
    transactions: transactions,
    categories: categories,
    accounts: accounts,
    balanceSnapshots: const [],
    lifeEvents: lifeEvents,
  );
}
