import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/category_spend_pace.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';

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
    now: clock.now(),
    transactions: transactions,
    categories: categories,
    accounts: accounts,
    balanceSnapshots: balanceSnapshots,
    lifeEvents: lifeEvents,
  );
});
