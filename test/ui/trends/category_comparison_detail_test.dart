import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/trends/category_comparison_detail.dart';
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
        MaterialApp(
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
      );
      expect(find.textContaining(r'+$2,400'), findsOneWidget);
      if (household == DiningHousehold.trip) {
        expect(
          find.textContaining('more in August 2026. Other 11 matched months unchanged.'),
          findsOneWidget,
        );
        // Six charges, and one line in the merchant comparison.
        expect(find.text('Coast trip · Harbor Grill'), findsNWidgets(7));
        expect(find.text('\$2,400.00\n6×'), findsOneWidget);
        expect(find.text('18'), findsOneWidget);
      } else {
        expect(
          find.textContaining('more in each of 12 matched months.'),
          findsOneWidget,
        );
        expect(find.text('Coast trip · Harbor Grill'), findsNothing);
        expect(find.text('36'), findsOneWidget);
        expect(find.text('\$1,200.00\n12×'), findsNWidgets(4));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
