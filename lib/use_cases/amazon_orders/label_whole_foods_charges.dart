import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/whole_foods_orders_repository.dart';
import 'package:finances/domain/amazon_orders/whole_foods_charge_matches.dart';
import 'package:finances/use_cases/categories/categorizer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _log = ELogger('LabelWholeFoodsCharges');

/// Notes each bank charge that paid a Whole Foods order with what it is. The
/// "whole foods order" rule matches that note and puts it in Groceries.
class LabelWholeFoodsCharges({
  required final WholeFoodsOrdersRepository _ordersRepository,
  required final TransactionsRepository _transactionsRepository,
  required final Categorizer _categorizer,
}) {
  static const chargeLabel =
      'Whole Foods order · matched to a Whole Foods pickup in Amazon order '
      'history by amount and date';

  /// Compares every saved order again, so a charge that posts late or returns
  /// under a new bank id is found on a later run. Safe to repeat: each
  /// transaction is labeled once, and what the person wrote in its note stays.
  Future<void> call() async {
    final orders = await _ordersRepository.listOrders();
    if (orders.isEmpty) return;
    // The repository lists the newest order first.
    final CalendarDay lastDay = orders.first.orderedDay.plusDays(
      WholeFoodsChargeMatches.daysToPost + 1,
    );
    final matches = WholeFoodsChargeMatches(
      orders: orders,
      transactions: await _transactionsRepository.listPostedBetween(
        orders.last.orderedDay.localMidnight,
        lastDay.localMidnight,
      ),
    );

    // Notes first: a run cut short finds them on the next and only records them.
    final noteByTransactionId = <String, String>{};
    final recordings = <Future<void> Function()>[];
    for (final order in orders.where((order) => order.isFromWholeFoodsStore)) {
      final newCharges = matches
          .chargesFor(order)
          .whereL((charge) => !order.labeledTransactionIds.contains(charge.id));
      if (newCharges.isEmpty) continue;
      for (final charge in newCharges) {
        if (charge.isNotedAsWholeFoods) continue;
        final String writtenNote = charge.note.trimmedOrEmpty;
        noteByTransactionId[charge.id] = writtenNote.isEmpty
            ? chargeLabel
            : '$writtenNote · $chargeLabel';
      }
      recordings.add(
        () => _ordersRepository.saveLabeledCharges(order.id, {
          ...order.labeledTransactionIds,
          for (final charge in newCharges) charge.id,
        }),
      );
    }

    if (noteByTransactionId.isNotEmpty) {
      await _categorizer.setNotes(noteByTransactionId);
    }
    for (final record in recordings) {
      await record();
    }
    _log.log('Labeled ${noteByTransactionId.length} Whole Foods transactions');
  }
}

final labelWholeFoodsChargesProvider = FutureProvider<LabelWholeFoodsCharges>(
  (ref) async => LabelWholeFoodsCharges(
    ordersRepository: await ref.watch(
      wholeFoodsOrdersRepositoryProvider.future,
    ),
    transactionsRepository: await ref.watch(
      transactionsRepositoryProvider.future,
    ),
    categorizer: await ref.watch(categorizerProvider.future),
  ),
);
