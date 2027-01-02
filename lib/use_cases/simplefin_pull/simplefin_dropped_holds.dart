import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_pull_windows.dart';

const _logger = ELogger('SimpleFinDroppedHolds');

/// Removes pending charges (holds) the bank stopped reporting, because it
/// replaced them with final charges under other ids or let them expire.
///
/// A hold that settles under its own id is not one of these: the pull has
/// already updated its row.
class SimpleFinDroppedHolds({
  required final TransactionsRepository _transactionsRepository,
}) {
  /// How long after a purchase its final charge may still arrive.
  static const _finalChargeArrivesWithin = Duration(days: 10);

  /// Call after [remoteAccount]'s transactions were saved. Returns the
  /// removed holds, none when the reply does not prove anything was dropped.
  ///
  /// A hold's note moves to its final charge when only one charge can be it.
  /// Until then a hold with a note is kept, for at most
  /// [_finalChargeArrivesWithin], so that the note is not lost.
  Future<List<BankTransaction>> removeFrom({
    required SimpleFinAccount remoteAccount,
    required String localAccountId,
    required SimpleFinDateWindow window,
    required List<SimpleFinError> errors,
    required DateTime syncedAt,
  }) async {
    if (remoteAccount.transactions.isEmpty ||
        errors.any((error) => error.mayAffect(remoteAccount))) {
      return const [];
    }
    final accountRows = await _transactionsRepository.listForAccount(
      localAccountId,
    );
    final reportedIds = {
      for (final transaction in remoteAccount.transactions) transaction.id,
    };
    final droppedHolds = [
      for (final row in accountRows)
        if (row.isHoldDatedByBank &&
            !reportedIds.contains(row.externalId) &&
            _replyCovers(
              row,
              accountRows: accountRows,
              reportedIds: reportedIds,
              window: window,
              syncedAt: syncedAt,
            ))
          row,
    ];

    final removedHolds = <BankTransaction>[];
    for (final hold in droppedHolds) {
      if (hold.note.trimmedOrEmpty.isNotEmpty) {
        final BankTransaction? finalCharge = _onlyPossibleFinalCharge(
          hold,
          accountRows: accountRows,
          droppedHolds: droppedHolds,
        );
        if (finalCharge != null) {
          await _transactionsRepository.setNote(
            transactionId: finalCharge.id,
            note: hold.note,
          );
        } else if (syncedAt.millisecondsSinceEpoch - hold.postedAtMillis <
            _finalChargeArrivesWithin.inMilliseconds) {
          continue;
        }
      }
      await _transactionsRepository.deleteTransaction(hold.id);
      removedHolds.add(hold);
      _logger.log(
        'Removed hold ${hold.externalId} ${hold.rawDescription} '
        '${hold.amountCents} cents: the bank no longer reports it',
      );
    }
    return removedHolds;
  }

  /// Whether the reply would have listed [hold] had the bank still held it.
  ///
  /// SimpleFIN filters by purchase date, which is what a hold is dated by. The
  /// first day is left out, as a date at the very edge may fall either way.
  /// A freshly re-linked bank can return only its newest charges, so when
  /// older settled charges are known, the reply must list one of them.
  bool _replyCovers(
    BankTransaction hold, {
    required List<BankTransaction> accountRows,
    required Set<String> reportedIds,
    required SimpleFinDateWindow window,
    required DateTime syncedAt,
  }) {
    final int firstCoveredMillis = window.start
        .add(const Duration(days: 1))
        .millisecondsSinceEpoch;
    if (hold.postedAtMillis < firstCoveredMillis ||
        hold.postedAtMillis > window.end.millisecondsSinceEpoch) {
      return false;
    }
    final settledBeforeHold = accountRows.where(
      (row) =>
          !row.pending &&
          row.isFromBankFeed &&
          row.postedAtMillis >= firstCoveredMillis &&
          row.postedAtMillis <= hold.postedAtMillis &&
          (row.importedAtMillis ?? 0) < syncedAt.millisecondsSinceEpoch,
    );
    return settledBeforeHold.isEmpty ||
        settledBeforeHold.any((row) => reportedIds.contains(row.externalId));
  }

  /// The one settled charge without a note, for the same payee and amount,
  /// that arrived with or after [hold]. Null when there is none, when several
  /// fit, or when another dropped hold could claim it. A charge for another
  /// amount is never certain.
  BankTransaction? _onlyPossibleFinalCharge(
    BankTransaction hold, {
    required List<BankTransaction> accountRows,
    required List<BankTransaction> droppedHolds,
  }) {
    bool isSamePurchase(BankTransaction row) =>
        row.amountCents == hold.amountCents && row.payeeKey == hold.payeeKey;

    if (droppedHolds.where(isSamePurchase).length > 1) return null;
    final possibleFinalCharges = accountRows
        .where(
          (row) =>
              !row.pending &&
              row.isFromBankFeed &&
              isSamePurchase(row) &&
              row.note.trimmedOrEmpty.isEmpty &&
              (row.importedAtMillis ?? 0) >= hold.importedAtMillis! &&
              row.postedAtMillis >= hold.postedAtMillis &&
              row.postedAtMillis - hold.postedAtMillis <=
                  _finalChargeArrivesWithin.inMilliseconds,
        )
        .toList();
    return possibleFinalCharges.length == 1
        ? possibleFinalCharges.single
        : null;
  }
}
