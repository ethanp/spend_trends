import 'dart:async';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/data/repositories/retirement_settings_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/planned_retirement_age.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:finances/ui/retirement/retirement_assumptions_card.dart';
import 'package:finances/ui/retirement/retirement_chart_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/ui/retirement/retirement_screen.dart';
import 'package:finances/ui/retirement/scenario_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Scenarios on the Plan screen, against repositories held in memory. Set
/// RENDER_DIR to write pictures of the states.
void main() {
  final start = RetirementStartingPoint(
    today: DateTime(2026, 11, 20),
    balanceByTreatment: const {AccountTaxTreatment.taxable: 900000},
    treatmentByAccountId: const {},
    homeValue: 480000,
    mortgageBalance: 0,
    takeHomeAnnual: 150000,
    nonHousingSpendingAnnual: 58000,
    payrollContributionsAnnual: 24000,
  );

  Retirement planOn(RetirementAssumptions assumptions) {
    final lifePlan = LifePlan(const []);
    return Retirement(
      start: start,
      lifePlan: lifePlan,
      assumptions: PlannedRetirementAge(
        start: start,
        lifePlan: lifePlan,
        assumptions: assumptions,
      ).fittedAssumptions,
    );
  }

  RetirementScenario scenario(
    String note,
    RetirementAssumptions assumptions, {
    required int day,
  }) => RetirementScenario.fromRetirement(
    id: note,
    note: note,
    retirement: planOn(assumptions),
    savedOn: DateTime(2026, 11, day),
  );

  final stayPut = RetirementAssumptions(
    birthDate: DateTime(1988, 4, 12),
    realReturnPercent: 5,
  );
  final rent = stayPut.merged({
    'residences': [
      const PlannedRental(moveInYear: 2030, monthlyRent: 2200).toJson(),
    ],
  });
  final lakeHouse = stayPut.merged({'spendingOverrideAnnualDollars': 66000});
  final edited = stayPut.merged({'spendingOverrideAnnualDollars': 72000});

  List<RetirementScenario> threeScenarios() => [
    scenario('Stay put', stayPut, day: 9),
    scenario('Rent from 2030', rent, day: 8),
    scenario('Lake house', lakeHouse, day: 7),
  ];

  Future<void> showPlan(
    WidgetTester tester,
    _SavedPlans saved,
    Future<void> Function(ERenderedScreen rendered) body, {
    EScreenFixture screen = EScreenFixture.ethansIphone,
  }) => ERenderedScreen.show(
    tester,
    screen: screen,
    wrapApp: (app) => ProviderScope(
      overrides: [
        retirementSettingsRepositoryProvider.overrideWith((ref) async => saved),
        retirementScenariosRepositoryProvider.overrideWith(
          (ref) async => saved,
        ),
        retirementProvider.overrideWith(
          (ref) async =>
              planOn(await ref.watch(retirementAssumptionsProvider.future)),
        ),
        draftedFittedAssumptionsProvider.overrideWith(_NoAgeFitting.new),
        assumptionSweepProvider.overrideWith(
          (ref, range) async => [
            for (var sample = 0; sample < 12; sample++)
              SweepPoint(
                value: range.min + (range.max - range.min) * sample / 11,
                plannedRetirementAge: switch (range) {
                  AssumptionSweepRange.realReturn ||
                  AssumptionSweepRange.socialSecurity => 46 - sample ~/ 2,
                  _ => 40 + sample ~/ 2,
                },
              ),
          ],
        ),
        rothTradeoffProvider.overrideWith(
          (ref) async => RothConversionComparison(
            await ref.watch(retirementProvider.future),
          ).tradeoff,
        ),
        syncStatusDetailsProvider.overrideWithValue(
          SyncStatusDetails(
            phase: SyncPhase.synced,
            caption: 'Synced',
            connected: true,
          ),
        ),
        transactionsListProvider.overrideWith((ref) async => const []),
        categoriesListProvider.overrideWith((ref) async => const []),
        accountsMapProvider.overrideWith((ref) async => const {}),
        accountBalanceSnapshotsProvider.overrideWith((ref) async => const []),
        ownedAssetsListProvider.overrideWith((ref) async => const []),
        lifeEventsProvider.overrideWith((ref) async => const []),
      ],
      child: app,
    ),
    home: EScaffoldShell(
      contentMaxWidth: double.infinity,
      bottomBar: screen.platform == TargetPlatform.iOS
          ? ETabBar(
              selectedIndex: 2,
              onSelected: (_) {},
              tabs: const [
                ETab(icon: Icons.insights, label: 'Overview'),
                ETab(icon: Icons.travel_explore, label: 'Explore'),
                ETab(icon: Icons.trending_up, label: 'Plan'),
                ETab(icon: Icons.flag_outlined, label: 'Events'),
                ETab(icon: Icons.receipt_long_outlined, label: 'Activity'),
                ETab(icon: Icons.more_horiz, label: 'More'),
              ],
            )
          : null,
      body: const RetirementScreen(),
    ),
    body: body,
  );

  ScrollPosition planScroll(WidgetTester tester) =>
      Scrollable.of(tester.element(find.byType(ScenarioBar))).position;

  Future<void> scrollToSpending(
    WidgetTester tester,
    ERenderedScreen rendered,
  ) async {
    final ScrollPosition position = planScroll(tester);
    final double spendingTop = tester
        .getTopLeft(find.text('Non-housing spending'))
        .dy;
    position.jumpTo(position.pixels + spendingTop - 160);
    await rendered.settle();
  }

  testWidgets('the bar holds to the tab bar from the first assumption to the '
      'last, and covers none of them at the end', (tester) async {
    final saved = _SavedPlans(
      RetirementSettings(assumptions: edited, scenarioInUseId: 'Stay put'),
      threeScenarios(),
    );
    await showPlan(tester, saved, (rendered) async {
      final double tabBarTop = tester.getTopLeft(find.byType(ETabBar)).dy;
      Rect bar() => tester.getRect(find.byType(ScenarioBar));
      expect(
        bar().top,
        greaterThanOrEqualTo(tabBarTop),
        reason: 'out of the way while the chart is on screen',
      );
      await rendered.capture('phone_plan_top');

      await scrollToSpending(tester, rendered);
      expect(bar().bottom, moreOrLessEquals(tabBarTop, epsilon: .5));
      expect(bar().left, 0);
      expect(bar().width, 430);
      expect(find.text(', 1 change').hitTestable(), findsOneWidget);
      await rendered.capture('phone_changed');

      final ScrollPosition position = planScroll(tester);
      position.jumpTo(position.maxScrollExtent);
      await rendered.settle();
      expect(bar().bottom, moreOrLessEquals(tabBarTop, epsilon: .5));
      expect(
        tester.getBottomLeft(find.byType(RetirementAssumptionsCard)).dy,
        lessThan(bar().top),
      );
      expect(find.text('Undo').hitTestable(), findsOneWidget);
      await rendered.capture('phone_end');
    });
  });

  testWidgets('undo and switching offer back what was not saved', (
    tester,
  ) async {
    final saved = _SavedPlans(
      RetirementSettings(assumptions: edited, scenarioInUseId: 'Stay put'),
      threeScenarios(),
    );
    await showPlan(tester, saved, (rendered) async {
      await scrollToSpending(tester, rendered);
      await tester.tap(find.text('Undo'));
      await rendered.settle();
      expect(saved.settings.assumptions.changesFrom(stayPut), 0);
      expect(find.text('Dropped 1 change'), findsOneWidget);
      await tester.tap(find.text('Bring back'));
      await rendered.settle();
      expect(saved.settings.assumptions.changesFrom(edited), 0);

      await tester.tap(find.textContaining('Rent from 2030'));
      await rendered.settle();
      expect(saved.settings.scenarioInUseId, 'Rent from 2030');
      expect(saved.settings.assumptions.changesFrom(rent), 0);
      expect(find.text('Save…'), findsNothing);
      await rendered.capture('phone_switched');
      await tester.tap(find.text('Bring back'));
      await rendered.settle();
      expect(saved.settings.scenarioInUseId, 'Stay put');
      expect(saved.settings.assumptions.changesFrom(edited), 0);
    });
  });

  testWidgets('saving updates the scenario in use or adds one', (tester) async {
    final saved = _SavedPlans(
      RetirementSettings(assumptions: edited, scenarioInUseId: 'Stay put'),
      threeScenarios(),
    );
    await showPlan(tester, saved, (rendered) async {
      await scrollToSpending(tester, rendered);
      await tester.tap(find.text('Save…'));
      await rendered.settle();
      expect(
        tester.getBottomLeft(find.text('Save as new')).dy,
        lessThan(tester.getTopLeft(find.text('Save…')).dy),
      );
      await rendered.capture('phone_save_menu');
      await tester.tap(find.text('Save as new'));
      await rendered.settle();
      await tester.tap(find.text('Save'));
      await rendered.settle();
      expect(saved.scenarios, hasLength(3), reason: 'a name is needed');
      await tester.enterText(find.byType(TextField).last, 'Spend more');
      await rendered.capture('phone_name');
      await tester.tap(find.text('Save'));
      await rendered.settle();
      final RetirementScenario added = saved.scenarios.singleWhere(
        (scenario) => scenario.note == 'Spend more',
      );
      expect(added.assumptions.changesFrom(edited), 0);
      expect(saved.settings.scenarioInUseId, added.id);
      expect(find.text('Save…'), findsNothing);

      await tester.tap(find.byTooltip('Increase non-housing spending'));
      await rendered.settle();
      expect(find.text(', 1 change'), findsOneWidget);
      await tester.tap(find.text('Save…'));
      await rendered.settle();
      await tester.tap(find.text('Update Spend more'));
      await rendered.settle();
      expect(saved.scenarios, hasLength(4));
      expect(
        saved.scenarios
            .singleWhere((scenario) => scenario.id == added.id)
            .assumptions
            .changesFrom(saved.settings.assumptions),
        0,
      );
    });
  });

  testWidgets('renames and deletes the scenario in use; the plan stays', (
    tester,
  ) async {
    final saved = _SavedPlans(
      RetirementSettings(assumptions: edited, scenarioInUseId: 'Stay put'),
      threeScenarios(),
    );
    await showPlan(tester, saved, (rendered) async {
      await scrollToSpending(tester, rendered);
      await tester.tap(find.byTooltip('Rename or delete scenario'));
      await rendered.settle();
      await tester.tap(find.text('Rename'));
      await rendered.settle();
      await tester.enterText(find.byType(TextField).last, 'Never move');
      await tester.tap(find.text('Save'));
      await rendered.settle();
      expect(saved.scenarios.first.note, 'Never move');
      expect(find.text('Never move'), findsOneWidget);

      await tester.tap(find.byTooltip('Rename or delete scenario'));
      await rendered.settle();
      await tester.tap(find.text('Delete'));
      await rendered.settle();
      await tester.tap(find.text('Delete').last);
      await rendered.settle();
      expect(saved.scenarios, hasLength(2));
      expect(saved.settings.assumptions, edited);
      expect(find.text('Not saved as a scenario'), findsOneWidget);
      await rendered.capture('phone_unsaved');
    });
  });

  testWidgets('a plan from before scenarios were tracked finds its own', (
    tester,
  ) async {
    await showPlan(
      tester,
      _SavedPlans(RetirementSettings(assumptions: rent), threeScenarios()),
      (rendered) async {
        expect(find.text('Rent from 2030'), findsOneWidget);
        expect(find.text('Save…'), findsNothing);
      },
    );
  });

  testWidgets('beside the chart on the Mac, the bar fills its own column', (
    tester,
  ) async {
    await showPlan(
      tester,
      _SavedPlans(
        RetirementSettings(assumptions: edited, scenarioInUseId: 'Stay put'),
        threeScenarios(),
      ),
      screen: EScreenFixture.macWindow(width: 1600, height: 900, pixelRatio: 1),
      (rendered) async {
        final Rect bar = tester.getRect(find.byType(ScenarioBar));
        expect(bar.bottom, 900);
        expect(bar.right, 1600);
        expect(
          bar.left,
          greaterThan(tester.getRect(find.byType(RetirementChartCard)).right),
        );
        await rendered.capture('mac');
      },
    );
  });
}

class _NoAgeFitting() extends DraftedFittedAssumptions {
  @override
  RetirementAssumptions? build() => null;
}

class _SavedPlans(
  var RetirementSettings settings,
  final List<RetirementScenario> scenarios,
) implements RetirementSettingsRepository, RetirementScenariosRepository {
  final _changes = StreamController<void>.broadcast();

  @override
  Future<RetirementSettings> load() async => settings;

  @override
  Stream<RetirementSettings> watch() async* {
    yield settings;
    yield* _changes.stream.map((_) => settings).distinct();
  }

  @override
  Future<void> save(RetirementSettings changed) async {
    settings = changed;
    _changes.add(null);
  }

  @override
  Stream<List<RetirementScenario>> watchScenarios() async* {
    yield [...scenarios];
    yield* _changes.stream.map((_) => [...scenarios]);
  }

  @override
  Future<void> saveScenario(RetirementScenario scenario) async {
    final int position = scenarios.indexWhere((old) => old.id == scenario.id);
    if (position == -1) {
      scenarios.insert(0, scenario);
    } else {
      scenarios[position] = scenario;
    }
    _changes.add(null);
  }

  @override
  Future<void> deleteScenario(String scenarioId) async {
    scenarios.removeWhere((scenario) => scenario.id == scenarioId);
    _changes.add(null);
  }
}
