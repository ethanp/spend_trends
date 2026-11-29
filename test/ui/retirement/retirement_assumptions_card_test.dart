import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/domain/retirement/life_plan.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_starting_point.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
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

  testWidgets('assumption sliders lay out with their sweep lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [retirementProvider.overrideWith((ref) async => retirement)],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: RetirementAssumptionsCard(retirement: retirement),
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
    final Retirement changed = Retirement(
      start: retirement.start,
      lifePlan: retirement.lifePlan,
      assumptions: retirement.assumptions.merged({'realReturnPercent': 5}),
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 520,
                child: RetirementAssumptionsCard(retirement: changed),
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
