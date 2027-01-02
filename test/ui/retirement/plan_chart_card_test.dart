import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:finances/ui/retirement/plan_chart_card.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/ui/retirement/retirement_starting_point_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Plan's chart card, tapped over to Tax each year, for made-up households
/// where moving to Roth loses, wins, and changes nothing. Set `RENDER_DIR` to
/// write the pictures.
Retirement _household({
  double traditional = 300000,
  double spending = 70000,
  int? plannedBracket,
}) => Retirement(
  start: RetirementStartingPoint(
    today: DateTime(2027),
    balanceByTreatment: {
      AccountTaxTreatment.taxable: 900000,
      AccountTaxTreatment.traditional: traditional,
      AccountTaxTreatment.roth: 90000,
    },
    treatmentByAccountId: const {},
    homeValue: 0,
    mortgageBalance: 0,
    takeHomeAnnual: 150000,
    nonHousingSpendingAnnual: spending,
    payrollContributionsAnnual: traditional == 0 ? 0 : 24000,
  ),
  lifePlan: LifePlan(const []),
  assumptions: RetirementAssumptions(
    birthDate: DateTime(1986, 5, 5),
    retirementAge: 41,
    rothConversionBracketPercent: plannedBracket,
  ),
);

Future<void> _showTaxEachYear(
  WidgetTester tester,
  Retirement retirement, {
  required String name,
  EScreenFixture screen = EScreenFixture.ethansIphone,
  void Function()? expectations,
}) => ERenderedScreen.show(
  tester,
  screen: screen,
  wrapApp: (app) => ProviderScope(
    overrides: [
      accountsMapProvider.overrideWith((ref) async => {}),
      transactionsListProvider.overrideWith((ref) async => []),
      accountBalanceSnapshotsProvider.overrideWith((ref) async => []),
      ownedAssetsListProvider.overrideWith((ref) async => []),
      rothTradeoffProvider.overrideWith(
        (ref) async => RothConversionComparison(retirement).tradeoff,
      ),
    ],
    child: app,
  ),
  home: EScaffoldShell(
    contentMaxWidth: double.infinity,
    body: SingleChildScrollView(
      padding: ELayout.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceLg,
        children: [
          PlanChartCard(retirement: retirement),
          RetirementStartingPointCard(retirement: retirement),
        ],
      ),
    ),
  ),
  body: (rendered) async {
    expect(find.text('Taxable'), findsWidgets);
    await rendered.capture('${name}_totals');
    await tester.tap(find.text('Tax each year'));
    await rendered.settle();
    expect(tester.takeException(), isNull);
    expectations?.call();
    await rendered.capture(name);
  },
);

void main() {
  testWidgets('says that moving loses, and from when it would pay less', (
    tester,
  ) async {
    await _showTaxEachYear(
      tester,
      _household(),
      name: 'loses',
      expectations: () {
        expect(find.textContaining('Moving it loses by'), findsOneWidget);
        expect(find.textContaining('You pay less from 62'), findsOneWidget);
        expect(
          find.textContaining('You retire at 41 either way'),
          findsOneWidget,
        );
        expect(find.byType(FilledButton), findsNothing);
      },
    );
  });

  testWidgets('offers to stop when the plan moves it and that loses', (
    tester,
  ) async {
    await _showTaxEachYear(
      tester,
      _household(plannedBracket: 22),
      name: 'plan_moves_and_loses',
      expectations: () =>
          expect(find.text('Leave it traditional in my plan'), findsOneWidget),
    );
  });

  testWidgets('offers to move it when that wins', (tester) async {
    await _showTaxEachYear(
      tester,
      _household(traditional: 900000, spending: 58000),
      name: 'wins',
      expectations: () {
        expect(find.textContaining('Moving it wins by'), findsOneWidget);
        expect(find.text('Move it to Roth in my plan'), findsOneWidget);
      },
    );
  });

  testWidgets('says so when there is nothing to move', (tester) async {
    await _showTaxEachYear(
      tester,
      _household(traditional: 0),
      name: 'nothing',
      expectations: () =>
          expect(find.text('Moving it changes nothing'), findsOneWidget),
    );
  });

  testWidgets('fits a Mac window', (tester) async {
    await _showTaxEachYear(
      tester,
      _household(),
      name: 'mac',
      screen: EScreenFixture.macWindow(width: 960, height: 900, pixelRatio: 2),
    );
  });
}
