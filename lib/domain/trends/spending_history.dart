part of 'spending_comparison.dart';

/// A signed contribution to lifestyle costs. A null [transactionId] denotes
/// principal inferred from balances or loan terms, dated independently.
class const DailySpending({
  required final CalendarDay day,
  required final String? categoryId,
  required final int lifestyleCents,
  final String? transactionId,
});

class _SpendingHistory({
  required final CalendarDay today,
  required final ComparisonPeriods periods,
  required List<Account> accounts,
  required List<SpendCategory> categories,
}) {
  final _PeriodActivity earlier = _PeriodActivity(periods.earlier);
  final _PeriodActivity later = _PeriodActivity(periods.later);
  final CashFlowBreakdown _breakdown = CashFlowBreakdown(
    categories: categories,
    accounts: accounts,
  );
  final Map<String, Account> _accounts = {
    for (final account in accounts) account.id: account,
  };
  final Map<String, String> _categoryNames = {
    SpecialCategory.housing.id: SpecialCategory.housing.name,
    for (final category in categories) category.id: category.name,
  };
  final lifestyle = <DailySpending>[];
  final _transactions = <BankTransaction>[];
  CalendarDay? _firstDay;

  void record(BankTransaction transaction) {
    final CalendarDay day = transaction.postedDay;
    if (day.isAfter(today)) return;
    if (_firstDay == null || day.isBefore(_firstDay!)) _firstDay = day;
    _transactions.add(transaction);

    final CashFlowContribution contribution = _breakdown.contributionOf(
      transaction,
    );
    final String accountId =
        _accounts[transaction.accountId]?.belongsToAccountId ??
        transaction.accountId;
    earlier.include(transaction, contribution, accountId);
    later.include(transaction, contribution, accountId);
    if (contribution.lifestyleSpendingCents == 0) return;
    lifestyle.add(
      DailySpending(
        day: day,
        categoryId: transaction.categoryId,
        transactionId: transaction.id,
        lifestyleCents: contribution.lifestyleSpendingCents,
      ),
    );
  }

  void recordPrincipal(MortgagePrincipalPayment payment) {
    earlier.includePrincipal(payment);
    later.includePrincipal(payment);
    if (payment.isHomeOverlap) return;
    lifestyle.add(
      DailySpending(
        day: payment.day,
        categoryId: SpecialCategory.housing.id,
        lifestyleCents: -payment.cents,
      ),
    );
  }

  CalendarDay? get historyStart {
    if (_firstDay == null) return null;
    final CalendarDay floor = BankTransaction.completeHistoryStart.calendarDay;
    return _firstDay!.isBefore(floor) ? floor : _firstDay!;
  }

  CalendarDay? get historyEnd =>
      SpendingComparison.coveredThrough(today, _transactions, _accounts.values);

  /// Different active accounts can indicate a missing feed even if other
  /// accounts span both periods.
  List<String> get coverageWarnings {
    if (_accounts.isEmpty) return ['No accounts connected.'];
    final CalendarDay? start = historyStart;
    final CalendarDay? end = historyEnd;
    if (start == null || end == null) return ['No transaction history.'];
    return [
      if (earlier.period.firstDay.isBefore(start) ||
          later.period.firstDay.isBefore(start))
        'Reliable history starts ${start.isoDate}.',
      if (earlier.period.lastDay.isAfter(end) ||
          later.period.lastDay.isAfter(end))
        'History only runs through ${end.isoDate}.',
      if (earlier.transactions.isEmpty || later.transactions.isEmpty)
        'One or both periods have no transactions.'
      else if (earlier.hasMissingMonth || later.hasMissingMonth)
        'At least one full month has no transactions.',
      if (earlier.contributors.difference(later.contributors).isNotEmpty ||
          later.contributors.difference(earlier.contributors).isNotEmpty)
        'Different accounts contributed in each period. Check account coverage.',
    ];
  }

  List<CategoryChange> rankedCategories({required bool canCompare}) {
    final Set<String?> categoryIds = {
      ...earlier.byCategory.keys,
      ...later.byCategory.keys,
    };
    final Set<String> oneOffIds = _oneOffIds(categoryIds);
    final Map<String?, CategorySpending> earlierTotals = earlier.categoryTotals(
      categoryIds,
      oneOffIds,
    );
    final Map<String?, CategorySpending> laterTotals = later.categoryTotals(
      categoryIds,
      oneOffIds,
    );
    final changes = categoryIds.mapL((categoryId) {
      final CategorySpending before = earlierTotals[categoryId]!;
      final CategorySpending after = laterTotals[categoryId]!;
      return CategoryChange._(
        categoryId: categoryId,
        name: categoryId == null
            ? 'Uncategorized'
            : _categoryNames[categoryId] ?? 'Unknown category',
        earlier: before,
        later: after,
        changeCents: !canCompare
            ? null
            : periods.usesAnnualRate
            ? after.annualLifestyleCents - before.annualLifestyleCents
            : after.lifestyleCents - before.lifestyleCents,
        oneOffCents: !canCompare
            ? null
            : periods._change(before.oneOffCents, after.oneOffCents),
        periods: periods,
      );
    });
    return List.unmodifiable(
      changes..sort(CategoryChange._bySizeOfRepeatingChange),
    );
  }

  Set<String> _oneOffIds(Set<String?> categoryIds) {
    final Map<String, BankTransaction> byId = {
      for (final transaction in _transactions) transaction.id: transaction,
    };
    final charges = <String?, List<_Charge>>{};
    for (final entry in lifestyle) {
      final BankTransaction? transaction = byId[entry.transactionId];
      if (transaction == null) continue;
      charges
          .putIfAbsent(entry.categoryId, () => [])
          .add(
            _Charge(
              transactionId: transaction.id,
              payeeKey: transaction.payeeKey,
              namesNoPayee: transaction.namesNoPayee,
              monthNumber: entry.day.year * 12 + entry.day.month,
              cents: entry.lifestyleCents,
            ),
          );
    }
    return {
      for (final categoryId in categoryIds)
        ..._OneOffCharges.among(charges[categoryId] ?? const []).transactionIds,
    };
  }
}

class _PeriodActivity(final SpendingPeriod period) {
  final CashFlowTally tally = CashFlowTally(
    firstDay: period.firstDay,
    lastDay: period.lastDay,
  );
  final transactions = <BankTransaction>[];
  final contributors = <String>{};
  final excluded = <BankTransaction>[];
  final byCategory = <String?, List<BankTransaction>>{};
  final principalPayments = <MortgagePrincipalPayment>[];
  final lifestyleCentsById = <String, int>{};
  final _activeMonths = <CalendarDay>{};
  int primaryHomePrincipalCents = 0;

  void include(
    BankTransaction transaction,
    CashFlowContribution contribution,
    String accountId,
  ) {
    if (!period.contains(transaction.postedDay)) return;
    transactions.add(transaction);
    _activeMonths.add(transaction.postedDay.startOfMonth);
    tally.add(contribution);
    if (contribution.takeHomeCents != 0 ||
        contribution.spendingCents != 0 ||
        contribution.areaCents != 0) {
      contributors.add(accountId);
    }
    if (contribution.excludedFromLifestyleCents != 0) excluded.add(transaction);
    if (contribution.lifestyleSpendingCents == 0) return;
    lifestyleCentsById[transaction.id] = contribution.lifestyleSpendingCents;
    byCategory.putIfAbsent(transaction.categoryId, () => []).add(transaction);
  }

  void includePrincipal(MortgagePrincipalPayment payment) {
    if (!period.contains(payment.day)) return;
    principalPayments.add(payment);
    tally.addMortgagePrincipal(payment);
    if (payment.isHomeOverlap) return;
    primaryHomePrincipalCents += payment.cents;
    byCategory.putIfAbsent(SpecialCategory.housing.id, () => []);
  }

  /// Use largest remainders: two 1-cent charges over two days are worth
  /// 365 cents a year together, even though each rounds to 183 alone.
  Map<String?, CategorySpending> categoryTotals(
    Set<String?> categoryIds,
    Set<String> oneOffIds,
  ) {
    final totals = <String?, CategorySpending>{};
    final remainders = <String?, int>{};
    final wholeCents = <String?, int>{};
    var totalCents = 0;
    var allocatedCents = 0;
    for (final categoryId in categoryIds) {
      final spend = CategorySpending._in(this, categoryId, oneOffIds);
      totals[categoryId] = spend;
      totalCents += spend.lifestyleCents;
      final int numerator = spend.lifestyleCents * 365;
      final int remainder = numerator % period.days;
      // Subtract before integer division to round refunds toward -infinity.
      final int floor = (numerator - remainder) ~/ period.days;
      wholeCents[categoryId] = floor;
      remainders[categoryId] = remainder;
      allocatedCents += floor;
    }
    final ranked = categoryIds.toList()
      ..sort((left, right) {
        final int order = remainders[right]!.compareTo(remainders[left]!);
        return order != 0 ? order : (left ?? '').compareTo(right ?? '');
      });
    final int pennies = period.annualCents(totalCents) - allocatedCents;
    for (final (index, categoryId) in ranked.indexed) {
      totals[categoryId]!.annualLifestyleCents =
          wholeCents[categoryId]! + (index < pennies ? 1 : 0);
    }
    return totals;
  }

  bool get hasMissingMonth {
    CalendarDay month = period.firstDay.day == 1
        ? period.firstDay
        : period.firstDay.startOfNextMonth;
    while (!month.startOfNextMonth.plusDays(-1).isAfter(period.lastDay)) {
      if (!_activeMonths.contains(month)) return true;
      month = month.startOfNextMonth;
    }
    return false;
  }
}
