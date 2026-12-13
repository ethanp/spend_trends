import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/ui/retirement/assumption_benchmark_cards.dart';
import 'package:finances/ui/retirement/assumption_sweep_line.dart';
import 'package:finances/ui/retirement/retirement_assumptions_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';

/// The Assumptions card at iPhone and Mac widths in the app's own fonts.
/// The test surfaces are tall enough to show the whole scrollable card.
/// To regenerate the goldens:
/// `flutter test --update-goldens test/ui/retirement/retirement_assumptions_card_screenshot_test.dart`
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
    fixture: EScreenFixture.macWindow(width: 960, height: 3275),
  ),
];

const _goldenKey = ValueKey('assumptions-card-golden');

void main() {
  setUpAll(() async {
    await ETheme.loadAssetsForWidgetTests();
    final loader = FontLoader('Source Serif 4')
      ..addFont(rootBundle.load('assets/fonts/SourceSerif4-Variable.ttf'));
    await loader.load();
  });

  for (final screen in _screens) {
    testWidgets('assumptions card at ${screen.name}', (tester) async {
      screen.fixture.apply(tester);
      try {
        final Retirement retirement = _fixtureRetirement();
        await tester.pumpWidget(_cardScreen(retirement));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // The phone's window scrolls; the Mac window is tall enough to show
        // the whole card.
        if (screen.fixture.platform == TargetPlatform.macOS) {
          expect(
            tester.getBottomLeft(find.byType(RetirementAssumptionsCard)).dy,
            lessThanOrEqualTo(
              screen.fixture.logicalSize.height - ELayout.spaceLg,
            ),
          );
        }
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

        await tester.expectScrolledPagesMatchGoldens(
          boundary: find.byKey(_goldenKey),
          goldenPathPrefix:
              'goldens/retirement_assumptions_card_${screen.name}',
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
