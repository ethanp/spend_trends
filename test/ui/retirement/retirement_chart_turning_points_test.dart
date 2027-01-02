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
import 'package:finances/ui/retirement/plan_chart_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Retired on 50,000 a year without growth, for a horizon long enough that
/// the last two turning points are two years apart on a phone's chart:
/// taxable lasts into 2031 (age 65), traditional into 2033 (age 67).
Retirement _plan({double taxable = 200000}) => Retirement(
  start: RetirementStartingPoint(
    today: DateTime(2027, 1, 2),
    balanceByTreatment: {
      AccountTaxTreatment.taxable: taxable,
      AccountTaxTreatment.traditional: 100000,
      AccountTaxTreatment.roth: 2000000,
    },
    taxBasisByTreatment: {AccountTaxTreatment.taxable: taxable},
    balanceWithoutTaxBasisByTreatment: const {},
    treatmentByAccountId: const {},
    homeValue: 0,
    mortgageBalance: 0,
    takeHomeAnnual: 90000,
    nonHousingSpendingAnnual: 50000,
    payrollContributionsAnnual: 0,
  ),
  lifePlan: LifePlan(const []),
  assumptions: RetirementAssumptions(
    birthDate: DateTime(1966),
    retirementAge: 50,
    realReturnPercent: 0,
    inflationPercent: 0,
    marketplacePremiumMonthlyDollars: 0,
    socialSecurityMonthlyDollars: 0,
  ),
);

const _emptied = 'Taxable savings run out';
const _lastEmptied = 'Traditional savings run out';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  final Finder chart = find.byType(EChart<int>);
  final Finder clear = find.text('Clear').hitTestable();
  final Finder later = find.byTooltip('Later turning point');
  final Finder earlier = find.byTooltip('Earlier turning point');

  Future<void> onPhone(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    EScreenFixture.ethansIphone.apply(tester);
    try {
      await tester.pumpWidget(_chartScreen(_plan()));
      await tester.pumpAndSettle();
      await body();
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('dragging across stops at every turning point in order', (
    tester,
  ) async {
    await onPhone(tester, () async {
      expect(find.text('At 61  ·  today', findRichText: true), findsOneWidget);
      expect(clear, findsNothing);

      final Rect plot = tester.getRect(chart);
      final seen = <String>[];
      final finger = await tester.startGesture(
        Offset(plot.left + 30, plot.center.dy),
      );
      for (var x = plot.left + 32; x < plot.right; x += 2) {
        await finger.moveTo(Offset(x, plot.center.dy));
        await tester.pump();
        for (final title in ['Retire', _emptied, _lastEmptied]) {
          if (find.text(title).evaluate().isNotEmpty &&
              (seen.isEmpty || seen.last != title)) {
            seen.add(title);
          }
        }
        expect(tester.getRect(chart), plot, reason: 'the chart must not move');
      }
      await finger.up();
      await tester.pumpAndSettle();

      expect(seen, ['Retire', _emptied, _lastEmptied]);
      expect(
        find.text('At 67  ·  2033, projected', findRichText: true),
        findsOneWidget,
      );
      expect(clear, findsOneWidget, reason: 'the line stays after lifting');
    });
  });

  testWidgets(
    'the legend reads the selected year, and Clear brings today back',
    (tester) async {
      await onPhone(tester, () async {
        expect(find.text(r'$200k'), findsOneWidget);
        await tester.tap(later);
        await tester.pumpAndSettle();
        expect(find.text(_emptied), findsOneWidget);
        expect(find.text('Living on Traditional next'), findsOneWidget);
        expect(
          find.text('At 65  ·  2031, projected', findRichText: true),
          findsOneWidget,
        );
        expect(find.text(r'$200k'), findsNothing);

        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(find.text(r'$200k'), findsOneWidget);
        expect(
          find.text('At 61  ·  today', findRichText: true),
          findsOneWidget,
        );
        expect(clear, findsNothing);
      });
    },
  );

  testWidgets('arrows stop at the first and last turning points', (
    tester,
  ) async {
    await onPhone(tester, () async {
      bool isEnabled(Finder arrow) =>
          tester
              .widget<IconButton>(
                find.ancestor(of: arrow, matching: find.byType(IconButton)),
              )
              .onPressed !=
          null;
      expect(isEnabled(earlier), isFalse);
      await tester.tap(later);
      await tester.pumpAndSettle();
      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(find.text(_lastEmptied), findsOneWidget);
      expect(isEnabled(later), isFalse);
      await tester.tap(earlier);
      await tester.pumpAndSettle();
      await tester.tap(earlier);
      await tester.pumpAndSettle();
      expect(find.text('Retire'), findsOneWidget);
      expect(isEnabled(earlier), isFalse);
    });
  });

  testWidgets('a changed plan moves the selected turning point with it', (
    tester,
  ) async {
    await onPhone(tester, () async {
      await tester.tap(later);
      await tester.pumpAndSettle();
      await tester.pumpWidget(_chartScreen(_plan(taxable: 100000)));
      await tester.pumpAndSettle();
      expect(find.text(_emptied), findsOneWidget);
      expect(
        find.text('At 63  ·  2029, projected', findRichText: true),
        findsOneWidget,
      );
    });
  });

  testWidgets('a mouse drag on the Mac scrubs rather than selecting text', (
    tester,
  ) async {
    EScreenFixture.macWindow(width: 960, height: 900).apply(tester);
    try {
      await tester.pumpWidget(_chartScreen(_plan()));
      await tester.pumpAndSettle();
      final Rect plot = tester.getRect(chart);
      final mouse = await tester.startGesture(
        plot.centerLeft + const Offset(40, 0),
        kind: PointerDeviceKind.mouse,
      );
      for (var step = 0; step < 20; step++) {
        await mouse.moveBy(Offset((plot.width - 80) / 20, 0));
        await tester.pump();
      }
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text(_lastEmptied), findsOneWidget);
      expect(clear, findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('dragging up on the chart scrolls the page', (tester) async {
    await onPhone(tester, () async {
      final double top = tester.getTopLeft(chart).dy;
      await tester.drag(chart, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(chart).dy, lessThan(top - 50));
      expect(clear, findsNothing);
    });
  });
}

Widget _chartScreen(Retirement retirement) => ProviderScope(
  overrides: [
    accountsMapProvider.overrideWith((ref) async => {}),
    transactionsListProvider.overrideWith((ref) async => []),
    accountBalanceSnapshotsProvider.overrideWith((ref) async => []),
    ownedAssetsListProvider.overrideWith((ref) async => []),
  ],
  child: MaterialApp(
    theme: ETheme.material3Dark,
    home: Material(
      child: ListView(
        padding: const EdgeInsets.all(ELayout.spaceLg),
        children: [
          PlanChartCard(retirement: retirement),
          const SizedBox(height: 600),
        ],
      ),
    ),
  ),
);
