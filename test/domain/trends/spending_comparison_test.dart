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
  group('One-off charges', _oneOffs);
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
      // Ranked by the repeating part, so a single trip falls below the
      // cheaper train pass.
      expect(
        comparison.categories.map((change) => change.name),
        household == DiningHousehold.trip
            ? ['Transportation', 'Dining', 'Groceries', 'Housing']
            : ['Dining', 'Transportation', 'Groceries', 'Housing'],
      );
      final CategoryChange dining = comparison.categories.singleWhere(
        (change) => change.name == 'Dining',
      );
      expect(dining.changeCents, 240000);
      if (household == DiningHousehold.trip) {
        expect(dining.oneOffCents, 240000);
        expect(dining.repeatingCents, 0);
        expect(dining.differences, isEmpty);
        expect(
          dining.later.transactions.where(dining.later.isOneOff).length,
          6,
        );
      } else {
        expect(dining.oneOffCents, 0);
        expect(dining.repeatingCents, 240000);
        expect(dining.differences.map((difference) => difference.caption), [
          'New: Elm Street Bistro, Orchard Kitchen',
        ]);
      }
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
  test('side-by-side years end on the compared period totals', () {
    final SpendingComparison comparison = DiningHousehold.trip.comparison;
    final columns = comparison.periodsSideBySide;
    expect(columns.map((column) => column.period.lastDay.year), [2025, 2026]);
    for (final (column, totals) in [
      (columns.first, comparison.earlier),
      (columns.last, comparison.later),
    ]) {
      expect(column.moneyInCents, totals.moneyInCents);
      expect(column.moneyOutCents, totals.moneyOutCents);
      expect(column.hasEmptyMonth, isFalse);
    }
  });

  test('a year history only partly spans gets no column', () {
    const household = DiningHousehold.trip;
    final comparison = SpendingComparison.from(
      today: household.today.calendarDay,
      periods: ComparisonPeriods.endingOn(household.today.calendarDay),
      transactions: household.transactions
          .where(
            (transaction) =>
                transaction.postedDay.isAfter(CalendarDay.of(2025, 3, 1)),
          )
          .toList(),
      categories: household.categories,
      accounts: household.accounts,
      balanceSnapshots: const [],
      lifeEvents: household.lifeEvents,
    );
    expect(comparison.periodsSideBySide.single.period, comparison.later.period);
  });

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

void _oneOffs() {
  const household = DiningHousehold.monthly;
  CategoryChange dining(
    List<BankTransaction> extra, {
    ComparisonPeriods? periods,
  }) => _compare([
    ...household.transactions,
    ...extra,
  ], periods: periods).categories.singleWhere((c) => c.name == 'Dining');

  List<BankTransaction> monthly(
    String Function(int month) payee, {
    int cents = -300000,
  }) => [
    for (var month = 1; month <= 9; month++)
      _posting(
        DateTime(2026, month, 3),
        cents - month * 100,
        merchant: payee(month),
      ),
  ];

  test('a bill whose payee is renamed every month is regular', () {
    final CategoryChange renamed = dining(
      monthly((month) => '${String.fromCharCode(64 + month)} SERVICING'),
    );
    expect(renamed.oneOffCents, 0);
  });

  test('a bill with a date in its text keeps one payee', () {
    final posting = _posting(
      DateTime(2026, 1, 3),
      -100,
      merchant: 'ACME LENDING ACH PMT 260103~ TRAN: A',
    );
    expect(posting.payeeName, 'ACME LENDING ACH PMT');
    expect(posting.payeeKey, 'ACME LENDING ACH');
  });

  test('one payee under a processor prefix or company suffix', () {
    for (final merchant in ['PAYPAL *ACME', 'ACME INS', 'ACMEXXXXXXXX']) {
      expect(
        _posting(DateTime(2026, 1, 3), -100, merchant: merchant).payeeKey,
        'ACME',
      );
    }
  });

  test('a yearly bill is regular, a single large charge is not', () {
    final CategoryChange change = dining([
      _posting(DateTime(2025, 4, 9), -60000, merchant: 'Yearly club'),
      _posting(DateTime(2026, 4, 13), -60000, merchant: 'Yearly club'),
      _posting(DateTime(2026, 6, 2), -150000, merchant: 'Banquet hall'),
    ]);
    expect(change.oneOffCents, 150000);
  });

  List<BankTransaction> duesUnderThreeNames() => [
    _posting(DateTime(2024, 5, 9), -150000, merchant: 'Elm Court Board'),
    _posting(DateTime(2025, 5, 6), -150000, merchant: 'Elm Residents'),
    _posting(DateTime(2026, 6, 2), -160000, merchant: 'Association dues'),
  ];

  test('yearly dues stay regular through payee renames', () {
    expect(dining(duesUnderThreeNames()).oneOffCents, 0);
  });

  test('two renamed charges a year apart may be chance', () {
    final CategoryChange change = dining(duesUnderThreeNames().sublist(1));
    expect(change.oneOffCents, 10000);
  });

  test('a price paid between the yearly charges is not yearly', () {
    final CategoryChange change = dining([
      ...duesUnderThreeNames(),
      _posting(DateTime(2025, 11, 4), -155000, merchant: 'Banquet hall'),
    ]);
    expect(change.oneOffCents, -145000);
  });

  test('a large refund of a one-off nets against it', () {
    final CategoryChange change = dining([
      _posting(DateTime(2026, 6, 2), -150000, merchant: 'Banquet hall'),
      _posting(DateTime(2026, 6, 20), 150000, merchant: 'Banquet hall'),
    ]);
    expect(change.oneOffCents, 0);
    expect(change.repeatingCents, 240000);
  });

  test('parts add to the change at an annual rate', () {
    final CategoryChange change = dining(
      [_posting(DateTime(2026, 6, 2), -150001, merchant: 'Banquet hall')],
      periods: ComparisonPeriods(
        earlier: SpendingPeriod(
          firstDay: CalendarDay.of(2025, 1, 1),
          lastDay: CalendarDay.of(2025, 4, 10),
        ),
        later: SpendingPeriod(
          firstDay: CalendarDay.of(2026, 1, 1),
          lastDay: CalendarDay.of(2026, 7, 19),
        ),
      ),
    );
    expect(change.oneOffCents, (150001 * 365 / 200).round());
    expect(change.oneOffCents! + change.repeatingCents!, change.changeCents);
  });

  test('incomplete history splits nothing', () {
    final CategoryChange change = _compare(
      household.transactions.whereL((t) => t.postedDay.year == 2026),
    ).categories.first;
    expect(change.repeatingCents, isNull);
    expect(change.differences, isEmpty);
  });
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
  String? merchant,
}) => BankTransaction(
  id: '$posted $cents',
  accountId: accountId,
  externalId: '$posted $cents',
  postedAtMillis: posted.millisecondsSinceEpoch,
  amountCents: cents,
  rawDescription: merchant ?? categoryId,
  normalizedMerchant: merchant ?? categoryId,
  pending: false,
  categoryId: categoryId,
);
