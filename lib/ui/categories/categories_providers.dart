import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/accounts/account.dart';
import 'package:spend_trends/domain/accounts/account_balance_snapshot.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/categories/category_spend_pace.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/transactions/transaction.dart';
import 'package:spend_trends/data/repositories/categories_repository.dart';
import 'package:spend_trends/data/repositories/transactions_repository.dart';
import 'package:spend_trends/data/repositories/accounts_repository.dart';
import 'package:spend_trends/data/repositories/account_balance_snapshots_repository.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';

final categorySpendPacesProvider = FutureProvider<CategorySpendPaces>((
  ref,
) async {
  final List<BankTransaction> transactions = await ref.watch(
    transactionsListProvider.future,
  );
  final List<SpendCategory> categories = await ref.watch(
    categoriesListProvider.future,
  );
  final List<Account> accounts = (await ref.watch(accountsMapProvider.future))
      .values
      .toList();
  final List<AccountBalanceSnapshot> balanceSnapshots = await ref.watch(
    accountBalanceSnapshotsProvider.future,
  );
  final List<LifeEvent> lifeEvents = await ref.watch(lifeEventsProvider.future);
  return CategorySpendPaces.forCategories(
    now: DateTime.now(),
    transactions: transactions,
    categories: categories,
    accounts: accounts,
    balanceSnapshots: balanceSnapshots,
    lifeEvents: lifeEvents,
  );
});
