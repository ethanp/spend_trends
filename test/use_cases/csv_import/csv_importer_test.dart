import 'dart:io';

import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/use_cases/csv_import/csv_importer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory csvFolder;
  late _ImportedTransactions imported;
  setUp(() {
    csvFolder = Directory.systemTemp.createTempSync('csv_importer_test');
    imported = _ImportedTransactions();
  });
  tearDown(() => csvFolder.deleteSync(recursive: true));

  Future<void> importAmount(String amountCell) =>
      CsvImporter(
        accountsRepository: _NoAccountsYet(),
        transactionsRepository: imported,
      ).importFile(
        file: File('${csvFolder.path}/statement.csv')
          ..writeAsStringSync(
            'date,amount,description\n2026-03-01,"$amountCell",Coffee Shop',
          ),
        accountName: 'Checking',
      );

  test('an amount may have a dollar sign and commas', () async {
    await importAmount(r'-$1,234.50');
    expect(imported.transactions.single.amountCents, -123450);
  });

  test('an empty amount is zero', () async {
    await importAmount('');
    expect(imported.transactions.single.amountCents, 0);
  });

  test('an amount that is no number stops the import', () async {
    await expectLater(importAmount('n/a'), throwsFormatException);
    expect(imported.transactions, isEmpty);
  });
}

class _NoAccountsYet() implements AccountsRepository {
  @override
  Future<Account?> findByExternalId(String externalId) async => null;

  @override
  Future<void> upsertAccount(Account account) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ImportedTransactions() implements TransactionsRepository {
  final List<BankTransaction> transactions = [];

  @override
  Future<bool> upsertTransaction(BankTransaction transaction) async {
    transactions.add(transaction);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
