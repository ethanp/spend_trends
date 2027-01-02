import 'dart:math' as math;

import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_kind.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/domain/trends/spending_comparison.dart';

import 'canceling_merchant_pairs.dart';
import 'transaction.dart';

enum PaymentFrequency(
  final String label,
  final int perYear,
  final int toleranceDays,
) {
  weekly('Weekly', 52, 2),
  fortnightly('Every 2 weeks', 26, 3),
  monthly('Monthly', 12, 5),
  everyTwoMonths('Every 2 months', 6, 5),
  quarterly('Quarterly', 4, 7),
  semiannual('Every 6 months', 2, 10),
  yearly('Yearly', 1, 14);

  CalendarDay nextAfter(CalendarDay day) {
    if (perYear > 12) return day.plusDays(364 ~/ perYear);
    final int month = day.month + 12 ~/ perYear;
    final int end = DateTime.utc(day.year, month + 1, 0).day;
    final bool monthEnd = day.plusDays(1).day == 1;
    return DateTime.utc(
      day.year,
      month,
      monthEnd ? end : math.min(day.day, end),
    ).calendarDay;
  }

  bool follows(CalendarDay previous, CalendarDay later) =>
      later.daysSince(nextAfter(previous)).abs() <= toleranceDays;
}

class const RecurringPayment({
  required final List<BankTransaction> charges,
  required final PaymentFrequency? frequency,
}) {
  BankTransaction get latest => charges.first;
  String get name => latest.recurringSeries.trimmedOrEmpty.isEmpty
      ? latest.payeeName
      : latest.recurringSeries!.trim();
  CalendarDay? get expected => frequency?.nextAfter(latest.postedDay);
  bool get isTransfer => SpecialCategory.isTransferId(latest.categoryId);
  bool get needsReview => frequency == null || isTransfer;
  int get annualCents =>
      needsReview ? 0 : -latest.amountCents * frequency!.perYear;

  bool activeThrough(CalendarDay through) => frequency == null
      ? through.daysSince(latest.postedDay) <= 45
      : through.daysSince(expected!) <= frequency!.toleranceDays;

  static RecurringPayment? fromNewestFirst(List<BankTransaction> charges) {
    final BankTransaction latest = charges.first;
    final bool named = latest.recurringSeries.trimmedOrEmpty.isNotEmpty;
    for (final frequency in PaymentFrequency.values) {
      var count = 1;
      while (count < charges.length &&
          frequency.follows(
            charges[count].postedDay,
            charges[count - 1].postedDay,
          )) {
        count++;
      }
      if (count >= (named || frequency.perYear <= 2 ? 2 : 3)) {
        return RecurringPayment(
          charges: charges.take(count).toList(),
          frequency: frequency,
        );
      }
    }
    if (!named) return null;
    return RecurringPayment(charges: charges, frequency: null);
  }
}

class RecurringPayments({
  required final List<BankTransaction> transactions,
  required final Map<String, Account> accounts,
  required final CalendarDay today,
}) {
  late final CalendarDay? through = SpendingComparison.coveredThrough(
    today,
    transactions,
    accounts.values,
  );
  late final List<RecurringPayment> payments = _ongoingPayments();

  /// Payments with a clear schedule: the ones the estimate adds up.
  late final List<RecurringPayment> bills = [
    for (final payment in payments)
      if (!payment.needsReview) payment,
  ];
  late final int annualCents = payments.fold<int>(
    0,
    (sum, payment) => sum + payment.annualCents,
  );
  int get monthlyCents => (annualCents / 12).round();

  /// Works out everything now that is otherwise worked out when first read.
  void findAll() {
    bills;
    annualCents;
  }

  List<RecurringPayment> _ongoingPayments() {
    final CalendarDay? end = through;
    if (end == null) return [];
    final settled = [
      for (final transaction in transactions)
        if (!transaction.pending &&
            !transaction.postedDay.isAfter(end) &&
            !transaction.isLinkedCopilotEnrichment(accounts) &&
            accounts[transaction.accountId]?.kind != AccountKind.loans)
          transaction,
    ];
    final groups = <String, List<BankTransaction>>{};
    for (final charge in CancelingMerchantPairs.excludingCancelingPairs(
      settled,
      accountsById: accounts,
    )) {
      if (!charge.isOutflow) continue;
      final bool transfer = SpecialCategory.isTransferId(charge.categoryId);
      if (!transfer && SpecialCategory.flowIds.contains(charge.categoryId)) {
        continue;
      }
      final String series = charge.recurringSeries.trimmedOrEmpty.toUpperCase();
      if (series.isEmpty && (charge.namesNoPayee || charge.payeeKey.isEmpty)) {
        continue;
      }
      final String identity = series.isEmpty
          ? 'payee:${charge.payeeKey}'
          : 'series:$series';
      groups
          .putIfAbsent('${charge.accountId}|$transfer|$identity', () => [])
          .add(charge);
    }
    final List<RecurringPayment> results = groups.values
        .expand(_schedules)
        .toList();
    results.sort((left, right) {
      final int order = (left.expected ?? end).compareTo(right.expected ?? end);
      return order != 0 ? order : left.name.compareTo(right.name);
    });
    return results;
  }

  Iterable<RecurringPayment> _schedules(List<BankTransaction> group) sync* {
    group.sort(
      (left, right) => right.postedAtMillis.compareTo(left.postedAtMillis),
    );
    final RecurringPayment? combined = RecurringPayment.fromNewestFirst(group);
    // An expired monthly bill must not reappear as a slower pattern by price.
    if (combined?.frequency != null) {
      if (combined!.activeThrough(through!)) yield combined;
      return;
    }
    // A single billing descriptor can collect several subscriptions.
    // Keep a fixed bill visible even when unrelated purchases interrupt it.
    final byPrice = <int, List<BankTransaction>>{};
    for (final charge in group) {
      byPrice.putIfAbsent(charge.amountCents, () => []).add(charge);
    }
    final separate = <RecurringPayment>[];
    for (final charges in byPrice.values) {
      if (charges.length < 2) continue;
      final RecurringPayment? payment = RecurringPayment.fromNewestFirst(
        charges,
      );
      if (payment?.frequency != null && payment!.activeThrough(through!)) {
        separate.add(payment);
      }
    }
    if (separate.isNotEmpty) {
      yield separate.first;
      yield* separate
          .skip(1)
          .where(
            (payment) => payment.latest.postedDay.isAfter(
              separate.first.charges.last.postedDay,
            ),
          );
    } else if (combined != null && combined.activeThrough(through!)) {
      yield combined;
    }
  }
}
