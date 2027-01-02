import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/amazon_orders/whole_foods_order.dart';
import 'package:finances/domain/transactions/transaction.dart';

/// Which bank charges paid which Whole Foods orders, by amount and day alone:
/// the bank text says only Amazon.
///
/// A match is given only when it is the single possibility. [orders] must hold
/// the orders that only may be Whole Foods as well: a charge one of those could
/// explain is not certain either.
class WholeFoodsChargeMatches({
  required final List<WholeFoodsOrder> orders,
  required final List<BankTransaction> transactions,
}) {
  /// A charge posts from the day of the order to this many days after it.
  static const daysToPost = 10;

  /// Amazon charges an order in parts when it ships in parts.
  static const _mostPartsOfACharge = 4;

  late final Map<String, List<List<BankTransaction>>> _waysPaidByOrderId = {
    for (final order in orders) order.id: _waysPaid(order),
  };

  late final Map<String, Set<String>> _orderIdsByChargeId = () {
    final orderIdsByChargeId = <String, Set<String>>{};
    for (final MapEntry(key: orderId, value: waysPaid)
        in _waysPaidByOrderId.entries) {
      for (final charge in waysPaid.expand((parts) => parts)) {
        orderIdsByChargeId.putIfAbsent(charge.id, () => {}).add(orderId);
      }
    }
    return orderIdsByChargeId;
  }();

  /// The charge, or the parts of it, that paid [order]; empty when none or
  /// more than one possibility fits.
  List<BankTransaction> chargesFor(WholeFoodsOrder order) {
    final List<List<BankTransaction>> waysPaid = _waysPaidByOrderId[order.id]!;
    if (waysPaid.length != 1) return const [];
    final bool fitsNoOtherOrder = waysPaid.single.every(
      (charge) => _orderIdsByChargeId[charge.id]!.length == 1,
    );
    return fitsNoOtherOrder ? waysPaid.single : const [];
  }

  /// Every charge of the order's total, and every set of charges on one day
  /// and card that adds up to it.
  List<List<BankTransaction>> _waysPaid(WholeFoodsOrder order) {
    final int? totalCents = order.totalCents;
    if (totalCents == null || totalCents <= 0) return const [];
    for (final pending in [false, true]) {
      final chargesByDayAndCard = <String, List<BankTransaction>>{};
      for (final transaction in transactions) {
        if (transaction.pending == pending &&
            transaction.isOutflow &&
            -transaction.amountCents <= totalCents &&
            transaction.isFromAmazonOrder &&
            _postsInTime(transaction, order.orderedDay)) {
          chargesByDayAndCard
              .putIfAbsent(
                '${transaction.accountId}|${transaction.postedDay.sinceEpoch}',
                () => [],
              )
              .add(transaction);
        }
      }
      final ways = [
        for (final charges in chargesByDayAndCard.values)
          ..._partsAddingUpTo(totalCents, charges, _mostPartsOfACharge),
      ];
      // A pending charge can stay beside the posted one that replaced it, so it
      // counts only until something posts.
      if (ways.isNotEmpty) return ways;
    }
    return const [];
  }

  static Iterable<List<BankTransaction>> _partsAddingUpTo(
    int cents,
    List<BankTransaction> charges,
    int mostParts,
  ) sync* {
    for (final (index, charge) in charges.indexed) {
      final int remainingCents = cents + charge.amountCents;
      if (remainingCents == 0) yield [charge];
      if (remainingCents <= 0 || mostParts == 1) continue;
      for (final otherParts in _partsAddingUpTo(
        remainingCents,
        charges.sublist(index + 1),
        mostParts - 1,
      )) {
        yield [charge, ...otherParts];
      }
    }
  }

  static bool _postsInTime(BankTransaction transaction, CalendarDay day) {
    final int daysLater = transaction.postedDay.sinceEpoch - day.sinceEpoch;
    return daysLater >= 0 && daysLater <= daysToPost;
  }
}
