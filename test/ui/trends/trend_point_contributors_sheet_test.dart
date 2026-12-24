import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/trends/trend_point_contributors.dart';
import 'package:finances/ui/trends/trend_point_contributors_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  const String merchant = 'Lakeside Roofing and Repair';
  final BankTransaction transaction = BankTransaction(
    id: 'roof',
    accountId: 'checking',
    externalId: 'roof',
    postedAtMillis: DateTime(2026, 4, 14).millisecondsSinceEpoch,
    amountCents: -1250000,
    rawDescription: merchant,
    normalizedMerchant: merchant,
    pending: false,
  );

  for (final double width in [320, 390, 1200]) {
    testWidgets('a contributor is fully readable at ${width.toInt()} wide', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoriesListProvider.overrideWith(
              (ref) async => const <SpendCategory>[],
            ),
            transactionsListProvider.overrideWith((ref) async => [transaction]),
          ],
          child: MaterialApp(
            theme: ETheme.material3Dark,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => TrendPointContributorsSheet.show(
                    context,
                    seriesName: 'Lifestyle cost',
                    tapDate: DateTime(2026, 2, 10),
                    linePaceCents: 12000000,
                    contributors: [
                      TrendPointContributor(
                        transaction: transaction,
                        smoothedContributionCents: 750000,
                        rawAmountCents: transaction.amountCents,
                      ),
                    ],
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      for (final String text in [
        merchant,
        r'-$12,500.00',
        'Apr 14, 2026',
        'Uncategorized',
      ]) {
        final Rect bounds = tester.getRect(find.text(text));
        expect(bounds.left, greaterThanOrEqualTo(0), reason: text);
        expect(bounds.right, lessThanOrEqualTo(width), reason: text);
        expect(bounds.width, greaterThan(40), reason: text);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
