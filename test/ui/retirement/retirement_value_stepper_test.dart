import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/data/repositories/retirement_settings_repository.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/retirement/residence_lifestyle.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/ui/retirement/assumption_sweep_line.dart';
import 'package:finances/ui/retirement/retirement_assumptions_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';

void main() {
  testWidgets('rapid steppers save precise ages and home prices on iPhone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final repository = _RetirementTestRepository(
      RetirementAssumptions(
        birthDate: DateTime(1990, 11, 22),
        residences: const [
          PlannedHome(
            moveInYear: 2032,
            price: 705000,
            downPayment: 140000,
            mortgageRatePercent: 6,
          ),
        ],
      ),
    );
    addTearDown(repository.close);
    await tester.pumpWidget(_StepperTestScreen(repository: repository));
    await tester.pumpAndSettle();

    Future<void> stepTwice(String tooltip) async {
      final Finder button = find.byTooltip(tooltip);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.tap(button);
    }

    await stepTwice('Increase plan through age');
    await tester.pumpAndSettle();
    expect(repository.saved.endAge, 97);

    await stepTwice('Increase price');
    await stepTwice('Decrease mortgage rate');
    await tester.pumpAndSettle();
    expect((repository.saved.residences.single as PlannedHome).price, 750000);
    expect(find.text(r'$750,000'), findsOneWidget);
    expect(
      (repository.saved.residences.single as PlannedHome).mortgageRatePercent,
      5.9,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a location preset scales spending and allows a custom adjustment',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repository = _RetirementTestRepository(
        RetirementAssumptions(
          birthDate: DateTime(1990, 11, 22),
          residences: const [
            PlannedRental(moveInYear: 2032, monthlyRent: 2000),
          ],
        ),
      );
      addTearDown(repository.close);
      await tester.pumpWidget(_StepperTestScreen(repository: repository));
      await tester.pumpAndSettle();

      final Finder lifestyleSweep = find.byWidgetPredicate(
        (widget) =>
            widget is AssumptionSweepLine && widget.labeledValues.isNotEmpty,
      );
      await tester.ensureVisible(lifestyleSweep);
      await tester.pumpAndSettle();
      // Vietnam's label sits at the left end, in the first row under the line.
      await tester.tapAt(
        tester.getTopLeft(lifestyleSweep) + const Offset(30, 28),
      );
      await tester.pumpAndSettle();
      expect(
        repository.saved.residences.single.lifestyle.preset,
        ResidenceLifestylePreset.vietnam,
      );
      expect(find.text(r'$45,900/yr in non-housing spending'), findsOneWidget);

      final Finder increase = find.byTooltip('Increase lifestyle spending');
      await tester.ensureVisible(increase);
      await tester.tap(increase);
      await tester.pumpAndSettle();
      expect(repository.saved.residences.single.lifestyle.percent, 61);
      expect(repository.saved.residences.single.lifestyle.preset, isNull);
      expect(
        (repository.saved.residences.single as PlannedRental).monthlyRent,
        2000,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class const _StepperTestScreen({
  required final _RetirementTestRepository repository,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final start = RetirementStartingPoint(
      today: DateTime(2026, 10, 25),
      balanceByTreatment: const {AccountTaxTreatment.taxable: 1400000},
      treatmentByAccountId: const {},
      homeValue: 0,
      mortgageBalance: 0,
      takeHomeAnnual: 199000,
      nonHousingSpendingAnnual: 76500,
      payrollContributionsAnnual: 25000,
    );
    return ProviderScope(
      overrides: [
        retirementSettingsRepositoryProvider.overrideWith(
          (ref) async => repository,
        ),
        retirementProvider.overrideWith(
          (ref) async => Retirement(
            start: start,
            lifePlan: LifePlan(const []),
            assumptions: await ref.watch(retirementAssumptionsProvider.future),
          ),
        ),
        draftedFittedAssumptionsProvider.overrideWith(
          _NoRetirementAgeFitting.new,
        ),
        assumptionSweepProvider.overrideWith((ref, range) async => const []),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              final Retirement? plan = ref
                  .watch(draftedRetirementProvider)
                  .value;
              if (plan == null) return const SizedBox.shrink();
              return SingleChildScrollView(
                child: RetirementAssumptionsCard(retirement: plan),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NoRetirementAgeFitting() extends DraftedFittedAssumptions {
  @override
  RetirementAssumptions? build() => null;
}

class _RetirementTestRepository(var RetirementAssumptions saved)
    implements RetirementSettingsRepository {
  final _updates = StreamController<RetirementSettings>.broadcast();

  @override
  Future<RetirementSettings> load() async =>
      RetirementSettings(assumptions: saved);

  @override
  Stream<RetirementSettings> watch() async* {
    yield await load();
    yield* _updates.stream;
  }

  @override
  Future<void> save(RetirementSettings settings) async {
    saved = settings.assumptions;
    _updates.add(settings);
  }

  Future<void> close() => _updates.close();
}
