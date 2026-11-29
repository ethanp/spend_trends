import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/projection/assumption_sweep.dart';
import 'package:spend_trends/domain/projection/life_event.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/planned_residence.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/projection_starting_point.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/ui/projections/projection_assumptions_card.dart';
import 'package:spend_trends/ui/projections/projections_providers.dart';

/// The whole Assumptions card as it looks on the phone (an iPhone 14 Pro
/// Max, 430 x 932 pt at 3x, the iPhone 17 Pro Max-class simulator form
/// factor) and on a Mac window, in the app's own fonts. Goldens double as
/// the screenshots to judge the layout by:
/// `flutter test --update-goldens test/ui/projections/projection_assumptions_card_screenshot_test.dart`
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
    size: Size(430, 1850),
    platform: TargetPlatform.iOS,
    devicePixelRatio: 3.0,
    systemTextScale: 1.235,
  ),
  _Screen(
    name: 'macos_quarter_monitor',
    size: Size(960, 1650),
    platform: TargetPlatform.macOS,
  ),
];

const _goldenKey = ValueKey('assumptions-card-golden');

void main() {
  setUpAll(ETheme.loadFontsForWidgetTests);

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
        final RetirementProjection projection = _fixtureProjection();
        await tester.pumpWidget(_cardScreen(projection));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byKey(_goldenKey),
          matchesGoldenFile(
            'goldens/projection_assumptions_card_${screen.name}.png',
          ),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}

Widget _cardScreen(RetirementProjection projection) {
  return ProviderScope(
    overrides: [
      retirementProjectionProvider.overrideWith((ref) async => projection),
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
            child: ProjectionAssumptionsCard(projection: projection),
          ),
        ),
      ),
    ),
  );
}

/// A gentle fall across the range, so the lines under the sliders draw
/// without running the real sweeps (which solve on other isolates).
List<SweepPoint> _fixtureSweep(AssumptionSweepRange range) {
  const sampleCount = 12;
  return [
    for (var sample = 0; sample < sampleCount; sample++)
      SweepPoint(
        value: range.min + (range.max - range.min) * sample / (sampleCount - 1),
        plannedRetirementAge: 52 - sample ~/ 2,
      ),
  ];
}

/// A real return changed from its default, so the Clear chip shows, and a
/// rental then a home planned.
RetirementProjection _fixtureProjection() {
  return RetirementProjection(
    start: ProjectionStartingPoint(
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
    assumptions: ProjectionAssumptions(
      birthDate: DateTime(1990, 11, 22),
      realReturnPercent: 5.1,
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
