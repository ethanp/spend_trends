import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../domain/trends/dining_household.dart';

void main() {
  test(
    'selection survives a refresh and reset returns to the rolling year',
    () async {
      const household = DiningHousehold.trip;
      CalendarDay today = household.today.calendarDay;
      final container = ProviderContainer.test(
        overrides: [
          comparisonTodayProvider.overrideWith((ref) => today),
          transactionsListProvider.overrideWith(
            (ref) async => household.transactions,
          ),
          categoriesListProvider.overrideWith(
            (ref) async => household.categories,
          ),
          accountsMapProvider.overrideWith(
            (ref) async => {
              for (final account in household.accounts) account.id: account,
            },
          ),
          accountBalanceSnapshotsProvider.overrideWith((ref) async => const []),
          lifeEventsProvider.overrideWith((ref) async => household.lifeEvents),
        ],
      );

      final SpendingComparison initial = await container.read(
        spendingComparisonProvider.future,
      );
      expect(initial.lifestyleChangeCents, 180000);
      final ComparisonPeriodsNotifier selection = container.read(
        comparisonPeriodsProvider.notifier,
      );
      selection.select(
        ComparisonPeriods.around(household.lifeEvents.last, days: 30),
      );
      final SpendingComparison trip = await container.read(
        spendingComparisonProvider.future,
      );
      expect(trip.earlier.period.days, 30);
      expect(trip.later.period.firstDay.isoDate, '2026-08-09');
      expect(
        trip.categories.singleWhere((c) => c.name == 'Dining').changeCents,
        240000,
      );

      today = today.plusDays(1);
      container.invalidate(comparisonTodayProvider);
      container.invalidate(transactionsListProvider);
      final SpendingComparison refreshed = await container.read(
        spendingComparisonProvider.future,
      );
      expect(refreshed.later.period.firstDay.isoDate, '2026-08-09');
      selection.reset();
      final SpendingComparison rolling = await container.read(
        spendingComparisonProvider.future,
      );
      expect(rolling.later.period.days, 365);
      // A day without new data does not push the default past its history.
      expect(rolling.later.period.lastDay, household.today.calendarDay);
      expect(rolling.canCompare, isTrue);
      expect(rolling.staleSince, household.today.calendarDay);
    },
  );
}
