import 'dart:convert';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/amazon_orders/amazon_order_read.dart';
import 'package:finances/domain/amazon_orders/whole_foods_order.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/sqlite_async.dart';

/// What the Chrome extension in amazon_order_reader/ saved, and the column the
/// app adds to it: the transactions labeled.
class WholeFoodsOrdersRepository(final SqliteConnection _localDatabase) {
  Future<List<WholeFoodsOrder>> listOrders() async {
    final orderRows = await _localDatabase.getAll(
      'SELECT * FROM amazon_whole_foods_orders ORDER BY ordered_on DESC, id',
    );
    return [
      for (final orderRow in orderRows)
        WholeFoodsOrder(
          id: orderRow['id'] as String,
          orderedDay: (orderRow['ordered_on'] as String).asCalendarDay!,
          totalCents: orderRow['total_cents'] as int?,
          isFromWholeFoodsStore: orderRow['recognized_by'] == 'storeId',
          labeledTransactionIds: _transactionIdsIn(orderRow),
        ),
    ];
  }

  Future<AmazonOrderRead?> latestRead() => _newestReadWhere('1 = 1');

  Future<AmazonOrderRead?> latestGoodRead() =>
      _newestReadWhere("outcome = 'read'");

  Future<AmazonOrderRead?> _newestReadWhere(String condition) async {
    final readRow = await _localDatabase.getOptional(
      'SELECT * FROM amazon_order_reads WHERE $condition '
      'ORDER BY finished_at DESC LIMIT 1',
    );
    if (readRow == null) return null;
    return AmazonOrderRead(
      finishedAt: DateTime.fromMillisecondsSinceEpoch(
        readRow['finished_at'] as int,
      ),
      outcome: AmazonOrderReadOutcome.fromStorage(readRow['outcome'] as String),
    );
  }

  Future<void> saveLabeledCharges(String orderId, Set<String> transactionIds) =>
      _localDatabase.execute(
        'UPDATE amazon_whole_foods_orders SET labeled_transaction_ids = ? '
        'WHERE id = ?',
        [jsonEncode(transactionIds.toList()), orderId],
      );

  static Set<String> _transactionIdsIn(Map<String, Object?> savedRow) => {
    ...(jsonDecode(
      savedRow['labeled_transaction_ids'] as String? ?? '[]',
    ) as List).cast<String>(),
  };
}

final wholeFoodsOrdersRepositoryProvider =
    FutureProvider<WholeFoodsOrdersRepository>(
      (ref) async => WholeFoodsOrdersRepository(
        await ref.watch(powerSyncDatabaseProvider.future),
      ),
    );
