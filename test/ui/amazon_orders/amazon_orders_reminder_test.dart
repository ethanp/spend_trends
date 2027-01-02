import 'package:clock/clock.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/testing.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/simplefin_pull_history.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/amazon_orders/amazon_order_reading_provider.dart';
import 'package:finances/ui/amazon_orders/amazon_orders_reminder.dart';
import 'package:finances/ui/banks/connection_status.dart';
import 'package:finances/ui/finance_navigation.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ethan_utils/ethan_utils.dart';

import '../../domain/trends/dining_household.dart';

const _household = DiningHousehold.trip;
final _macWindow = EScreenFixture.macWindow(width: 1200, height: 800);

void main() {
  setUpAll(() => dotenv.loadFromString(envString: '', isOptional: true));

  testWidgetsAtScreenshotMoment(
    'signed out: Activity, More and Banks say what to do',
    (tester) => _showFinances(
      tester,
      latestOutcome: AmazonOrderReadOutcome.signedOut,
      body: (rendered) async {
        await tester.tap(find.text('Activity'));
        await rendered.settle();
        expect(find.textContaining('Amazon needs sign-in'), findsOneWidget);
        expect(find.textContaining('press Read now'), findsOneWidget);
        await rendered.capture('reminder_activity');

        await tester.tap(find.text('More'));
        await rendered.settle();
        expect(find.text('Amazon needs sign-in'), findsOneWidget);
        await rendered.capture('reminder_more');

        await tester.tap(find.text('Banks'));
        await rendered.settle();
        expect(find.textContaining('press Read now'), findsOneWidget);
        await rendered.capture('reminder_banks');
      },
    ),
  );

  testWidgetsAtScreenshotMoment(
    'robot check: Activity and Banks say to complete it',
    (tester) => _showFinances(
      tester,
      latestOutcome: AmazonOrderReadOutcome.robotCheck,
      body: (rendered) async {
        await tester.tap(find.text('Activity'));
        await rendered.settle();
        expect(find.textContaining('complete the check'), findsOneWidget);
        await rendered.capture('robot_check_activity');
        await tester.tap(find.text('More'));
        await rendered.settle();
        await rendered.capture('robot_check_more');
        await tester.tap(find.text('Banks'));
        await rendered.settle();
        expect(find.textContaining('complete the check'), findsOneWidget);
        await rendered.capture('robot_check_banks');
      },
    ),
  );

  testWidgetsAtScreenshotMoment(
    'while reading works only Banks mentions it',
    (tester) => _showFinances(
      tester,
      latestOutcome: AmazonOrderReadOutcome.read,
      body: (rendered) async {
        await tester.tap(find.text('Activity'));
        await rendered.settle();
        expect(find.textContaining('Amazon'), findsNothing);
        expect(tester.getSize(find.byType(AmazonOrdersReminder)).height, 0);
        await tester.tap(find.text('More'));
        await rendered.settle();
        await tester.tap(find.text('Banks'));
        await rendered.settle();
        expect(find.text('Read from Amazon 3h ago'), findsOneWidget);
        await rendered.capture('orders_read_banks');
      },
    ),
  );

  testWidgetsAtScreenshotMoment(
    'the Mac window shows the reminder beside the sidebar',
    (tester) => _showFinances(
      tester,
      screen: _macWindow,
      latestOutcome: AmazonOrderReadOutcome.signedOut,
      body: (rendered) async {
        await tester.tap(find.text('Activity'));
        await rendered.settle();
        expect(find.textContaining('Amazon needs sign-in'), findsOneWidget);
        await rendered.capture('reminder_activity_mac');
        await tester.tap(find.text('Banks'));
        await rendered.settle();
        expect(find.textContaining('Amazon needs sign-in'), findsOneWidget);
        await rendered.capture('reminder_banks_mac');
      },
    ),
  );
}

Future<void> _showFinances(
  WidgetTester tester, {
  required AmazonOrderReadOutcome latestOutcome,
  required Future<void> Function(ERenderedScreen rendered) body,
  EScreenFixture screen = EScreenFixture.ethansIphone,
}) {
  final goodRead = AmazonOrderRead(
    finishedAt: clock.now().subtract(
      latestOutcome == AmazonOrderReadOutcome.read
          ? const Duration(hours: 3)
          : const Duration(days: 6),
    ),
    outcome: AmazonOrderReadOutcome.read,
  );
  return ERenderedScreen.show(
    tester,
    screen: screen,
    home: const FinanceNavigation(),
    wrapApp: (app) => ProviderScope(
      retry: (_, _) => null,
      overrides: [
        amazonOrderReadingProvider.overrideWith(
          (ref) async => AmazonOrderReading(
            latestRead: latestOutcome == AmazonOrderReadOutcome.read
                ? goodRead
                : AmazonOrderRead(
                    finishedAt: clock.now(),
                    outcome: latestOutcome,
                  ),
            latestGoodRead: goodRead,
            now: clock.now(),
          ),
        ),
        ownedAssetsListProvider.overrideWith((ref) async => const []),
        simpleFinPullHistoryListProvider.overrideWith((ref) async => const []),
        comparisonTodayProvider.overrideWithValue(_household.today.calendarDay),
        transactionsListProvider.overrideWith(
          (ref) async => _household.transactions,
        ),
        categoriesListProvider.overrideWith(
          (ref) async => _household.categories,
        ),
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
            errors: const [],
            lastSyncedAt: clock.now().subtract(const Duration(hours: 2)),
          ),
        ),
        activityBrowseDataProvider.overrideWith(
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
    ),
    body: body,
  );
}
