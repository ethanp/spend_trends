import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/assumption_benchmark_cards.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_assumptions_card.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

/// The Assumptions card at iPhone and Mac widths in the app's own fonts.
/// The test surfaces are tall enough to show the whole scrollable card.
/// To regenerate the goldens:
/// `flutter test --update-goldens test/ui/retirement/retirement_assumptions_card_screenshot_test.dart`
class const _Screen({
  required final String name,
  required final Size size,
  required final TargetPlatform platform,
  final double devicePixelRatio = 1.0,

  /// The phone's own text size setting, which [Text] applies on top.
  final double systemTextScale = 1.0,
});

const _screens = [
  _Screen(
    name: 'iphone_14_pro_max',
    size: Size(430, 4200),
    platform: TargetPlatform.iOS,
    devicePixelRatio: 3.0,
    systemTextScale: 1.235,
  ),
  _Screen(
    name: 'macos_quarter_monitor',
    size: Size(960, 3275),
    platform: TargetPlatform.macOS,
  ),
];

const _goldenKey = ValueKey('assumptions-card-golden');

void main() {
  setUpAll(() async {
    await ETheme.loadFontsForWidgetTests();
    final loader = FontLoader('Source Serif 4')
      ..addFont(rootBundle.load('assets/fonts/SourceSerif4-Variable.ttf'));
    await loader.load();
  });

  for (final screen in _screens) {
    testWidgets('assumptions card at ${screen.name}', (tester) async {
      debugDefaultTargetPlatformOverride = screen.platform;
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = screen.devicePixelRatio;
      tester.view.physicalSize = screen.size * screen.devicePixelRatio;
      tester.platformDispatcher.textScaleFactorTestValue =
          screen.systemTextScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      try {
        final Retirement retirement = _fixtureRetirement();
        await tester.pumpWidget(_cardScreen(retirement));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getBottomLeft(find.byType(RetirementAssumptionsCard)).dy,
          lessThanOrEqualTo(screen.size.height - ELayout.spaceLg),
        );
        final Finder inflationPlot = find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is AssumptionSweepLine &&
                widget.range == AssumptionSweepRange.inflation,
          ),
          matching: find.byType(CustomPaint),
        );
        final Finder inflationCards = find.byWidgetPredicate(
          (widget) =>
              widget is AssumptionBenchmarkCards &&
              widget.range == AssumptionSweepRange.inflation,
        );
        expect(
          tester.getSize(inflationCards).width,
          tester.getSize(inflationPlot).width,
        );
        expect(
          tester.getTopRight(inflationCards).dx,
          tester.getTopRight(inflationPlot).dx,
        );

        await expectLater(
          find.byKey(_goldenKey),
          matchesGoldenFile(
            'goldens/retirement_assumptions_card_${screen.name}.png',
          ),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}

Widget _cardScreen(Retirement retirement) {
  return ProviderScope(
    overrides: [
      retirementProvider.overrideWith((ref) async => retirement),
      assumptionSweepProvider.overrideWith(
        (ref, range) async => _fixtureSweep(range),
      ),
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
            child: RetirementAssumptionsCard(retirement: retirement),
          ),
        ),
      ),
    ),
  );
}

/// Stepped sweeps in both directions without solving on other isolates.
List<SweepPoint> _fixtureSweep(AssumptionSweepRange range) {
  if (range == AssumptionSweepRange.retirementAge) return const [];
  const sampleCount = 12;
  final bool falls =
      range == AssumptionSweepRange.realReturn ||
      range == AssumptionSweepRange.socialSecurity;
  return [
    for (var sample = 0; sample < sampleCount; sample++)
      SweepPoint(
        value: range.min + (range.max - range.min) * sample / (sampleCount - 1),
        plannedRetirementAge: falls ? 49 - sample ~/ 2 : 44 + sample ~/ 2,
      ),
  ];
}

/// Preset and actual-spending defaults alongside overrides, with a rental
/// then a home planned.
Retirement _fixtureRetirement() {
  return Retirement(
    start: RetirementStartingPoint(
      today: DateTime(2026, 11, 20),
      balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
      treatmentByAccountId: const {},
      homeValue: 553100,
      mortgageBalance: 526573,
      takeHomeAnnual: 184635,
      nonHousingSpendingAnnual: 62949,
      payrollContributionsAnnual: 26199,
    ),
    lifePlan: LifePlan([
      HomeOwnership(
        id: 'current-home',
        title: '12 Example Street',
        startedOn: DateTime(2026, 1, 1),
        price: 540000,
        downPayment: 60000,
        mortgage: const Mortgage(ratePercent: 6, years: 30, hasEscrow: true),
        insuranceAnnual: 3000,
        hoaAnnual: 0,
        maintenancePercent: 1,
        propertyTaxPercent: 2,
      ),
    ]),
    assumptions: RetirementAssumptions(
      birthDate: DateTime(1990, 11, 22),
      realReturnPercent: 5.1,
      marketplacePremiumMonthlyDollars: 650,
      spendingOverrideAnnualDollars: 85000,
      residences: const [
        PlannedRental(moveInYear: 2029, monthlyRent: 2500),
        PlannedHome(
          moveInYear: 2032,
          price: 900000,
          downPayment: 180000,
          mortgageRatePercent: 6.5,
        ),
      ],
    ),
  );
}
