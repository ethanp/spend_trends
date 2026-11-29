import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
import 'package:spend_trends/domain/retirement/residence_lifestyle.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';
import 'package:spend_trends/ui/retirement/residence_sequencer.dart';

/// The sequencer at an iPhone 14 Pro Max and at a quarter of a 3840 pt
/// monitor (also with wider text), with a rental then a home so every field shows. Goldens double
/// as the screenshots to judge the layout by:
/// `flutter test --update-goldens test/ui/retirement/residence_sequencer_screenshot_test.dart`
class const _ScreenWidth({
  required final String name,
  required final double width,
  required final TargetPlatform platform,

  /// The phone's own text size setting, which [Text] applies on top.
  final double systemTextScale = 1.0,
  final double devicePixelRatio = 1.0,
});

const _screenWidths = [
  _ScreenWidth(
    name: 'iphone_14_pro_max',
    width: 430,
    platform: TargetPlatform.iOS,
    systemTextScale: 1.235,
    devicePixelRatio: 3.0,
  ),
  _ScreenWidth(
    name: 'macos_quarter_monitor',
    width: 960,
    platform: TargetPlatform.macOS,
  ),
  // The app's own font runs wider than the test font; extra text size
  // stands in for it, so a fixed-width field that clips live clips here.
  _ScreenWidth(
    name: 'macos_wide_text',
    width: 960,
    platform: TargetPlatform.macOS,
    systemTextScale: 1.4,
  ),
];

void main() {
  const fixtureHeight = 1700.0;
  setUpAll(ETheme.loadFontsForWidgetTests);

  for (final screenWidth in _screenWidths) {
    testWidgets('residence sequencer at ${screenWidth.name}', (tester) async {
      debugDefaultTargetPlatformOverride = screenWidth.platform;
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = screenWidth.devicePixelRatio;
      tester.view.physicalSize =
          Size(screenWidth.width, fixtureHeight) * screenWidth.devicePixelRatio;
      tester.platformDispatcher.textScaleFactorTestValue =
          screenWidth.systemTextScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      try {
        await tester.pumpWidget(_sequencerScreen());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getBottomLeft(find.byType(ResidenceSequencer)).dy, lessThanOrEqualTo(fixtureHeight - ELayout.spaceLg));

        await expectLater(
          find.byKey(_goldenKey),
          matchesGoldenFile(
            'goldens/residence_sequencer_${screenWidth.name}.png',
          ),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}

const _goldenKey = ValueKey('residence-sequencer-golden');

Widget _sequencerScreen() {
  return ProviderScope(
    overrides: [
      // A gentle fall across each range, so the lines draw without running
      // the real sweeps (which solve on other isolates).
      assumptionSweepProvider.overrideWith(
        (ref, range) async => [
          for (var sample = 0; sample < 12; sample++)
            SweepPoint(
              value: range.min + (range.max - range.min) * sample / 11,
              plannedRetirementAge: 52 - sample ~/ 2,
            ),
        ],
      ),
    ],
    child: MaterialApp(
      theme: ETheme.material3Dark,
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: _goldenKey,
        child: Material(
          color: EColors.background,
          child: Padding(
            padding: const EdgeInsets.all(ELayout.spaceLg),
            child: SingleChildScrollView(
              child: ResidenceSequencer(retirement: _fixtureRetirement()),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A current home, then a rental, then a bigger home bought with a mortgage.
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
      residences: [
        PlannedRental(
          moveInYear: 2029,
          monthlyRent: 2500,
          lifestyle: ResidenceLifestyle.fromPreset(ResidenceLifestylePreset.vietnam),
        ),
        PlannedHome(
          moveInYear: 2032,
          price: 900000,
          downPayment: 180000,
          mortgageRatePercent: 6.5,
          lifestyle: ResidenceLifestyle.fromPreset(ResidenceLifestylePreset.singapore),
        ),
      ],
    ),
  );
}
