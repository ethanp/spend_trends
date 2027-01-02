import 'package:clock/clock.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/imported_net_worth_days_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/spending_verdicts_repository.dart';
import 'package:finances/domain/retirement/year_in_plan.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/banks/connection_status.dart';
import 'package:finances/ui/finance_navigation.dart';
import 'package:finances/ui/life_events/life_event_comparison_screen.dart';
import 'package:finances/ui/life_events/life_timeline_down.dart';
import 'package:finances/ui/activity/activity_screen.dart';
import 'package:finances/ui/trends/category_comparison_detail.dart';
import 'package:finances/ui/retirement/retirement_chart_card.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:finances/domain/retirement/spending_preview.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:finances/ui/recurring/recurring_payments_screen.dart';
import 'package:finances/ui/trends/build_trends_charts.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:finances/ui/trends/trends_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/trends/dining_household.dart';

void main() {
  setUpAll(() async {
    await ETheme.loadAssetsForWidgetTests();
    dotenv.loadFromString(envString: '', isOptional: true);
  });

  testWidgetsAtScreenshotMoment(
    'A dining comparison survives Activity, a plan preview, and a window resize',
    (tester) async {
      EScreenFixture.ethansIphone.apply(tester);
      try {
        await tester.pumpWidget(
          const _HouseholdApp(household: DiningHousehold.trip),
        );
        await tester.pumpAndSettle();
        await _openDining(tester);
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(FinanceNavigation)),
        );
        final periods = container.read(comparisonPeriodsProvider);
        final baseline = container.read(retirementProvider).requireValue;
        final activity = find
            .descendant(
              of: find.byType(CategoryComparisonDetail),
              matching: find.text('View in Activity'),
            )
            .first;
        await Scrollable.ensureVisible(
          tester.element(activity),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(activity);
        await tester.pumpAndSettle();
        expect(find.byType(ActivityScreen), findsOneWidget);
        expect(find.text('Dining'), findsWidgets);
        expect(find.text('Monthly rent'), findsNothing);
        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        final preview = find.text('Preview in Plan').first;
        await Scrollable.ensureVisible(tester.element(preview), alignment: 0.4);
        await tester.pumpAndSettle();
        await tester.tap(preview);
        await tester.pumpAndSettle();
        expect(find.byType(SpendingPreviewScreen), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(4200, 2700);
        await tester.pumpAndSettle();
        expect(find.byType(CategoryComparisonDetail), findsOneWidget);
        expect(container.read(comparisonPeriodsProvider), same(periods));
        expect(container.read(retirementProvider).requireValue, same(baseline));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgetsAtScreenshotMoment(
    'Life Events opens a comparison and returns to the same event list',
    (tester) async {
      EScreenFixture.ethansIphone.apply(tester);
      try {
        await tester.pumpWidget(
          const _HouseholdApp(household: DiningHousehold.trip),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Events'));
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(
          tester.element(find.text('City apartment')),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        // The name sits over its bar, which takes the tap.
        await tester.tap(find.text('City apartment'), warnIfMissed: false);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Compare'));
        await tester.pumpAndSettle();
        await tester.pumpAndSettle();
        expect(find.byType(LifeEventComparisonScreen), findsOneWidget);
        expect(find.text('Cash flow on these dates'), findsOneWidget);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.byType(LifeTimelineDown), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgetsAtScreenshotMoment('The year columns open what changed', (
    tester,
  ) async {
    EScreenFixture.ethansIphone.apply(tester);
    try {
      await tester.pumpWidget(
        const _HouseholdApp(household: DiningHousehold.trip),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2026'));
      await tester.pumpAndSettle();
      expect(find.text('What changed'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgetsAtScreenshotMoment(
    'Overview scrolls its last card clear of the phone tab bar',
    (tester) async {
      EScreenFixture.ethansIphone.apply(tester);
      try {
        await tester.pumpWidget(
          const _HouseholdApp(household: DiningHousehold.trip),
        );
        await tester.pumpAndSettle();
        await expectPageEndClearsBottomBar(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
    tags: 'smoke',
  );

  final screens = [
    EScreenFixture.ethansIphone,
    EScreenFixture.macWindow(width: 960, height: 800),
    EScreenFixture.macWindow(width: 1512, height: 920),
  ];
  for (final screen in screens) {
    for (final household in DiningHousehold.values) {
      final String name =
          '${household.name}_${screen.logicalSize.width.round()}';
      testWidgetsAtScreenshotMoment('Overview to Dining and back $name', (
        tester,
      ) async {
        screen.apply(tester);
        try {
          await tester.pumpWidget(_HouseholdApp(household: household));
          await tester.pumpAndSettle();
          expect(find.text('What each year left you'), findsOneWidget);
          expect(find.text('Money in and out over time'), findsOneWidget);
          expect(find.byType(RetirementChartCard), findsOneWidget);
          if (household == DiningHousehold.trip) {
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                '../../../screenshots/overview_${screen.logicalSize.width.round()}.png',
              ),
            );
            if (screen.logicalSize.width < 720) {
              await tester.tap(find.text('More'));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('Recurring').hitTestable().first);
            await tester.pumpAndSettle();
            expect(find.text('Recurring payments'), findsOneWidget);
            expect(find.text('Monthly rent'), findsOneWidget);
            expect(find.text('Central Market'), findsOneWidget);
            expect(find.text('4 likely recurring payments'), findsOneWidget);
            expect(find.text('Brokerage deposit'), findsNothing);
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                '../../../screenshots/recurring_${screen.logicalSize.width.round()}.png',
              ),
            );
            await tester.tap(find.text('Monthly rent'));
            await tester.pumpAndSettle();
            expect(find.text('Nov 2'), findsOneWidget);
            await tester.tap(find.text('Overview').hitTestable().first);
            await tester.pumpAndSettle();
          }
          for (final heading in ['Money out', 'Money in and out over time']) {
            expect(
              find.ancestor(
                of: find.text(heading),
                matching: find.byType(SelectionArea),
              ),
              findsOneWidget,
              reason: '$heading can be selected and copied',
            );
          }
          await _openDining(tester);
          expect(find.text('Explore'), findsWidgets);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../../../screenshots/explore_$name.png'),
          );
          await tester.tap(find.text('Overview').hitTestable().first);
          await tester.pumpAndSettle();
          expect(find.text('What each year left you'), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }, tags: 'readme-screenshot');
    }
  }
}

/// From Overview, into Explore's ranked changes, then into Dining.
Future<void> _openDining(WidgetTester tester) async {
  await tester.tap(find.text('Explore').hitTestable().first);
  await tester.pumpAndSettle();
  final dining = find.text('Dining').first;
  await Scrollable.ensureVisible(tester.element(dining), alignment: 0.4);
  await tester.pumpAndSettle();
  await tester.tap(dining);
  await tester.pumpAndSettle();
}

class const _HouseholdApp({required final DiningHousehold household})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final accounts = {
      for (final account in household.accounts) account.id: account,
    };
    final retirement = Retirement.fromLiveData(
      today: household.today,
      assumptions: RetirementAssumptions(
        birthDate: DateTime(1990, 1, 1),
        retirementAge: 44,
      ),
      accounts: household.accounts,
      ownedAssets: const [],
      transactions: household.transactions,
      categories: household.categories,
      lifeEvents: household.lifeEvents,
    );
    return ProviderScope(
      overrides: [
        extraWorkingYearsProvider.overrideWith(
          (ref, retirement) async => TwoMoreWorkingYears.estimate(retirement),
        ),
        comparisonTodayProvider.overrideWithValue(household.today.calendarDay),
        transactionsListProvider.overrideWith(
          (ref) async => household.transactions,
        ),
        categoriesListProvider.overrideWith(
          (ref) async => household.categories,
        ),
        accountsMapProvider.overrideWith((ref) async => accounts),
        accountBalanceSnapshotsProvider.overrideWith((ref) async => const []),
        importedNetWorthDaysProvider.overrideWith((ref) async => const []),
        ownedAssetsListProvider.overrideWith((ref) async => const []),
        lifeEventsProvider.overrideWith((ref) async => household.lifeEvents),
        retirementProvider.overrideWith((ref) async => retirement),
        retirementStartingPointProvider.overrideWith(
          (ref) async => retirement.start,
        ),
        yearInPlanProvider.overrideWith(
          (ref) async => YearInPlan.of(
            retirement,
            transactions: household.transactions,
            categories: household.categories,
            accounts: household.accounts,
          ),
        ),
        connectionStatusProvider.overrideWith(
          (ref) async => ConnectionStatus(
            isConnected: true,
            fromEnv: false,
            accounts: household.accounts,
            errors: const [],
            lastSyncedAt: clock.now(),
          ),
        ),
        spendingVerdictsProvider.overrideWith((ref) async* {
          yield const [];
        }),
        retirementScenariosProvider.overrideWith((ref) async* {
          yield const [];
        }),
        recurringPaymentsProvider.overrideWith(
          (ref) async => RecurringPayments(
            transactions: household.transactions,
            accounts: accounts,
            today: household.today.calendarDay,
          ),
        ),
        activityBrowseDataProvider.overrideWith(
          (ref) async => ActivityBrowseData(
            transactions: household.transactions,
            accounts: accounts,
            categories: {
              for (final category in household.categories)
                category.id: category,
            },
            rules: const [],
          ),
        ),
        spendingComparisonProvider.overrideWith(
          (ref) async => SpendingComparison.from(
            today: household.today.calendarDay,
            periods: ref.watch(comparisonPeriodsProvider),
            transactions: household.transactions,
            categories: household.categories,
            accounts: household.accounts,
            balanceSnapshots: const [],
            lifeEvents: household.lifeEvents,
          ),
        ),
        trendsChartBundleProvider.overrideWith(
          (ref) async => const BuildTrendsCharts().build(
            transactions: household.transactions,
            categories: household.categories,
            accounts: household.accounts,
            endDate: household.today,
          ),
        ),
        consciousSpendingNumbersProvider.overrideWith(
          (ref) async => ConsciousSpendingNumbers.endingOn(
            today: household.today,
            transactions: household.transactions,
            categories: household.categories,
            accounts: household.accounts,
            balanceSnapshots: const [],
            lifeEvents: household.lifeEvents,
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
      child: MaterialApp(
        theme: ETheme.material3Dark,
        debugShowCheckedModeBanner: false,
        home: const FinanceNavigation(),
      ),
    );
  }
}
