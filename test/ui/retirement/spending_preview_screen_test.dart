import 'dart:async';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/data/repositories/retirement_settings_repository.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/domain/retirement/spending_preview.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/ui/retirement/scenario_bar.dart';
import 'package:finances/ui/retirement/spending_preview_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/trends/dining_household.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);
  const household = DiningHousehold.monthly;
  final Retirement plan = Retirement.fromLiveData(
    today: household.today,
    assumptions: RetirementAssumptions(birthDate: DateTime(1990, 7)),
    accounts: household.accounts,
    transactions: household.transactions,
    ownedAssets: [],
    categories: household.categories,
    lifeEvents: household.lifeEvents,
  );
  late _SavedPlans saved;
  setUp(() => saved = _SavedPlans(plan.assumptions));
  tearDown(() => saved.scenarios.close());

  Widget screen(Widget home) => ProviderScope(
    overrides: [
      retirementProvider.overrideWith((ref) async => plan),
      retirementSettingsRepositoryProvider.overrideWith((ref) async => saved),
      retirementScenariosRepositoryProvider.overrideWith((ref) async => saved),
      extraWorkingYearsProvider.overrideWith(
        (ref, baseline) async => TwoMoreWorkingYears.estimate(baseline),
      ),
    ],
    child: MaterialApp(
      theme: ETheme.material3Dark,
      debugShowCheckedModeBanner: false,
      home: home,
    ),
  );

  testWidgetsAtScreenshotMoment(
    'cancel discards edits and an explicit save waits for restore',
    (tester) async {
      await tester.pumpWidget(
        screen(
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  const PreviewSpendingChangeButton(),
                  ScenarioBar(retirement: plan, sidePadding: 16),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preview a spending change'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0');
      await tester.pumpAndSettle();
      expect(find.text(r'$12,000.00'), findsNWidgets(6));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(saved.savedScenarios, isEmpty);
      expect(saved.settingsWrites, 0);

      await tester.tap(find.text('Preview a spending change'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save once'));
      await tester.tap(find.text('Save once'));
      await tester.pumpAndSettle();
      expect(saved.settingsWrites, 0);
      expect(
        saved
            .savedScenarios
            .single
            .assumptions
            .spendingChanges
            .single
            .recurring,
        isFalse,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(saved.savedScenarios.single.note));
      await tester.pumpAndSettle();
      expect(saved.settingsWrites, 1);
      expect(saved.settings.spendingChanges.single.centsIn(2027), 600000);
      expect(saved.settings.spendingChanges.single.centsIn(2028), 0);
    },
  );

  testWidgetsAtScreenshotMoment(
    'extra spending takes a comma and refuses what is out of range',
    (tester) async {
      await tester.pumpWidget(
        screen(const SpendingPreviewScreen(label: 'Travel')),
      );
      await tester.pumpAndSettle();
      final Finder outOfRange = find.text(r'Enter 0 to $9,999,999.99.');

      await tester.enterText(find.byType(TextField), r'$1,234.50');
      await tester.pumpAndSettle();
      expect(outOfRange, findsNothing);
      expect(find.textContaining(r'adds $14,814.00 a year'), findsOneWidget);

      for (final refused in ['', '-5', '10,000,000', 'lots']) {
        await tester.enterText(find.byType(TextField), refused);
        await tester.pumpAndSettle();
        expect(outOfRange, findsOneWidget, reason: '"$refused"');
      }
    },
  );

  for (final screenSize in {
    'phone': EScreenFixture.ethansIphone,
    'narrow': EScreenFixture.macWindow(width: 640, height: 720),
    'wide': EScreenFixture.macWindow(width: 1440, height: 900),
  }.entries) {
    testWidgetsAtScreenshotMoment(
      'Plan spending preview at ${screenSize.key}',
      (tester) async {
        screenSize.value.apply(tester);
        const boundary = ValueKey('plan-preview');
        await tester.pumpWidget(
          screen(
            RepaintBoundary(
              key: boundary,
              child: SpendingPreviewScreen(
                label: 'Dining',
                category: household.comparison.categories.singleWhere(
                  (change) => change.name == 'Dining',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(r'$9,600.00'), findsNWidgets(2));
        expect(find.text(r'$12,000.00'), findsNWidgets(4));
        if (screenSize.key != 'phone') {
          await tester.tap(find.text('Extra travel'));
          await tester.pumpAndSettle();
          expect(find.text(r'$18,000.00'), findsNWidgets(3));
        }
        if (screenSize.key == 'narrow') {
          await tester.enterText(find.byType(TextField), '100000');
          await tester.pumpAndSettle();
          expect(find.textContaining('2027\n'), findsNWidgets(2));
        }
        await expectLater(
          find.byKey(boundary),
          matchesGoldenFile('goldens/spending_preview_${screenSize.key}.png'),
        );
      },
    );
  }
}

class _SavedPlans(var RetirementAssumptions settings)
    implements RetirementSettingsRepository, RetirementScenariosRepository {
  int settingsWrites = 0;
  final savedScenarios = <RetirementScenario>[];
  final scenarios = StreamController<List<RetirementScenario>>.broadcast();

  @override
  Future<RetirementSettings> load() async =>
      RetirementSettings(assumptions: settings);

  @override
  Stream<RetirementSettings> watch() => Stream.fromFuture(load());

  @override
  Future<void> save(RetirementSettings saved) async {
    settingsWrites++;
    settings = saved.assumptions;
  }

  @override
  Stream<List<RetirementScenario>> watchScenarios() async* {
    yield [...savedScenarios];
    yield* scenarios.stream;
  }

  @override
  Future<void> saveScenario(RetirementScenario scenario) async {
    savedScenarios.add(scenario);
    scenarios.add([...savedScenarios]);
  }

  @override
  Future<void> deleteScenario(String scenarioId) => throw UnimplementedError();
}
