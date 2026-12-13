import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('activityMatchesSearch', () {
    final krogerFuel = BankTransaction(
      id: '1',
      accountId: 'a1',
      externalId: 'e1',
      postedAtMillis: DateTime(2024, 1, 1).millisecondsSinceEpoch,
      amountCents: -4523,
      rawDescription: 'KROGER FUEL 123',
      normalizedMerchant: 'KROGER FUEL',
      pending: false,
      note: 'fill up',
    );
    const checking = Account(
      id: 'a1',
      externalId: 'ext',
      name: 'Chase Checking',
      currency: 'USD',
      balanceCents: 0,
      status: AccountStatus.ok,
    );
    const transport = SpendCategory(
      id: 'c1',
      name: 'Transport',
      sortOrder: 0,
      archived: false,
    );

    test('empty query matches everything', () {
      expect(
        activityMatchesSearch(transaction: krogerFuel, query: '  '),
        isTrue,
      );
    });

    test('ANDs space-separated terms case-insensitively', () {
      expect(
        activityMatchesSearch(
          transaction: krogerFuel,
          query: 'kroger fuel',
          account: checking,
          category: transport,
        ),
        isTrue,
      );
      expect(
        activityMatchesSearch(
          transaction: krogerFuel,
          query: 'kroger grocery',
          category: transport,
        ),
        isFalse,
      );
    });

    test('matches across description, category, account, note, amount', () {
      expect(
        activityMatchesSearch(
          transaction: krogerFuel,
          query: 'transport chase fill 45.23',
          account: checking,
          category: transport,
        ),
        isTrue,
      );
    });

    test('amount matches without thousands separator or cents', () {
      final check = BankTransaction(
        id: '2',
        accountId: 'a1',
        externalId: 'e2',
        postedAtMillis: DateTime(2024, 1, 2).millisecondsSinceEpoch,
        amountCents: -213625,
        rawDescription: 'CHECK 1042',
        normalizedMerchant: 'CHECK',
        pending: false,
      );
      for (final query in [
        '2136',
        '2136.25',
        r'$2136',
        '2,136',
        r'$2,136.25',
      ]) {
        expect(
          activityMatchesSearch(transaction: check, query: query),
          isTrue,
          reason: query,
        );
      }
      expect(activityMatchesSearch(transaction: check, query: '2137'), isFalse);
    });
  });
}
