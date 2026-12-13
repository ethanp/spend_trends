import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/residence_lifestyle.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/ui/retirement/residence_sequencer.dart';

/// The sequencer at an iPhone 14 Pro Max and at a quarter of a 3840 pt
/// monitor (also with wider text), with a rental then a home so every field shows. Goldens double
/// as the screenshots to judge the layout by:
/// `flutter test --update-goldens test/ui/retirement/residence_sequencer_screenshot_test.dart`
class const _ScreenWidth({
  required final String name,
  required final EScreenFixture fixture,
});

final _screenWidths = [
  const _ScreenWidth(
    name: 'iphone_14_pro_max',
    fixture: EScreenFixture.ethansIphone,
  ),
  _ScreenWidth(
    name: 'macos_quarter_monitor',
    fixture: EScreenFixture.macWindow(width: 960, height: _macWindowHeight),
  ),
  // The app's own font runs wider than the test font; extra text size
  // stands in for it, so a fixed-width field that clips live clips here.
  _ScreenWidth(
    name: 'macos_wide_text',
    fixture: EScreenFixture.macWindow(
      width: 960,
      height: _macWindowHeight,
      textScale: 1.4,
    ),
  ),
];

const _macWindowHeight = 1700.0;

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  for (final screenWidth in _screenWidths) {
    testWidgets('residence sequencer at ${screenWidth.name}', (tester) async {
      screenWidth.fixture.apply(tester);
      try {
        await tester.pumpWidget(_sequencerScreen());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The phone's window scrolls; the Mac window is tall enough to show
        // the whole sequencer.
        if (screenWidth.fixture.platform == TargetPlatform.macOS) {
          expect(
            tester.getBottomLeft(find.byType(ResidenceSequencer)).dy,
            lessThanOrEqualTo(
              screenWidth.fixture.logicalSize.height - ELayout.spaceLg,
            ),
          );
        }

        await tester.expectScrolledPagesMatchGoldens(
          boundary: find.byKey(_goldenKey),
          goldenPathPrefix: 'goldens/residence_sequencer_${screenWidth.name}',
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
          lifestyle: ResidenceLifestyle.fromPreset(
            ResidenceLifestylePreset.vietnam,
          ),
        ),
        PlannedHome(
          moveInYear: 2032,
          price: 900000,
          downPayment: 180000,
          mortgageRatePercent: 6.5,
          lifestyle: ResidenceLifestyle.fromPreset(
            ResidenceLifestylePreset.singapore,
          ),
        ),
      ],
    ),
  );
}
