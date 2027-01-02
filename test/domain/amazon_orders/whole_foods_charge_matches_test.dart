import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/amazon_orders/whole_foods_charge_matches.dart';
import 'package:finances/domain/amazon_orders/whole_foods_order.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/rule_match_index.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/use_cases/amazon_orders/label_whole_foods_charges.dart';
import 'package:flutter_test/flutter_test.dart';

WholeFoodsOrder _order(
  String id,
  int day,
  int? totalCents, {
  bool hasStoreId = true,
}) => WholeFoodsOrder(
  id: id,
  orderedDay: CalendarDay.of(2026, 12, day),
  totalCents: totalCents,
  isFromWholeFoodsStore: hasStoreId,
);

BankTransaction _charge(
  String id,
  int day,
  int cents, {
  bool pending = false,
  String bankText = 'Amazon.com*A1B2C3',
  String accountId = 'card',
  String? note,
}) => BankTransaction(
  id: id,
  accountId: accountId,
  externalId: id,
  postedAtMillis: DateTime(2026, 12, day, 6).millisecondsSinceEpoch,
  amountCents: -cents,
  rawDescription: bankText,
  normalizedMerchant: bankText.toUpperCase(),
  pending: pending,
  note: note,
);

List<String> _paid(
  WholeFoodsOrder order,
  List<BankTransaction> charges, {
  List<WholeFoodsOrder> otherOrders = const [],
}) => [
  for (final charge in WholeFoodsChargeMatches(
    orders: [order, ...otherOrders],
    transactions: charges,
  ).chargesFor(order))
    charge.id,
];

void main() {
  final order = _order('order', 8, 9511);

  test('a charge fits from the day of the order to 10 days after', () {
    for (final (day, fits) in [
      (7, false),
      (8, true),
      (18, true),
      (19, false),
    ]) {
      expect(_paid(order, [_charge('a', day, 9511)]), fits ? ['a'] : isEmpty);
    }
  });

  test('parts on one day and card that add up exactly pay the order', () {
    final largePart = _charge('large', 9, 8904);
    expect(_paid(order, [largePart, _charge('small', 9, 607)]), [
      'large',
      'small',
    ]);
    expect(_paid(order, [largePart, _charge('small', 10, 607)]), isEmpty);
    expect(
      _paid(order, [largePart, _charge('small', 9, 607, accountId: 'other')]),
      isEmpty,
    );
    expect(_paid(order, [largePart, _charge('small', 9, 608)]), isEmpty);
  });

  test('nothing is matched when there is more than one possibility', () {
    expect(
      _paid(order, [_charge('a', 9, 9511), _charge('b', 12, 9511)]),
      isEmpty,
    );
    for (final hasStoreId in [true, false]) {
      expect(
        _paid(
          order,
          [_charge('a', 9, 9511)],
          otherOrders: [_order('same total', 6, 9511, hasStoreId: hasStoreId)],
        ),
        isEmpty,
      );
    }
  });

  test('a pending charge counts only until something posts', () {
    final pending = _charge('pending', 9, 9511, pending: true);
    expect(_paid(order, [pending]), ['pending']);
    expect(_paid(order, [pending, _charge('posted', 10, 9511)]), ['posted']);
  });

  test('other merchants, credits and orders without a total never match', () {
    expect(
      _paid(order, [
        _charge('store', 9, 9511, bankText: 'HARDWARE STORE'),
        _charge('pharmacy', 9, 9511, bankText: 'AMZNPharma'),
        _charge('credit', 9, -9511),
      ]),
      isEmpty,
    );
    expect(
      _paid(_order('canceled', 8, null), [_charge('a', 9, 9511)]),
      isEmpty,
    );
  });

  test('the label wins over every Amazon rule, whatever the bank text', () {
    CategorizationRule rule(
      String pattern,
      String categoryId, {
      bool exact = false,
    }) => CategorizationRule(
      id: pattern,
      matchType: exact
          ? RuleMatchType.merchantExact
          : RuleMatchType.merchantContains,
      pattern: pattern,
      categoryId: categoryId,
    );
    final rules = RuleMatchIndex([
      rule('amazon', 'shopping', exact: true),
      rule('amazon.com', 'shopping'),
      rule('amazon mktpl', 'shopping'),
      rule('amazon reta', 'shopping'),
      rule('whole foods', 'groceries'),
      rule('whole foods order', 'groceries'),
    ]);
    for (final bankText in [
      'Amazon.com*A1B2C3',
      'Amazon.com',
      'AMAZON MKTPLACE PMTS',
      'AMAZON MKTPL*A1B2C3',
      'AMAZON RETA* A1B2C3',
    ]) {
      final labeled = _charge(
        'a',
        9,
        9511,
        bankText: bankText,
        note: LabelWholeFoodsCharges.chargeLabel,
      );
      expect(labeled.isFromAmazonOrder, isTrue, reason: bankText);
      expect(rules.bestMatchingRule(labeled)?.categoryId, 'groceries');
    }
  });
}
