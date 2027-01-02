import 'dart:io';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/whole_foods_orders_repository.dart';
import 'package:finances/data/sync/powersync_schema.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/use_cases/amazon_orders/label_whole_foods_charges.dart';
import 'package:finances/use_cases/categories/categorizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/sqlite_async.dart';

void main() {
  late SqliteConnection database;
  late TransactionsRepository transactions;
  late WholeFoodsOrdersRepository orders;
  late LabelWholeFoodsCharges labelWholeFoodsCharges;

  setUp(() async {
    final noExport = Directory.systemTemp.createTempSync('no_export');
    addTearDown(() => noExport.deleteSync(recursive: true));
    database = await RealDataSnapshot(noExport).openWith(financesSchema);
    addTearDown(database.close);
    transactions = TransactionsRepository(database);
    orders = WholeFoodsOrdersRepository(database);
    labelWholeFoodsCharges = LabelWholeFoodsCharges(
      ordersRepository: orders,
      transactionsRepository: transactions,
      categorizer: Categorizer(
        categoriesRepository: CategoriesRepository(database),
        transactionsRepository: transactions,
      ),
    );
    for (final (pattern, categoryId) in [
      ('amazon.com', 'shopping'),
      ('whole foods order', 'groceries'),
    ]) {
      await database.execute(
        'INSERT INTO categorization_rules (id, match_type, pattern, category_id) '
        "VALUES (?, 'merchantContains', ?, ?)",
        [pattern, pattern, categoryId],
      );
    }
  });

  Future<void> saveOrder(
    String id,
    String day,
    int cents, {
    String recognizedBy = 'storeId',
  }) => database.execute(
    'INSERT INTO amazon_whole_foods_orders '
    '(id, ordered_on, total_cents, recognized_by) VALUES (?, ?, ?, ?)',
    [id, day, cents, recognizedBy],
  );

  Future<void> post(String id, int day, int cents, {String? note}) =>
      transactions.insertTransactions([
        BankTransaction(
          id: id,
          accountId: 'card',
          externalId: id,
          postedAtMillis: DateTime(2026, 12, day, 6).millisecondsSinceEpoch,
          amountCents: cents,
          rawDescription: 'Amazon.com',
          normalizedMerchant: 'AMAZON.COM',
          pending: false,
          categoryId: 'shopping',
          categoryRuleId: 'amazon.com',
          note: note,
        ),
      ]);

  Future<BankTransaction> saved(String id) async =>
      (await transactions.listByIds({id})).single;

  test('a matched charge is labeled and moves to Groceries', () async {
    await saveOrder('order', '2026-12-08', 9511);
    await post('whole foods', 9, -9511);
    await post('other', 9, -2000);
    await labelWholeFoodsCharges();

    expect(
      (await saved('whole foods')).note,
      LabelWholeFoodsCharges.chargeLabel,
    );
    expect((await saved('whole foods')).categoryId, 'groceries');
    expect((await saved('other')).note, isNull);
    expect((await saved('other')).categoryId, 'shopping');
  });

  test('what the person wrote stays, and a removed label stays off', () async {
    await saveOrder('order', '2026-12-08', 9511);
    await post('charge', 9, -9511, note: 'For the party');
    await labelWholeFoodsCharges();
    await labelWholeFoodsCharges();
    expect(
      (await saved('charge')).note,
      'For the party · ${LabelWholeFoodsCharges.chargeLabel}',
    );

    await transactions.setNote(transactionId: 'charge', note: 'Birthday gift');
    await labelWholeFoodsCharges();
    expect((await saved('charge')).note, 'Birthday gift');
  });

  test(
    'a charge that comes back under a new bank id is labeled again',
    () async {
      await saveOrder('order', '2026-12-08', 9511);
      await post('first', 9, -9511);
      await labelWholeFoodsCharges();
      await transactions.deleteTransaction('first');
      await post('second', 10, -9511);
      await labelWholeFoodsCharges();
      expect((await saved('second')).categoryId, 'groceries');
    },
  );

  test(
    'an order that only mentions Whole Foods is not taken for one',
    () async {
      await saveOrder('order', '2026-12-08', 9511, recognizedBy: 'productText');
      await post('charge', 9, -9511);
      await labelWholeFoodsCharges();
      expect((await saved('charge')).note, isNull);
    },
  );
}
