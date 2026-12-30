import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/data/repositories/spending_verdicts_repository.dart';
import 'package:finances/domain/categories/spending_verdict.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/trends/category_comparison_detail.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/trends/dining_household.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  for (final DiningHousehold household in DiningHousehold.values) {
    testWidgets('Dining explains the ${household.name} purchase pattern', (
      tester,
    ) async {
      final SpendingComparison comparison = household.comparison;
      final CategoryChange dining = comparison.categories.singleWhere(
        (category) => category.name == 'Dining',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            spendingVerdictsProvider.overrideWith((ref) async* {
              yield [
                SpendingVerdict(
                  categoryId: 'cat_dining',
                  worth: SpendingWorth.worthIt,
                  note: 'Dinners out together',
                  yearlyCents: 120000,
                  answeredOn: DateTime(2025, 12, 1),
                ),
              ];
            }),
          ],
          child: MaterialApp(
            theme: ETheme.material3Dark,
            home: Scaffold(
              body: SingleChildScrollView(
                child: CategoryComparisonDetail(
                  category: dining,
                  comparison: comparison,
                  onActivitySelected: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Was it worth it?'), findsOneWidget);
      expect(
        find.textContaining('you said yes, at \$1,200 a year.'),
        findsOneWidget,
      );
      if (household == DiningHousehold.trip) {
        expect(find.text('Repeats \$0 · One-off +\$2,400'), findsOneWidget);
        expect(find.text('One-off charges'), findsOneWidget);
        // Six one-off charges, and one line in the merchant comparison.
        expect(find.text('Coast trip · Harbor Grill'), findsNWidgets(7));
        expect(find.text('\$2,400.00\n6×'), findsOneWidget);
        expect(find.text('18'), findsOneWidget);
      } else {
        expect(find.text('Repeats +\$2,400 · One-off \$0'), findsOneWidget);
        expect(
          find.text('New: Elm Street Bistro, Orchard Kitchen'),
          findsOneWidget,
        );
        expect(find.text('One-off charges'), findsNothing);
        expect(find.text('36'), findsOneWidget);
        expect(find.text('\$1,200.00\n12×'), findsNWidgets(4));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
