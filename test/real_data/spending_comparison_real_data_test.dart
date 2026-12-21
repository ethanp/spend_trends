import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/sync/powersync_schema.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final RealDataSnapshot snapshot = RealDataSnapshot.ofPackageUnderTest();
  late SpendingComparison comparison;
  late SpendingComparison endingToday;
  late RetirementStartingPoint startingPoint;

  setUpAll(() async {
    if (snapshot.skipReasonUntilExported != null) return;
    final database = await snapshot.openWith(financesSchema);
    final List<BankTransaction> transactions = await TransactionsRepository(
      database,
    ).listAll();
    final List<SpendCategory> categories = await CategoriesRepository(
      database,
    ).listAll();
    final List<Account> accounts = await AccountsRepository(
      database,
    ).listAccounts();
    final DateTime today = snapshot.exportedAt.toLocal();
    final balanceSnapshots = await AccountBalanceSnapshotsRepository(
      database,
    ).listAll();
    final lifeEvents = await LifeEventsRepository(database).listNewestFirst();
    SpendingComparison endingOn(CalendarDay lastDay) => SpendingComparison.from(
      today: today.calendarDay,
      periods: ComparisonPeriods.endingOn(lastDay),
      transactions: transactions,
      categories: categories,
      accounts: accounts,
      balanceSnapshots: balanceSnapshots,
      lifeEvents: lifeEvents,
    );
    comparison = endingOn(
      SpendingComparison.coveredThrough(
        today.calendarDay,
        transactions,
        accounts,
      )!,
    );
    endingToday = endingOn(today.calendarDay);
    startingPoint = RetirementStartingPoint.from(
      today: today,
      transactions: transactions,
      categories: categories,
      accounts: accounts,
      ownedAssets: const [],
    );
    await database.close();
    // Dates only, never amounts: why changes are or are not shown.
    printOnFailure(comparison.coverageWarnings.join(' '));
    // ignore: avoid_print
    print('Coverage warnings: ${comparison.coverageWarnings}');
  });

  test('each period reconciles to the cent', () {
    for (final SpendingTotals totals in [comparison.earlier, comparison.later]) {
      expect(
        totals.spendingCents,
        totals.lifestyleCents + totals.excludedCents + totals.principalCents,
      );
      expect(
        comparison.history
            .where((entry) => totals.period.contains(entry.day))
            .fold<int>(0, (sum, entry) => sum + entry.lifestyleCents),
        totals.lifestyleCents,
      );
    }
    for (final (SpendingTotals totals, int Function(CategoryChange) cents) in [
      (comparison.earlier, (change) => change.earlier.lifestyleCents),
      (comparison.later, (change) => change.later.lifestyleCents),
    ]) {
      expect(
        comparison.categories.fold<int>(0, (sum, c) => sum + cents(c)),
        totals.lifestyleCents,
      );
    }
  }, skip: snapshot.skipReasonUntilExported);

  test('Plan starts from the year ending today, leaving out housing', () {
    final int nonHousingCents = endingToday.categories
        .where((change) => !SpecialCategory.isHousingId(change.categoryId))
        .fold(0, (sum, change) => sum + change.later.lifestyleCents);
    expect(
      (startingPoint.nonHousingSpendingAnnual * 100).round(),
      nonHousingCents,
    );
  }, skip: snapshot.skipReasonUntilExported);
}
