import 'package:clock/clock.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/testing.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/banks/connection_status.dart';
import 'package:finances/ui/categories/categories_screen.dart';
import 'package:finances/ui/finance_navigation.dart';
import 'package:finances/ui/more/more_screen.dart';
import 'package:finances/ui/recurring/recurring_payments_screen.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/trends/dining_household.dart';

const _household = DiningHousehold.trip;

void main() {
  test('recurring payments come back from their isolate worked out', () async {
    final container = ProviderContainer(
      overrides: [
        comparisonTodayProvider.overrideWithValue(_household.today.calendarDay),
        activityBrowseDataProvider.overrideWith(
          (ref) async => ActivityBrowseData(
            transactions: _household.transactions,
            accounts: {
              for (final account in _household.accounts) account.id: account,
            },
            categories: const {},
            rules: const [],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(
      recurringPaymentsProvider.future,
      (_, _) {},
    );
    final RecurringPayments found = await subscription.read();
    expect(found.bills, hasLength(4));
    expect(found.monthlyCents, 305000);
  });

  setUpAll(() => dotenv.loadFromString(envString: '', isOptional: true));

  testWidgetsAtScreenshotMoment(
    'each card says how its destination stands, and opens it',
    (tester) => _showMore(
      tester,
      body: (rendered) async {
        final RecurringPayments schedule = _recurring(_household.transactions);
        expect(find.text('4 payments'), findsOneWidget);
        expect(
          find.text('${formatCents(schedule.monthlyCents)} a month'),
          findsOneWidget,
        );
        expect(find.text('Updated 2h ago'), findsOneWidget);
        expect(
          find.text('${_household.categories.length} categories'),
          findsOneWidget,
        );
        await rendered.capture('more');

        await tester.tap(find.text('Recurring'));
        await rendered.settle();
        expect(find.byType(RecurringPaymentsScreen), findsOneWidget);
        expect(find.byType(MoreScreen), findsNothing);
        await rendered.capture('recurring_from_more');

        await tester.tap(find.byType(BackButton));
        await rendered.settle();
        expect(find.byType(MoreScreen), findsOneWidget);

        await tester.tap(find.text('Categories'));
        await rendered.settle();
        expect(find.byType(CategoriesScreen), findsOneWidget);
        await tester.tap(find.text('More'));
        await rendered.settle();
        expect(find.byType(MoreScreen), findsOneWidget);
      },
    ),
  );

  testWidgetsAtScreenshotMoment(
    'a refused bank sign-in and uncategorized charges stand out',
    (tester) => _showMore(
      tester,
      errors: const [
        SimpleFinError(
          code: 'con.auth',
          message: 'Connection to Example Bank may need attention',
        ),
      ],
      browseData: (ref) async => ActivityBrowseData(
        transactions: [
          ..._household.transactions,
          for (final day in [3, 9, 21]) _uncategorizedCharge(day),
        ],
        accounts: {
          for (final account in _household.accounts) account.id: account,
        },
        categories: const {},
        rules: const [],
      ),
      body: (rendered) async {
        expect(find.text('1 bank needs sign-in'), findsOneWidget);
        expect(find.text('3 uncategorized'), findsOneWidget);
        await rendered.capture('more_needs_attention');
      },
    ),
  );

  testWidgetsAtScreenshotMoment(
    'figures that are not there yet or cannot load leave the cards usable',
    (tester) => _showMore(
      tester,
      browseData: (ref) => Future.error(StateError('no database')),
      body: (rendered) async {
        expect(find.text('Could not load'), findsNWidgets(2));
        await rendered.capture('more_could_not_load');
      },
    ),
  );

  testWidgetsAtScreenshotMoment('the sidebar lists the destinations itself', (
    tester,
  ) async {
    await ERenderedScreen.show(
      tester,
      screen: EScreenFixture.macWindow(width: 960, height: 800),
      home: const FinanceNavigation(),
      wrapApp: (app) => _householdApp(app),
      body: (rendered) async {
        expect(find.text('More'), findsNothing);
        await tester.tap(find.text('Recurring'));
        await rendered.settle();
        expect(find.byType(RecurringPaymentsScreen), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
      },
    );
  });
}

RecurringPayments _recurring(List<BankTransaction> transactions) =>
    RecurringPayments(
      transactions: transactions,
      accounts: {
        for (final account in _household.accounts) account.id: account,
      },
      today: _household.today.calendarDay,
    );

/// A charge no rule has put in a category.
BankTransaction _uncategorizedCharge(int day) => BankTransaction(
  id: 'market_$day',
  accountId: 'checking',
  externalId: 'market_$day',
  postedAtMillis: DateTime(2026, 11, day).millisecondsSinceEpoch,
  amountCents: -1200 * day,
  rawDescription: 'Street market $day',
  normalizedMerchant: 'Street market $day',
  pending: false,
  categoryId: null,
);

Future<void> _showMore(
  WidgetTester tester, {
  required Future<void> Function(ERenderedScreen rendered) body,
  List<SimpleFinError> errors = const [],
  Future<ActivityBrowseData> Function(Ref ref)? browseData,
}) => ERenderedScreen.show(
  tester,
  home: const FinanceNavigation(),
  wrapApp: (app) => _householdApp(app, errors: errors, browseData: browseData),
  body: (rendered) async {
    await tester.tap(find.text('More'));
    await rendered.settle();
    await body(rendered);
  },
);

Widget _householdApp(
  Widget app, {
  List<SimpleFinError> errors = const [],
  Future<ActivityBrowseData> Function(Ref ref)? browseData,
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    comparisonTodayProvider.overrideWithValue(_household.today.calendarDay),
    transactionsListProvider.overrideWith(
      (ref) async => _household.transactions,
    ),
    categoriesListProvider.overrideWith((ref) async => _household.categories),
    accountsMapProvider.overrideWith(
      (ref) async => {
        for (final account in _household.accounts) account.id: account,
      },
    ),
    accountBalanceSnapshotsProvider.overrideWith((ref) async => const []),
    lifeEventsProvider.overrideWith((ref) async => _household.lifeEvents),
    connectionStatusProvider.overrideWith(
      (ref) async => ConnectionStatus(
        isConnected: true,
        fromEnv: false,
        accounts: _household.accounts,
        errors: errors,
        lastSyncedAt: clock.now().subtract(const Duration(hours: 2)),
      ),
    ),
    // Stands in for the isolate, which a test's fake clock does not wait for.
    recurringPaymentsProvider.overrideWith(
      (ref) async => _recurring(
        (await ref.watch(activityBrowseDataProvider.future)).transactions,
      ),
    ),
    activityBrowseDataProvider.overrideWith(
      browseData ??
          (ref) async => ActivityBrowseData(
            transactions: _household.transactions,
            accounts: {
              for (final account in _household.accounts) account.id: account,
            },
            categories: {
              for (final category in _household.categories)
                category.id: category,
            },
            rules: const [],
          ),
    ),
    syncStatusDetailsProvider.overrideWithValue(
      SyncStatusDetails(
        phase: SyncPhase.synced,
        caption: 'Synced',
        connected: true,
      ),
    ),
  ],
  child: app,
);
