import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/category_spend_pace.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/categories/categories_providers.dart';
import 'package:finances/ui/categories/category_detail_screen.dart';

const _groceries = SpendCategory(
  id: 'groceries',
  name: 'Groceries',
  sortOrder: 0,
  archived: false,
);
const _dining = SpendCategory(
  id: 'dining',
  name: 'Dining',
  sortOrder: 1,
  archived: false,
);

BankTransaction _transaction({
  required String id,
  required String merchant,
  required String? categoryId,
  int day = 3,
}) => BankTransaction(
  id: id,
  accountId: 'checking',
  externalId: id,
  postedAtMillis: DateTime(2026, 10, day).millisecondsSinceEpoch,
  amountCents: -4200,
  rawDescription: merchant,
  normalizedMerchant: merchant,
  pending: false,
  categoryId: categoryId,
);

Widget _screen(String categoryId, List<BankTransaction> transactions) {
  return ProviderScope(
    overrides: [
      activityBrowseDataProvider.overrideWith(
        (ref) async => ActivityBrowseData(
          transactions: transactions,
          accounts: const <String, Account>{},
          categories: const {'groceries': _groceries, 'dining': _dining},
          rules: const [],
        ),
      ),
      categorySpendPacesProvider.overrideWith(
        (ref) async => const CategorySpendPaces(
          paces: [
            CategorySpendPace(
              categoryId: 'groceries',
              categoryName: 'Groceries',
              monthlyCentsByWindow: {CategorySpendWindow.oneYear: 51200},
            ),
          ],
          excludedFromLifestyleMonthlyCentsByWindow: {},
        ),
      ),
    ],
    child: MaterialApp(home: CategoryDetailScreen(categoryId: categoryId)),
  );
}

void main() {
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(1000, 1200);
    view.devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  testWidgets('shows the average spend strip, then only this category\'s '
      'transactions', (tester) async {
    await tester.pumpWidget(
      _screen('groceries', [
        _transaction(id: 'a', merchant: 'KROGER', categoryId: 'groceries'),
        _transaction(id: 'b', merchant: 'CHIPOTLE', categoryId: 'dining'),
        _transaction(id: 'c', merchant: 'MYSTERY', categoryId: null),
        _transaction(
          id: 'd',
          merchant: 'WHOLE FOODS',
          categoryId: 'groceries',
          day: 4,
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Average spend per month'), findsOneWidget);
    expect(find.text(r'$512'), findsOneWidget);
    expect(find.text('KROGER'), findsOneWidget);
    expect(find.text('WHOLE FOODS'), findsOneWidget);
    expect(find.text('CHIPOTLE'), findsNothing);
    expect(find.text('MYSTERY'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Average spend per month')).dy,
      lessThan(tester.getTopLeft(find.text('WHOLE FOODS')).dy),
    );
    expect(find.text('Groceries'), findsOneWidget, reason: 'header title only');
  });

  testWidgets('a category with no transactions says so', (tester) async {
    await tester.pumpWidget(
      _screen('dining', [
        _transaction(id: 'a', merchant: 'KROGER', categoryId: 'groceries'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('No transactions in this category yet.'), findsOneWidget);
  });

  testWidgets('a category that no longer exists says so', (tester) async {
    await tester.pumpWidget(_screen('deleted', const []));
    await tester.pumpAndSettle();

    expect(find.text('This category no longer exists.'), findsOneWidget);
  });
}
