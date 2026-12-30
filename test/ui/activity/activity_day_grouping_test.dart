import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_day_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BankTransaction transaction(String id, String? categoryId, int day) =>
      BankTransaction(
        id: id,
        accountId: 'checking',
        externalId: id,
        postedAtMillis: DateTime(2024, 3, day, 12).millisecondsSinceEpoch,
        amountCents: -100,
        rawDescription: id,
        normalizedMerchant: id,
        pending: false,
        categoryId: categoryId,
      );

  test('each day names a category once, in the order it first appears', () {
    const categories = {
      'groceries': SpendCategory(
        id: 'groceries',
        name: 'Groceries',
        sortOrder: 0,
        archived: false,
      ),
    };
    final listItems = ActivityDayGrouping.items([
      transaction('a', 'groceries', 2),
      transaction('b', null, 2),
      transaction('c', 'groceries', 2),
      transaction('d', 'deleted category', 2),
      transaction('e', 'groceries', 1),
    ], categories);

    expect(
      [
        for (final listItem in listItems)
          switch (listItem) {
            ActivityDayHeader() => 'day',
            ActivityDayCategoryGroup(:final category, :final transactions) =>
              '${category?.name}: ${transactions.map((each) => each.id).join()}',
          },
      ],
      ['day', 'Groceries: ac', 'null: bd', 'day', 'Groceries: e'],
    );
  });
}
