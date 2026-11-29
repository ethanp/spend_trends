import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/projection_starting_point.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/domain/projection/planned_residence.dart';
import 'package:spend_trends/ui/projections/projection_assumptions_card.dart';
import 'package:spend_trends/ui/projections/residence_sequencer.dart';
import 'package:spend_trends/ui/projections/projections_providers.dart';

void main() {
  final projection = RetirementProjection(
    lifePlan: LifePlan(const []),
    assumptions: ProjectionAssumptions(birthDate: DateTime(1990, 11, 22)),
    start: ProjectionStartingPoint(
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

  testWidgets('assumption sliders lay out with their sweep lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          retirementProjectionProvider.overrideWith((ref) async => projection),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: ProjectionAssumptionsCard(projection: projection),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsNWidgets(7));
    expect(find.text('last 365 days'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^invest \d+%$')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a changed assumption offers to clear back to its default', (
    tester,
  ) async {
    final RetirementProjection changed = RetirementProjection(
      start: projection.start,
      lifePlan: projection.lifePlan,
      assumptions: projection.assumptions.merged({'realReturnPercent': 5}),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: ProjectionAssumptionsCard(projection: changed),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Clear'), findsOneWidget);
  });

  testWidgets('the residence sequencer chains a rental then a home', (
    tester,
  ) async {
    final RetirementProjection sequenced = RetirementProjection(
      start: projection.start,
      lifePlan: projection.lifePlan,
      assumptions: projection.assumptions.merged({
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
                child: ResidenceSequencer(projection: sequenced),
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

  test('saving an assumption keeps the last projection on screen', () async {
    final container = ProviderContainer(
      overrides: [
        retirementProjectionProvider.overrideWith((ref) async => projection),
      ],
    );
    addTearDown(container.dispose);
    container.listen(draftedRetirementProjectionProvider, (_, _) {});
    await container.read(retirementProjectionProvider.future);

    container.invalidate(retirementProjectionProvider);

    final AsyncValue<RetirementProjection> shown = container.read(
      draftedRetirementProjectionProvider,
    );
    expect(shown.isLoading, isFalse);
    expect(shown.value, same(projection));
  });

  test('the planned age follows a drag without ever going back', () async {
    final assumptions = ProjectionAssumptions(
      birthDate: DateTime(1990, 11, 22),
    );
    final container = ProviderContainer(
      overrides: [
        projectionAssumptionsProvider.overrideWith(
          (ref) => Stream.value(assumptions),
        ),
        projectionStartingPointProvider.overrideWith(
          (ref) async => projection.start,
        ),
        lifeEventsProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);
    container.listen(projectionAssumptionsProvider, (_, _) {});
    await container.read(projectionAssumptionsProvider.future);
    final List<ProjectionAssumptions?> followed = [];
    container.listen(
      draftedFittedAssumptionsProvider,
      (_, next) => followed.add(next),
    );
    final drafts = container.read(projectionAssumptionDraftsProvider.notifier);

    drafts.drag('realReturnPercent', 4.0);
    drafts.drag('realReturnPercent', 3.0);
    while (container
            .read(draftedFittedAssumptionsProvider)
            ?.realReturnPercent !=
        3.0) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    expect(followed, isNotEmpty);
    expect(followed.whereType<ProjectionAssumptions>(), followed);
    expect(
      followed.last!.retirementAge,
      greaterThanOrEqualTo(followed.first!.retirementAge),
    );
  });
}
