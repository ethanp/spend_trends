import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/transactions/recurring_payments.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = CalendarDay.of(2026, 3, 31);
  final ledger = <BankTransaction>[];
  void post(
    String name,
    int month,
    int day,
    int dollars, {
    int year = 2026,
    String account = 'checking',
    String? series,
    SpecialCategory? category,
    bool pending = false,
    bool outsidePlan = false,
  }) {
    ledger.add(
      BankTransaction(
        id: ledger.length.toString(),
        accountId: account,
        externalId: ledger.length.toString(),
        postedAtMillis: DateTime(year, month, day).millisecondsSinceEpoch,
        amountCents: -100 * dollars,
        rawDescription: name,
        normalizedMerchant: name,
        pending: pending,
        categoryId: category?.id,
        recurringSeries: series,
        excludedFromLifestyleCosts: outsidePlan,
      ),
    );
  }

  RecurringPayments schedule() =>
      RecurringPayments(transactions: ledger, accounts: const {}, today: today);
  setUp(ledger.clear);

  test('rent, changing utilities and annual membership cost 1620 a month', () {
    for (var month = 1; month <= 3; month++) {
      post('Rent', month, 1, 1500, category: SpecialCategory.housing);
      post('Power', month, 6, 65 + 15 * month);
    }
    post('Music', 3, 20, 120, year: 2025);
    post('Music', 3, 20, 120);
    final bills = schedule();
    expect(bills.monthlyCents, 162000);
    expect(bills.annualCents, 1944000);
    expect(bills.payments.map((bill) => bill.name), ['Rent', 'Power', 'Music']);
  });

  test('rotating prices remain one monthly bill across February', () {
    for (var month = 1; month <= 12; month++) {
      post('Power', month + 1, 0, 100 + month % 3, year: 2025);
    }
    final bill = schedule().payments.single;
    expect(bill.frequency, PaymentFrequency.monthly);
    expect(bill.charges, hasLength(12));
    expect(bill.expected, CalendarDay.of(2026, 1, 31));
    post('Unrelated', 2, 10, 12);
    expect(schedule().payments, isEmpty);
  });

  test('monthly payment expires after five quiet days past its estimate', () {
    for (var month = 1; month <= 3; month++) {
      post('Rent', month, 1, 900);
    }
    post('Canceled', 1, 26, 5, year: 2025);
    post('Canceled', 2, 26, 5, year: 2025);
    post('Canceled', 3, 26, 5, year: 2025);
    post('Old', 12, 25, 10, year: 2025);
    post('Old', 1, 25, 10);
    post('Old', 2, 25, 10);
    post('Late', 12, 26, 10, year: 2025);
    post('Late', 1, 26, 10);
    post('Late', 2, 26, 10);
    post('Other', 3, 31, 1);
    expect(schedule().payments.map((bill) => bill.name), ['Late', 'Rent']);
  });

  test(
    'transfers and a named first charge need review, both loan payments count',
    () {
      for (var month = 1; month <= 3; month++) {
        post('Loan', month, 1, 500, outsidePlan: true);
        post('Loan', month, 1, 600, account: 'joint');
        post('Transfer', month, 4, 700, category: SpecialCategory.transfer);
        post('Investment', month, 4, 50, category: SpecialCategory.investments);
        post('Reversed', month, 4, 99);
        post('Reversed', month, 4, -99);
        post('Temporary', month, 4, 80, pending: true);
      }
      post('Stream', 3, 15, 20, series: 'Movies');
      post('Future', 4, 5, 30, series: 'Future');
      final bills = schedule();
      expect(bills.monthlyCents, 110000);
      expect(
        bills.payments
            .where((bill) => bill.needsReview)
            .map((bill) => bill.name),
        unorderedEquals(['Movies', 'Transfer']),
      );
    },
  );

  test('two subscriptions billed together survive another store purchase', () {
    for (var month = 1; month <= 3; month++) {
      post('Store', month, 1, 9);
      post('Store', month, 1, 12);
    }
    post('Store', 3, 3, 500);
    expect(schedule().monthlyCents, 2100);
  });

  test('weekly and fortnightly charges use 52 and 26 payments', () {
    for (var week = 0; week < 3; week++) {
      post('Tutor', 3, 31 - week * 7, 50);
      post('Gym', 3, 31 - week * 14, 20);
    }
    expect(schedule().annualCents, 312000);
  });
}
