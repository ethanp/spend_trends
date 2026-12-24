import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/accounts/account_kind.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dining_household.dart';

void main() {
  final household = _OverlappingHomes();
  final SpendingComparison comparison = household.comparison;
  final SpendingTotals recorded = comparison.later;
  final ConsciousSpendingWindowTotals allocation = household.allocation;
  final RetirementStartingPoint plan = household.startingPoint;

  test('cash spending reconciles to primary home, exclusions and equity', () {
    expect(recorded.spendingCents, 312893);
    expect(recorded.principalCents, 75000);
    expect(recorded.excludedCents, 92560);
    expect(recorded.lifestyleCents, 145333);
    expect(recorded.excludedTransactions.map((charge) => charge.id), [
      'old mortgage',
      'moving truck',
    ]);
    expect(
      recorded.principalPayments
          .singleWhere((payment) => payment.isHomeOverlap)
          .cents,
      25000,
    );
    final CategoryChange housing = comparison.categories.singleWhere(
      (category) => category.categoryId == SpecialCategory.housing.id,
    );
    expect(housing.later.purchaseCents, 170000);
    expect(housing.later.principalCents, 50000);
    expect(housing.later.lifestyleCents, 120000);
    expect(
      comparison.history
          .where((entry) => recorded.period.contains(entry.day))
          .fold<int>(0, (sum, entry) => sum + entry.lifestyleCents),
      145333,
    );
    expect(
      comparison.categories.fold<int>(
        0,
        (sum, category) => sum + category.later.lifestyleCents,
      ),
      145333,
    );
  });

  test('investment deposits, withdrawals, payroll, transfers and cash stay distinct', () {
    expect(recorded.payCents, 540000);
    expect(recorded.takeHomeCents, 500000);
    expect(recorded.payrollContributionCents, 40000);
    expect(recorded.investmentCents, 175000);
    expect(recorded.transferCents, 100000);
    expect(recorded.savingsCents, 127107);
    expect(allocation.savingsCents, 127107);
    expect(allocation.unclassifiedCents, 3333);
    expect(allocation.excludedFromLifestyleCents, 92560);
    expect(allocation.centsByArea, {
      ConsciousSpendingArea.fixedCosts: 120000,
      ConsciousSpendingArea.guiltFree: 22000,
      ConsciousSpendingArea.investments: 175000,
    });
  });

  test('daily money in and out add up to the period, principal kept', () {
    final List<DailyCashFlow> flows = comparison.cashFlow
        .where((flow) => recorded.period.contains(flow.day))
        .toList();
    expect(flows.fold<int>(0, (sum, flow) => sum + flow.inCents), 540000);
    expect(flows.fold<int>(0, (sum, flow) => sum + flow.outCents), 237893);
    expect(recorded.moneyInCents, 540000);
    expect(recorded.moneyOutCents, 237893);
    expect(
      recorded.moneyInCents - recorded.moneyOutCents,
      recorded.savingsCents + recorded.investmentCents,
    );
  });

  test('retirement starts with the same 365 days, omitting housing', () {
    expect(plan.nonHousingSpendingAnnual, 253.33);
    expect(plan.nonHousingCentsByCategoryId, {'cat_dining': 22000, null: 3333});
    expect(plan.takeHomeAnnual, 5000);
    expect(plan.payrollContributionsAnnual, 400);
    final CategoryChange dining = comparison.categories.singleWhere(
      (category) => category.categoryId == 'cat_dining',
    );
    expect(dining.later.transactions.map((charge) => charge.id), [
      'annual dinner',
      'refund',
    ]);
    expect(dining.later.purchaseCount, 1);
    expect(dining.later.averagePurchaseCents, 25000);
    expect(dining.later.refundCents, 3000);
  });
}

class _OverlappingHomes() {
  final DateTime today = DateTime(2026, 11, 30);
  final categories = DiningHousehold.trip.categories;
  final List<Account> accounts = [
    ...DiningHousehold.trip.accounts,
    for (final id in ['old', 'new', 'brokerage'])
      Account(
        id: id,
        externalId: id,
        name: id,
        currency: 'USD',
        balanceCents: 0,
        status: AccountStatus.ok,
        kind: id == 'brokerage' ? AccountKind.investment : AccountKind.loans,
      ),
  ];

  final List<LifeEvent> lifeEvents = [
    HomeOwnership(
      id: 'move',
      title: 'New home',
      startedOn: DateTime(2026, 10, 1),
      price: 200000,
      downPayment: 40000,
      mortgage: null,
      insuranceAnnual: 0,
      hoaAnnual: 0,
      maintenancePercent: 0,
      propertyTaxPercent: 0,
    ),
  ];

  final List<AccountBalanceSnapshot> snapshots = [
    for (final id in ['new', 'old']) ...[
      AccountBalanceSnapshot(
        id: '$id-before',
        accountId: id,
        balanceCents: -10000000,
        recordedDay: CalendarDay.of(2026, id == 'new' ? 10 : 9, 15),
      ),
      AccountBalanceSnapshot(
        id: '$id-after',
        accountId: id,
        balanceCents: id == 'new' ? -9950000 : -9975000,
        recordedDay: CalendarDay.of(2026, 11, 1),
      ),
    ],
  ];

  List<BankTransaction> get transactions {
    final String housing = SpecialCategory.housing.id;
    final String investment = SpecialCategory.investments.id;
    final String income = SpecialCategory.income.id;
    BankTransaction entry(
      String id,
      int cents,
      String? category, {
      String account = 'checking',
      bool excluded = false,
      DateTime? posted,
      String? recurring,
    }) => BankTransaction(
      id: id,
      accountId: account,
      externalId: id,
      postedAtMillis: (posted ?? today).millisecondsSinceEpoch,
      amountCents: cents,
      rawDescription: id,
      normalizedMerchant: id,
      pending: false,
      categoryId: category,
      excludedFromLifestyleCosts: excluded,
      recurringSeries: recurring,
    );
    return [
      entry('pay', 500000, income),
      entry('payroll', 40000, investment, account: 'brokerage'),
      entry('brokerage deposit', -70000, investment),
      entry('brokerage withdrawal', 10000, investment),
      entry('transfer', -100000, SpecialCategory.transfer.id),
      entry('sale', 800000, SpecialCategory.assetSale.id),
      entry('new mortgage', -170000, housing),
      entry('servicer copy', 170000, housing, account: 'new'),
      entry('old mortgage', -110005, housing, excluded: true),
      entry('moving truck', -7555, 'cat_transit', excluded: true),
      entry(
        'annual dinner',
        -25000,
        'cat_dining',
        posted: DateTime(2025, 12),
        recurring: 'annual',
      ),
      entry('refund', 3000, 'cat_dining'),
      entry('unclassified', -3333, null),
      entry('tomorrow', -90000, 'cat_dining', posted: DateTime(2026, 12)),
      entry('future pay', 10000, income, posted: DateTime(2026, 12)),
      entry(
        'old charge',
        -100,
        'cat_dining',
        posted: DateTime(2025, 11, 30, 23, 59),
      ),
    ];
  }

  SpendingComparison get comparison => SpendingComparison.from(
    today: today.calendarDay,
    periods: ComparisonPeriods.endingOn(today.calendarDay),
    transactions: transactions,
    categories: categories,
    accounts: accounts,
    balanceSnapshots: snapshots,
    lifeEvents: lifeEvents,
  );

  ConsciousSpendingWindowTotals get allocation =>
      ConsciousSpendingNumbers.endingOn(
        today: today,
        transactions: transactions,
        categories: categories,
        accounts: accounts,
        balanceSnapshots: snapshots,
        lifeEvents: lifeEvents,
      ).totalsFor(ConsciousSpendingWindow.oneYear);

  RetirementStartingPoint get startingPoint => RetirementStartingPoint.from(
    today: today,
    transactions: transactions,
    categories: categories,
    accounts: accounts,
    ownedAssets: const [],
  );
}
