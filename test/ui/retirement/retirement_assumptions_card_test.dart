import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
import 'package:spend_trends/ui/retirement/assumption_benchmark_cards.dart';
import 'package:spend_trends/ui/retirement/fire_outlook_card.dart';
import 'package:spend_trends/ui/retirement/retirement_assumptions_card.dart';
import 'package:spend_trends/ui/retirement/residence_sequencer.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

void main() {
  final retirement = Retirement(
    lifePlan: LifePlan(const []),
    assumptions: RetirementAssumptions(birthDate: DateTime(1990, 11, 22)),
    start: RetirementStartingPoint(
      today: DateTime(2026, 10, 25),
      balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
      treatmentByAccountId: const {},
      homeValue: 560000,
      mortgageBalance: 0,
      takeHomeAnnual: 199000,
      nonHousingSpendingAnnual: 76500,
      payrollContributionsAnnual: 25000,
    ),
  );

  Slider assumptionSlider(WidgetTester tester, String assumptionKey) =>
      tester.widget(
        find.descendant(
          of: find.byKey(ValueKey(assumptionKey)),
          matching: find.byType(Slider),
        ),
      );

  Future<void> pumpAssumptions(
    WidgetTester tester,
    Retirement plan, {
    _RecordingAssumptionDrafts? drafts,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          retirementProvider.overrideWith((ref) async => plan),
          if (drafts != null)
            retirementAssumptionDraftsProvider.overrideWith(() => drafts),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: RetirementAssumptionsCard(retirement: plan),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder benchmarkCard(String value) => find.descendant(
    of: find.byType(AssumptionBenchmarkCards),
    matching: find.widgetWithText(ESurface, value),
  );

  testWidgets('editable assumptions show defaults and benchmark scenarios', (
    tester,
  ) async {
    await pumpAssumptions(tester, retirement);

    expect(find.byType(Slider), findsNWidgets(6));
    expect(find.byTooltip('Increase planned retirement age'), findsNothing);
    expect(find.text('last 365 days'), findsOneWidget);
    expect(find.text('reset'), findsNothing);
    expect(find.byType(AssumptionBenchmarkCards), findsNWidgets(6));
    expect(find.text('Default'), findsNWidgets(6));
    expect(find.text('Worst case'), findsNWidgets(6));
    expect(find.text('Best case'), findsNWidgets(6));

    void expectBenchmark(String scenario, String value) {
      expect(
        find.descendant(
          of: benchmarkCard(value),
          matching: find.text(scenario),
        ),
        findsOneWidget,
      );
    }

    expectBenchmark('Worst case', '80');
    expectBenchmark('Best case', '105');
    expectBenchmark('Default', r'$76,500/yr');
    expectBenchmark('Best case', r'$2,950/mo');

    final Slider inflation = assumptionSlider(tester, 'inflationPercent');
    final Slider socialSecurity = assumptionSlider(
      tester,
      'socialSecurityMonthlyDollars',
    );
    // A slider's track counts steps, so its ends are the range's first and
    // last step.
    expect(inflation.min, 0);
    expect(
      AssumptionSweepRange.inflation.valueAtStep(inflation.max.round()),
      6,
    );
    expect(socialSecurity.min, 0);
    expect(
      AssumptionSweepRange.socialSecurity.valueAtStep(
        socialSecurity.max.round(),
      ),
      2950,
    );
    expect(find.textContaining(RegExp(r'^invest \d+%$')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('slider endpoints preview and save best to worst', (
    tester,
  ) async {
    final drafts = _RecordingAssumptionDrafts();
    await pumpAssumptions(tester, retirement, drafts: drafts);

    const casesByAssumption = {
      'endAge': (worst: 80, best: 105),
      'spendingOverrideAnnualDollars': (worst: 150000, best: 30000),
      'socialSecurityMonthlyDollars': (worst: 0, best: 2950),
      'marketplacePremiumMonthlyDollars': (worst: 1500, best: 200),
      'realReturnPercent': (worst: 2.0, best: 9.0),
      'inflationPercent': (worst: 6.0, best: 2.0),
    };
    for (final entry in casesByAssumption.entries) {
      final Finder slider = find.descendant(
        of: find.byKey(ValueKey(entry.key)),
        matching: find.byType(Slider),
      );
      await tester.ensureVisible(slider);
      final Rect bounds = tester.getRect(slider);
      await tester.tapAt(bounds.centerLeft + const Offset(1, 0));
      expect(drafts.dragged[entry.key], entry.value.best, reason: entry.key);
      expect(drafts.released[entry.key], entry.value.best, reason: entry.key);

      await tester.tapAt(bounds.centerRight - const Offset(1, 0));
      expect(drafts.dragged[entry.key], entry.value.worst, reason: entry.key);
      expect(drafts.released[entry.key], entry.value.worst, reason: entry.key);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a case article scrolls to its source on a phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    const urlLauncher = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    final launchedUrls = <String>[];
    messenger.setMockMethodCallHandler(urlLauncher, (call) async {
      expect(call.method, 'launch');
      expect(call.arguments['useWebView'], isFalse);
      launchedUrls.add(call.arguments['url'] as String);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(urlLauncher, null));

    await pumpAssumptions(tester, retirement);
    final Finder socialSecurityBest = benchmarkCard(r'$2,950/mo');
    await tester.ensureVisible(socialSecurityBest);
    await tester.tap(socialSecurityBest);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(r'Best case · $2,950/mo'), findsOneWidget);
    expect(
      find.text('What a near-maximum benefit would change'),
      findsOneWidget,
    );
    expect(find.textContaining(r'$2,969 per month'), findsOneWidget);
    expect(find.textContaining(r'$35,400 a year'), findsOneWidget);
    final Finder sourceLink = find.text('SSA · Maximum benefits by claim age');
    expect(sourceLink.hitTestable(), findsNothing);
    await tester.ensureVisible(sourceLink);
    await tester.pumpAndSettle();
    await tester.tap(sourceLink);
    await tester.pumpAndSettle();
    expect(launchedUrls, [
      'https://www.ssa.gov/faqs/en/questions/KA-01897.html',
    ]);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('overrides show their saved values and can be reset', (
    tester,
  ) async {
    final Retirement changed = Retirement(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions.merged({
        'inflationPercent': 1,
        'spendingOverrideAnnualDollars': 85000,
      }),
    );
    final drafts = _RecordingAssumptionDrafts();
    await pumpAssumptions(tester, changed, drafts: drafts);

    expect(find.text('reset'), findsNWidgets(2));
    expect(find.text('1.0%'), findsOneWidget);
    expect(
      find.widgetWithText(AssumptionBenchmarkCards, '3.4%'),
      findsOneWidget,
    );
    final Slider inflation = assumptionSlider(tester, 'inflationPercent');
    expect(inflation.value, inflation.min);

    final Finder resetInflation = find.byTooltip('Reset inflation to default');
    await tester.ensureVisible(resetInflation);
    await tester.tap(resetInflation);
    final Finder resetSpendingLabel = find.descendant(
      of: find.byTooltip('Use actual spending from the last 365 days'),
      matching: find.text('reset'),
    );
    await tester.ensureVisible(resetSpendingLabel);
    await tester.tap(resetSpendingLabel);

    expect(drafts.released, {
      'inflationPercent': const RetirementAssumptions().inflationPercent,
      'spendingOverrideAnnualDollars': null,
    });
  });

  testWidgets('the residence sequencer chains a rental then a home', (
    tester,
  ) async {
    final Retirement sequenced = Retirement(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions.merged({
        'residences': [
          const PlannedRental(moveInYear: 2028, monthlyRent: 2800).toJson(),
          const PlannedHome(
            moveInYear: 2032,
            price: 700000,
            downPayment: 140000,
            mortgageRatePercent: 6,
          ).toJson(),
        ],
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: ResidenceSequencer(retirement: sequenced),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Rent / month'), findsOneWidget);
    expect(find.text('Price'), findsOneWidget);
    expect(find.text('Add residence'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'with no retirement age that lasts, the outlook is when you run out of cash',
    (tester) async {
      final Retirement broke = Retirement(
        start: RetirementStartingPoint(
          today: DateTime(2026, 10, 25),
          balanceByTreatment: const {AccountTaxTreatment.taxable: 20000},
          treatmentByAccountId: const {},
          homeValue: 0,
          mortgageBalance: 0,
          takeHomeAnnual: 60000,
          nonHousingSpendingAnnual: 90000,
          payrollContributionsAnnual: 0,
        ),
        lifePlan: LifePlan(const []),
        assumptions: RetirementAssumptions(birthDate: DateTime(1990, 11, 22)),
      );
      expect(broke.earliestRetirementAge, isNull);
      expect(broke.canRetire, isFalse);
      final int shortfallAge = broke.firstShortfallYear!.age;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [retirementProvider.overrideWith((ref) async => broke)],
          child: const MaterialApp(home: Scaffold(body: FireOutlookCard())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('RUN OUT OF CASH'), findsOneWidget);
      expect(find.textContaining('net worth at 95'), findsOneWidget);
      expect(find.textContaining('${shortfallAge}yo'), findsOneWidget);
    },
  );

  test('saving an assumption keeps the last retirement on screen', () async {
    final container = ProviderContainer(
      overrides: [retirementProvider.overrideWith((ref) async => retirement)],
    );
    addTearDown(container.dispose);
    container.listen(draftedRetirementProvider, (_, _) {});
    await container.read(retirementProvider.future);

    container.invalidate(retirementProvider);

    final AsyncValue<Retirement> shown = container.read(
      draftedRetirementProvider,
    );
    expect(shown.isLoading, isFalse);
    expect(shown.value, same(retirement));
  });

  test('the planned age follows a drag without ever going back', () async {
    final assumptions = RetirementAssumptions(
      birthDate: DateTime(1990, 11, 22),
    );
    final container = ProviderContainer(
      overrides: [
        retirementAssumptionsProvider.overrideWith(
          (ref) => Stream.value(assumptions),
        ),
        retirementStartingPointProvider.overrideWith(
          (ref) async => retirement.start,
        ),
        lifeEventsProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);
    container.listen(retirementAssumptionsProvider, (_, _) {});
    await container.read(retirementAssumptionsProvider.future);
    final List<RetirementAssumptions?> followed = [];
    container.listen(
      draftedFittedAssumptionsProvider,
      (_, next) => followed.add(next),
    );
    final drafts = container.read(retirementAssumptionDraftsProvider.notifier);

    drafts.drag('realReturnPercent', 4.0);
    drafts.drag('realReturnPercent', 3.0);
    while (container
            .read(draftedFittedAssumptionsProvider)
            ?.realReturnPercent !=
        3.0) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    expect(followed, isNotEmpty);
    expect(followed.whereType<RetirementAssumptions>(), followed);
    expect(
      followed.last!.retirementAge,
      greaterThanOrEqualTo(followed.first!.retirementAge),
    );
  });
}

class _RecordingAssumptionDrafts() extends RetirementAssumptionDrafts {
  final dragged = <String, Object?>{};
  final released = <String, Object?>{};

  @override
  void drag(String assumptionKey, Object? value) {
    dragged[assumptionKey] = value;
  }

  @override
  Future<void> release(String assumptionKey, Object? value) async {
    released[assumptionKey] = value;
  }
}
