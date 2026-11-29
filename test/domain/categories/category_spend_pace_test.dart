import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/categories/category_spend_pace.dart';
import 'package:spend_trends/domain/transactions/transaction.dart';

void main() {
  final now = DateTime(2026, 11, 1, 12);
  const dining = SpendCategory(
    id: 'cat_dining',
    name: 'Dining',
    sortOrder: 0,
    archived: false,
  );

  BankTransaction diningSpend(
    DateTime postedAt,
    int dollars, {
    bool excluded = false,
  }) => BankTransaction(
    id: 'txn_${postedAt.millisecondsSinceEpoch}',
    accountId: 'acct',
    externalId: 'ext_${postedAt.millisecondsSinceEpoch}',
    postedAtMillis: postedAt.millisecondsSinceEpoch,
    amountCents: -dollars * 100,
    rawDescription: 'Dinner',
    normalizedMerchant: 'Dinner',
    pending: false,
    categoryId: dining.id,
    excludedFromLifestyleCosts: excluded,
  );

  test('each window averages only the spend inside it, per month', () {
    final CategorySpendPace diningPace = CategorySpendPaces.forCategories(
      now: now,
      transactions: [
        diningSpend(DateTime(2026, 10, 15), 300),
        diningSpend(DateTime(2026, 3, 1), 600),
        diningSpend(DateTime(2025, 3, 1), 1200),
      ],
      categories: const [dining],
      accounts: const [],
      balanceSnapshots: const [],
      lifeEvents: const [],
    ).paces.single;

    expect(diningPace.monthlyCents(CategorySpendWindow.threeMonths), 10027);
    expect(diningPace.monthlyCents(CategorySpendWindow.sixMonths), 4986);
    expect(diningPace.monthlyCents(CategorySpendWindow.oneYear), 7500);
    expect(diningPace.monthlyCents(CategorySpendWindow.twoYears), 8750);
  });

  test('rows excluded from lifestyle costs and refunds follow Trends', () {
    final excludedClosing = diningSpend(
      DateTime(2026, 10, 15),
      1200,
      excluded: true,
    );
    final refund = diningSpend(DateTime(2026, 10, 16), -300);
    final CategorySpendPaces paces = CategorySpendPaces.forCategories(
      now: now,
      transactions: [
        diningSpend(DateTime(2026, 10, 15), 900),
        excludedClosing,
        refund,
      ],
      categories: const [dining],
      accounts: const [],
      balanceSnapshots: const [],
      lifeEvents: const [],
    );

    expect(
      paces.paces.single.monthlyCents(CategorySpendWindow.oneYear),
      CategorySpendPaces.forCategories(
        now: now,
        transactions: [diningSpend(DateTime(2026, 10, 15), 600)],
        categories: const [dining],
        accounts: const [],
        balanceSnapshots: const [],
        lifeEvents: const [],
      ).paces.single.monthlyCents(CategorySpendWindow.oneYear),
    );
    expect(
      paces.excludedFromLifestyleMonthlyCents(CategorySpendWindow.oneYear),
      greaterThan(0),
    );
  });

  test('a category with no spend reads zero in every window', () {
    final CategorySpendPace diningPace = CategorySpendPaces.forCategories(
      now: now,
      transactions: const [],
      categories: const [dining],
      accounts: const [],
      balanceSnapshots: const [],
      lifeEvents: const [],
    ).paces.single;

    for (final window in CategorySpendWindow.values) {
      expect(diningPace.monthlyCents(window), 0);
    }
  });
}
