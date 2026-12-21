import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dining_household.dart';

void main() {
  group('Dining', _diningStories);
  group('Calendar boundaries', _calendarPeriods);
  test(
    'annual category contributions reconcile through half cents and refunds',
    () {
      final periods = ComparisonPeriods(
        earlier: SpendingPeriod(
          firstDay: CalendarDay.of(2026, 1, 1),
          lastDay: CalendarDay.of(2026, 1, 2),
        ),
        later: SpendingPeriod(
          firstDay: CalendarDay.of(2026, 1, 3),
          lastDay: CalendarDay.of(2026, 1, 5),
        ),
      );
      final comparison = _compare([
        _posting(DateTime(2026, 1, 1), -1),
        _posting(DateTime(2026, 1, 2), -1, categoryId: 'cat_transit'),
        _posting(DateTime(2026, 1, 3), 1),
        _posting(DateTime(2026, 1, 5), 1, categoryId: 'cat_transit'),
      ], periods: periods);
      expect(comparison.earlier.annualLifestyleCents, 365);
      expect(comparison.later.annualLifestyleCents, -243);
      expect(
        comparison.categories.fold<int>(
          0,
          (sum, category) => sum + category.changeCents!,
        ),
        -608,
      );
      expect(comparison.annualLifestyleChangeCents, -608);
    },
  );
  group('History coverage', _coverage);
}

void _diningStories() {
  for (final household in DiningHousehold.values) {
    test('${household.name} adds exactly 2,400 dollars to dining', () {
      final SpendingComparison comparison = household.comparison;
      expect(comparison.coverageWarnings, isEmpty);
      expect(comparison.earlier.lifestyleCents, 3660000);
      expect(comparison.later.lifestyleCents, 3840000);
      expect(comparison.lifestyleChangeCents, 180000);
      expect(comparison.categories.map((change) => change.name), [
        'Dining',
        'Transportation',
        'Groceries',
        'Housing',
      ]);
      expect(comparison.categories.map((change) => change.changeCents), [
        240000,
        -60000,
        0,
        0,
      ]);
      final CategoryChange dining = comparison.categories.first;
      expect(dining.earlier.purchaseCount, 12);
      expect(dining.later.lifestyleCents, 360000);
      expect(dining.annualChangeCents, 240000);
      final CategorySpending charges = dining.later;
      if (household == DiningHousehold.trip) {
        expect(charges.purchaseCount, 18);
        expect(charges.averagePurchaseCents, 20000);
        final trip = SpendingPeriod.chapter(
          household.lifeEvents.last,
          comparison.asOf,
        );
        expect(
          charges.transactions
              .where((charge) => trip.contains(charge.postedDay))
              .map((charge) => charge.amountCents),
          List.filled(6, -40000),
        );
      } else {
        expect(charges.purchaseCount, 36);
        expect(charges.averagePurchaseCents, 10000);
        for (var month = 1; month <= 12; month++) {
          expect(
            charges.transactions
                .where((charge) => charge.postedDay.month == month)
                .map((charge) => charge.amountCents),
            [-10000, -10000, -10000],
          );
        }
      }
    });
  }
}

void _calendarPeriods() {
  test('last 365 days end today with no gap across leap day or DST', () {
    final periods = ComparisonPeriods.endingOn(CalendarDay.of(2024, 3, 10));
    expect(periods.earlier.firstDay.isoDate, '2022-03-12');
    expect(periods.earlier.lastDay.isoDate, '2023-03-11');
    expect(periods.later.firstDay.isoDate, '2023-03-12');
    expect(periods.later.lastDay.isoDate, '2024-03-10');
    expect(periods.later.days, 365);
    expect(periods.overlapDays, 0);
    expect(
      () => SpendingPeriod(
        firstDay: periods.later.firstDay,
        lastDay: periods.earlier.lastDay,
      ),
      throwsArgumentError,
    );
  });

  test(
    'recent events shorten both sides and ongoing chapters include today',
    () {
      final start = DateTime(2024, 2, 29);
      final today = CalendarDay.of(2024, 3, 1);
      final ongoing = Milestone(
        id: 'move',
        title: 'New home',
        startedOn: start,
      );
      final periods = ComparisonPeriods.around(ongoing, today: today);
      expect(periods.earlier.firstDay.isoDate, '2024-02-27');
      expect(periods.earlier.lastDay.isoDate, '2024-02-28');
      expect(periods.later.firstDay.isoDate, '2024-02-29');
      expect(periods.later.lastDay, today);
      expect(SpendingPeriod.chapter(ongoing, today).days, 2);
      final point = Milestone(
        id: 'date',
        title: 'Event',
        startedOn: start,
        endedOn: start,
      );
      expect(SpendingPeriod.chapter(point, today).days, 1);
    },
  );

  test(
    'overlapping periods count the shared day once in each observed total',
    () {
      final periods = ComparisonPeriods(
        earlier: SpendingPeriod(
          firstDay: CalendarDay.of(2024, 2, 28),
          lastDay: CalendarDay.of(2024, 2, 29),
        ),
        later: SpendingPeriod(
          firstDay: CalendarDay.of(2024, 2, 29),
          lastDay: CalendarDay.of(2024, 3, 2),
        ),
      );
      final comparison = _compare([
        _posting(DateTime(2024, 2, 27, 23, 59), -1999),
        _posting(DateTime(2024, 2, 28), -100, categoryId: 'cat_transit'),
        _posting(DateTime(2024, 2, 29, 23, 59), -300),
        _posting(DateTime(2024, 3, 2, 23, 59), -900),
        _posting(DateTime(2024, 3, 3), -1000),
      ], periods: periods);
      expect(periods.overlapDays, 1);
      expect(comparison.usesAnnualRate, isTrue);
      expect(comparison.earlier.lifestyleCents, 400);
      expect(comparison.later.lifestyleCents, 1200);
      expect(comparison.lifestyleChangeCents, 73000);
      final CategoryChange transit = comparison.categories.last;
      expect(transit.name, 'Transportation');
      expect(transit.changeCents, -18250);
      expect(transit.later.transactions, isEmpty);
      expect(transit.later.averagePurchaseCents, isNull);
    },
  );

  test(
    'net zero retains equal opposing movements and a refund-only category',
    () {
      final comparison = _compare(
        [
          _posting(DateTime(2026, 1, 1), -800),
          _posting(DateTime(2026, 1, 2), 200),
          _posting(DateTime(2026, 1, 2, 15), -1000, categoryId: 'cat_transit'),
        ],
        periods: ComparisonPeriods.around(
          Milestone(
            id: 'day',
            title: 'Next day',
            startedOn: DateTime(2026, 1, 2),
          ),
          days: 1,
        ),
      );
      expect(comparison.lifestyleChangeCents, 0);
      expect(comparison.categories.map((change) => change.changeCents), [
        -1000,
        1000,
      ]);
      expect(comparison.categories.first.later.refundCents, 200);
      expect(comparison.categories.first.later.purchaseCount, 0);
    },
  );
}

void _coverage() {
  const household = DiningHousehold.monthly;
  test('a missing period never looks like a 100% change', () {
    final comparison = _compare(
      household.transactions.whereL(
        (transaction) => transaction.postedDay.year == 2026,
      ),
    );
    expect(comparison.canCompare, isFalse);
    expect(comparison.lifestyleChangeCents, isNull);
    expect(
      comparison.categories.every((category) => category.changeCents == null),
      isTrue,
    );
    expect(comparison.later.spendingCents, greaterThan(0));
    expect(_compare([], accounts: []).coverageWarnings, [
      'No accounts connected.',
    ]);
  });

  test('an interior gap or truncated feed blocks extrapolation', () {
    final missingMonth = _compare(
      household.transactions.whereL(
        (transaction) => transaction.postedDay.yearMonthKey != '2025-04',
      ),
    );
    expect(missingMonth.canCompare, isFalse);
    final missingEnd = _compare(household.transactions.skip(10).toList());
    expect(missingEnd.canCompare, isFalse);
    expect(missingEnd.categories.first.annualChangeCents, isNull);
  });

  test('changed coverage is distinct from a linked account handoff', () {
    final Account checking = household.accounts.single;
    final transactions = [
      ...household.transactions,
      _posting(DateTime(2026, 5, 1), -500, accountId: 'card'),
    ];
    final card = checking.copyWith(id: 'card');
    expect(
      _compare(transactions, accounts: [checking, card]).canCompare,
      isFalse,
    );
    expect(
      _compare(
        transactions,
        accounts: [
          checking,
          card.copyWith(belongsToAccountId: checking.id),
        ],
      ).canCompare,
      isTrue,
    );
  });
}

SpendingComparison _compare(
  List<BankTransaction> transactions, {
  ComparisonPeriods? periods,
  List<Account>? accounts,
}) {
  const household = DiningHousehold.monthly;
  return SpendingComparison.from(
    today: household.today.calendarDay,
    periods: periods ?? ComparisonPeriods.endingOn(household.today.calendarDay),
    transactions: transactions,
    categories: household.categories,
    accounts: accounts ?? household.accounts,
    balanceSnapshots: const [],
    lifeEvents: const [],
  );
}

BankTransaction _posting(
  DateTime posted,
  int cents, {
  String categoryId = 'cat_dining',
  String accountId = 'checking',
}) => BankTransaction(
  id: posted.toString(),
  accountId: accountId,
  externalId: posted.toString(),
  postedAtMillis: posted.millisecondsSinceEpoch,
  amountCents: cents,
  rawDescription: categoryId,
  normalizedMerchant: categoryId,
  pending: false,
  categoryId: categoryId,
);
