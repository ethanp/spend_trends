import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/ui/retirement/plan_chart_card.dart';

/// The retirement chart at an iPhone 14 Pro Max and at a quarter of a 3840 pt
/// monitor, with no account history so only the simulated years draw.
///
/// A normal run checks what the chart says, not its pixels: the chart is drawn
/// by ethan_ui, whose axis and type changes would fail an image comparison with
/// nothing wrong here. To write the images and judge the layout by eye:
/// `flutter test --update-goldens test/ui/retirement/retirement_chart_card_screenshot_test.dart`
class const _Screen({
  required final String name,
  required final EScreenFixture fixture,
});

final _screens = [
  const _Screen(
    name: 'iphone_14_pro_max',
    fixture: EScreenFixture.ethansIphone,
  ),
  _Screen(
    name: 'macos_quarter_monitor',
    fixture: EScreenFixture.macWindow(width: 960, height: 640),
  ),
];

const _goldenKey = ValueKey('retirement-chart-golden');

void main() {
  setUpAll(
    autoUpdateGoldenFiles
        ? ETheme.loadAssetsForWidgetTests
        : ETheme.loadFontsForWidgetTests,
  );

  for (final screen in _screens) {
    testWidgetsAtScreenshotMoment('retirement chart at ${screen.name}', (
      tester,
    ) async {
      screen.fixture.apply(tester);
      try {
        await tester.pumpWidget(_chartScreen(_fixtureRetirement()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        _expectPlotRunsFromToday(tester);
        expect(find.text(r'$1.4M'), findsOneWidget);
        expect(find.text(r'$26.5k'), findsOneWidget);
        expect(
          find.text('Savings run out at every retirement age.'),
          findsNothing,
        );

        await _writeImageWhenUpdating('retirement_chart_${screen.name}');

        await tester.tap(find.byTooltip('Later turning point'));
        await tester.pumpAndSettle();
        expect(find.text('Retire'), findsOneWidget);
        expect(
          find.text('At 46  ·  2036, projected', findRichText: true),
          findsOneWidget,
        );
        await _writeImageWhenUpdating(
          'retirement_chart_turning_point_${screen.name}',
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgetsAtScreenshotMoment(
    'retirement chart when no retirement age lasts',
    (tester) async {
      EScreenFixture.ethansIphone.apply(tester);
      try {
        final Retirement broke = _brokeFixture();
        expect(broke.canRetire, isFalse);
        await tester.pumpWidget(_chartScreen(broke));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        _expectPlotRunsFromToday(tester);
        expect(
          find.text('Savings run out at every retirement age.'),
          findsOneWidget,
        );

        await _writeImageWhenUpdating('retirement_chart_no_age_lasts');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}

final DateTime _fixtureToday = DateUtils.dateOnly(screenshotMoment);

/// With no account history the plot opens on the plan's today, whatever day
/// the test runs, and reaches decades ahead.
void _expectPlotRunsFromToday(WidgetTester tester) {
  final EChart<int> chart = tester.widget(find.byType(EChart<int>));
  expect(chart.start, _fixtureToday);
  expect(chart.end.year, greaterThan(_fixtureToday.year + 30));
}

Future<void> _writeImageWhenUpdating(String name) async {
  if (!autoUpdateGoldenFiles) return;
  await expectLater(
    find.byKey(_goldenKey),
    matchesGoldenFile('goldens/$name.png'),
  );
}

/// Spending far over take-home: savings run out at every retirement age, so
/// the chart shows no retirement line.
Retirement _brokeFixture() => Retirement(
  start: RetirementStartingPoint(
    today: _fixtureToday,
    balanceByTreatment: const {AccountTaxTreatment.taxable: 200000},
    treatmentByAccountId: const {},
    homeValue: 0,
    mortgageBalance: 0,
    takeHomeAnnual: 90000,
    nonHousingSpendingAnnual: 140000,
    payrollContributionsAnnual: 0,
  ),
  lifePlan: LifePlan(const []),
  assumptions: RetirementAssumptions(birthDate: DateTime(1990, 11, 22)),
);

Widget _chartScreen(Retirement retirement) {
  return ProviderScope(
    overrides: [
      accountsMapProvider.overrideWith((ref) async => {}),
      transactionsListProvider.overrideWith((ref) async => []),
      accountBalanceSnapshotsProvider.overrideWith((ref) async => []),
      ownedAssetsListProvider.overrideWith((ref) async => []),
    ],
    child: MaterialApp(
      theme: ETheme.material3Dark,
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: _goldenKey,
        child: Material(
          color: EColors.background,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(ELayout.spaceLg),
            child: PlanChartCard(retirement: retirement),
          ),
        ),
      ),
    ),
  );
}

/// Savings that last from a retirement at the planned age, so both
/// retirement rules show.
Retirement _fixtureRetirement() {
  return Retirement(
    start: RetirementStartingPoint(
      today: _fixtureToday,
      balanceByTreatment: const {
        AccountTaxTreatment.taxable: 1400000,
        AccountTaxTreatment.roth: 380000,
        AccountTaxTreatment.traditional: 196000,
      },
      treatmentByAccountId: const {},
      homeValue: 553100,
      mortgageBalance: 526573,
      takeHomeAnnual: 184635,
      nonHousingSpendingAnnual: 62949,
      payrollContributionsAnnual: 26199,
    ),
    lifePlan: LifePlan(const []),
    assumptions: RetirementAssumptions(
      birthDate: DateTime(1990, 11, 22),
      retirementAge: 46,
    ),
  );
}
