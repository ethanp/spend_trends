import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/sync/powersync_schema.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final snapshot = RealDataSnapshot.ofPackageUnderTest();
  test('each recurring charge is supported by distinct posted debits on one account', () async {
    final database = await snapshot.openWith(financesSchema);
    addTearDown(database.close);
    final accounts = await AccountsRepository(database).listAccounts();
    final payments = RecurringPayments(
      transactions: await TransactionsRepository(database).listAll(),
      accounts: {for (final account in accounts) account.id: account},
      today: snapshot.exportedAt.toLocal().calendarDay,
    );
    final counted = <String>{};
    expect(payments.payments.isNotEmpty, isTrue);
    for (final payment in payments.payments) {
      for (final charge in payment.charges) {
        expect(counted.add(charge.id), isTrue);
        expect(charge.isOutflow && !charge.pending, isTrue);
        expect(charge.accountId == payment.latest.accountId, isTrue);
        expect(charge.isLinkedCopilotEnrichment(payments.accounts), isFalse);
      }
      if (payment.needsReview) {
        expect(payment.annualCents == 0, isTrue);
      } else {
        expect(payment.charges.length >= 2, isTrue);
        expect(payment.expected!.isAfter(payment.latest.postedDay), isTrue);
      }
    }
  }, skip: snapshot.skipReasonUntilExported);
}
