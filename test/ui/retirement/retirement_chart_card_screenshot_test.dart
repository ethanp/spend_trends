import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/data/repositories/account_balance_snapshots_repository.dart';
import 'package:spend_trends/data/repositories/accounts_repository.dart';
import 'package:spend_trends/data/repositories/owned_assets_repository.dart';
import 'package:spend_trends/data/repositories/transactions_repository.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/retirement_chart_card.dart';

/// The retirement chart at an iPhone 14 Pro Max and at a quarter of a 3840 pt
/// monitor, with no account history so only the simulated years draw.
/// Goldens double as the screenshots to judge the layout by:
/// `flutter test --update-goldens test/ui/retirement/retirement_chart_card_screenshot_test.dart`
class const _Screen({
  required final String name,
  required final Size size,
  required final TargetPlatform platform,
  final double devicePixelRatio = 1.0,
  final double systemTextScale = 1.0,
});

const _screens = [
  _Screen(
    name: 'iphone_14_pro_max',
    size: Size(430, 760),
    platform: TargetPlatform.iOS,
    devicePixelRatio: 3.0,
    systemTextScale: 1.235,
  ),
  _Screen(
    name: 'macos_quarter_monitor',
    size: Size(960, 640),
    platform: TargetPlatform.macOS,
  ),
];

const _goldenKey = ValueKey('retirement-chart-golden');

void main() {
  setUpAll(ETheme.loadFontsForWidgetTests);

  for (final screen in _screens) {
    testWidgets('retirement chart at ${screen.name}', (tester) async {
      debugDefaultTargetPlatformOverride = screen.platform;
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = screen.devicePixelRatio;
      tester.view.physicalSize = screen.size * screen.devicePixelRatio;
      tester.platformDispatcher.textScaleFactorTestValue =
          screen.systemTextScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      try {
        await tester.pumpWidget(_chartScreen(_fixtureRetirement()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byKey(_goldenKey),
          matchesGoldenFile('goldens/retirement_chart_${screen.name}.png'),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('retirement chart when no retirement age lasts', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(430, 760) * 3.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.235;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    try {
      final Retirement broke = _brokeFixture();
      expect(broke.canRetire, isFalse);
      await tester.pumpWidget(_chartScreen(broke));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await expectLater(
        find.byKey(_goldenKey),
        matchesGoldenFile('goldens/retirement_chart_no_age_lasts.png'),
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

/// Spending far over take-home: savings run out at every retirement age, so
/// the chart shows no retirement line.
Retirement _brokeFixture() => Retirement(
  start: RetirementStartingPoint(
    today: DateTime(2026, 11, 20),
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
            child: RetirementChartCard(retirement: retirement),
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
      today: DateTime(2026, 11, 20),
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
