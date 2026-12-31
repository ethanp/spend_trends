import 'dart:async';
import 'dart:isolate';

import 'package:clock/clock.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final comparisonTodayProvider = Provider<CalendarDay>((ref) {
  final DateTime now = clock.now();
  final CalendarDay today = now.calendarDay;
  final timer = Timer(
    today.plusDays(1).localMidnight.difference(now),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return today;
});

/// Where "now" falls for comparisons. Ending on the calendar date would leave
/// every default comparison short of history until the next bank refresh.
final comparisonThroughProvider = Provider<CalendarDay>((ref) {
  final CalendarDay today = ref.watch(comparisonTodayProvider);
  return SpendingComparison.coveredThrough(
        today,
        ref.watch(transactionsListProvider).value ?? const [],
        ref.watch(accountsMapProvider).value?.values ?? const [],
      ) ??
      today;
});

final comparisonPeriodsProvider =
    NotifierProvider<ComparisonPeriodsNotifier, ComparisonPeriods>(
      ComparisonPeriodsNotifier.new,
    );

/// Default periods roll forward as history does. An explicit choice stays
/// fixed across tab switches and refreshes until the user resets it.
class ComparisonPeriodsNotifier() extends Notifier<ComparisonPeriods> {
  ComparisonPeriods? _selection;

  @override
  ComparisonPeriods build() =>
      _selection ??
      ComparisonPeriods.endingOn(ref.watch(comparisonThroughProvider));

  void select(ComparisonPeriods periods) {
    _selection = periods;
    state = periods;
  }

  void reset() {
    _selection = null;
    ref.invalidateSelf();
  }
}

final spendingComparisonProvider = FutureProvider<SpendingComparison>((
  ref,
) async {
  final ComparisonPeriods periods = ref.watch(comparisonPeriodsProvider);
  final CalendarDay today = ref.watch(comparisonTodayProvider);
  final (
    List<BankTransaction> transactions,
    List<SpendCategory> categories,
    Map<String, Account> accounts,
    List<AccountBalanceSnapshot> balanceSnapshots,
    List<LifeEvent> lifeEvents,
  ) = await (
    ref.watch(transactionsListProvider.future),
    ref.watch(categoriesListProvider.future),
    ref.watch(accountsMapProvider.future),
    ref.watch(accountBalanceSnapshotsProvider.future),
    ref.watch(lifeEventsProvider.future),
  ).wait;
  return Isolate.run(
    () => SpendingComparison.from(
      today: today,
      periods: periods,
      transactions: transactions,
      categories: categories,
      accounts: accounts.values.toList(),
      balanceSnapshots: balanceSnapshots,
      lifeEvents: lifeEvents,
    ),
  );
});
