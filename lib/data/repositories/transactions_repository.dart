import 'package:finances/domain/transactions/month_summary.dart';
import 'package:finances/domain/categories/rule_change_plan.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/sqlite_async.dart';
import 'package:finances/data/sync/spend_data_changed.dart';

const _log = ELogger('TransactionsRepository');

class const TransactionPresence({
  required final String id,
  required final bool hasNote,
});

class const _MonthFlowTotals({
  required final int outflowCents,
  required final int inflowCents,
  required final Map<String, int> spentByAccount,
});

class TransactionsRepository(final SqliteConnection _localDatabase) {
  Future<List<BankTransaction>> listAll({int? limit}) async {
    final sql = StringBuffer(
      'SELECT * FROM transactions ORDER BY posted_at DESC, id DESC',
    );
    if (limit != null) sql.write(' LIMIT $limit');
    final stopwatch = Stopwatch()..start();
    final transactionRows = await _localDatabase.getAll(sql.toString());
    final int queryMs = stopwatch.elapsedMilliseconds;
    final transactions = transactionRows.map(_fromRow).toList();
    _log.log(
      'listAll: query ${queryMs}ms, mapped ${transactionRows.length} transactionRows in '
      '${stopwatch.elapsedMilliseconds - queryMs}ms',
    );
    return transactions;
  }

  Future<List<BankTransaction>> listForMonth(String yearMonth) async {
    final parts = yearMonth.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final start = DateTime(year, month, 1);
    return listPostedBetween(start, start.startOfNextMonth);
  }

  /// Inclusive of [start], inclusive of [end], by `imported_at`.
  Future<List<BankTransaction>> listImportedBetween(
    DateTime start,
    DateTime end,
  ) async {
    final transactionRows = await _localDatabase.getAll(
      '''
      SELECT * FROM transactions
      WHERE imported_at >= ? AND imported_at <= ?
      ORDER BY posted_at DESC, id DESC
      ''',
      [
        start.toUtc().millisecondsSinceEpoch,
        end.toUtc().millisecondsSinceEpoch,
      ],
    );
    return transactionRows.map(_fromRow).toList();
  }

  /// Inclusive of [start], exclusive of [end], by `posted_at`.
  Future<List<BankTransaction>> listPostedBetween(
    DateTime start,
    DateTime end,
  ) async {
    final transactionRows = await _localDatabase.getAll(
      '''
      SELECT * FROM transactions
      WHERE posted_at >= ? AND posted_at < ?
      ORDER BY posted_at DESC, id DESC
      ''',
      [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
    );
    return transactionRows.map(_fromRow).toList();
  }

  /// Rolling window ending now: `[now - days, now)`.
  Future<List<BankTransaction>> listPostedInLastDays(int days) {
    final end = DateTime.now();
    return listPostedBetween(end.subtract(Duration(days: days)), end);
  }

  Future<List<BankTransaction>> listForAccount(String accountId) async {
    final transactionRows = await _localDatabase.getAll(
      'SELECT * FROM transactions WHERE account_id = ?',
      [accountId],
    );
    return transactionRows.map(_fromRow).toList();
  }

  Future<List<BankTransaction>> listByIds(Set<String> transactionIds) async {
    if (transactionIds.isEmpty) return const [];
    final transactionRows = await _localDatabase.getAll(
      'SELECT * FROM transactions WHERE id IN '
      '(${List.filled(transactionIds.length, '?').join(', ')})',
      transactionIds.toList(),
    );
    return transactionRows.map(_fromRow).toList();
  }

  Future<BankTransaction?> findByAccountExternalId({
    required String accountId,
    required String externalId,
  }) async {
    final row = await _localDatabase.getOptional(
      '''
      SELECT * FROM transactions
      WHERE account_id = ? AND external_id = ?
      LIMIT 1
      ''',
      [accountId, externalId],
    );
    if (row == null) return null;
    return _fromRow(row);
  }

  /// Keys are `accountId|externalId` for O(1) resume/skip checks.
  Future<Set<String>> existingAccountExternalKeys() async {
    final presence = await presenceByAccountExternalKey();
    return presence.keys.toSet();
  }

  /// Presence map for import skip + note backfill without per-row lookups.
  Future<Map<String, TransactionPresence>>
  presenceByAccountExternalKey() async {
    final transactionRows = await _localDatabase.getAll(
      'SELECT id, account_id, external_id, note FROM transactions',
    );
    return {
      for (final row in transactionRows)
        '${row['account_id'] as String}|${row['external_id'] as String}':
            TransactionPresence(
              id: row['id'] as String,
              hasNote: _normalizedNote(row['note'] as String?) != null,
            ),
    };
  }

  /// Inserts rows that are known not to exist yet (no pre-read).
  Future<void> insertTransactions(List<BankTransaction> transactions) async {
    if (transactions.isEmpty) return;
    await _localDatabase.writeTransaction((tx) async {
      for (final transaction in transactions) {
        await tx.execute(
          '''
          INSERT INTO transactions (
            id, account_id, external_id, posted_at, amount_cents,
            raw_description, normalized_merchant, pending,
            category_id, category_rule_id, note,
            transaction_type, excluded, recurring_series, imported_at,
            excluded_from_lifestyle_costs
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            transaction.id,
            transaction.accountId,
            transaction.externalId,
            transaction.postedAtMillis,
            transaction.amountCents,
            transaction.rawDescription,
            transaction.normalizedMerchant,
            transaction.pending ? 1 : 0,
            transaction.categoryId,
            transaction.categoryRuleId,
            _normalizedNote(transaction.note),
            transaction.transactionType,
            transaction.excluded ? 1 : 0,
            transaction.recurringSeries,
            transaction.importedAtMillis,
            transaction.excludedFromLifestyleCosts ? 1 : 0,
          ],
        );
      }
    });
  }

  Future<void> setExternalIds(
    Map<String, String> externalIdByTransactionId,
  ) async {
    if (externalIdByTransactionId.isEmpty) return;
    await _localDatabase.writeTransaction((tx) async {
      for (final entry in externalIdByTransactionId.entries) {
        await tx.execute(
          'UPDATE transactions SET external_id = ? WHERE id = ?',
          [entry.value, entry.key],
        );
      }
    });
  }

  /// Inserts or refreshes bank fields. Category stays whatever rules last
  /// set; run [Categorizer.recategorizeAll] after a batch of new rows.
  ///
  /// Returns whether the row is new. An unchanged row is not written: each
  /// pull reports a month of them, and every write is uploaded and synced.
  Future<bool> upsertTransaction(BankTransaction transaction) async {
    final existingTransaction = await findByAccountExternalId(
      accountId: transaction.accountId,
      externalId: transaction.externalId,
    );
    if (existingTransaction != null &&
        existingTransaction.hasSameBankFieldsAs(transaction) &&
        _normalizedNote(transaction.note) == null) {
      return false;
    }
    final id = existingTransaction?.id ?? transaction.id;
    await _localDatabase.upsert('transactions', {
      'id': id,
      'account_id': transaction.accountId,
      'external_id': transaction.externalId,
      'posted_at': transaction.postedAtMillis,
      'amount_cents': transaction.amountCents,
      'raw_description': transaction.rawDescription,
      'normalized_merchant': transaction.normalizedMerchant,
      'pending': transaction.pending ? 1 : 0,
      'category_id': existingTransaction?.categoryId ?? transaction.categoryId,
      'category_rule_id':
          existingTransaction?.categoryRuleId ?? transaction.categoryRuleId,
      // Keep an existingTransaction note when the incoming row has none (e.g. SimpleFIN sync).
      'note': _mergedNote(
        existing: existingTransaction?.note,
        incoming: transaction.note,
      ),
      'transaction_type': transaction.transactionType,
      'excluded': transaction.excluded ? 1 : 0,
      'recurring_series': transaction.recurringSeries,
      'imported_at':
          existingTransaction?.importedAtMillis ?? transaction.importedAtMillis,
      'excluded_from_lifestyle_costs':
          (existingTransaction?.excludedFromLifestyleCosts ??
              transaction.excludedFromLifestyleCosts)
          ? 1
          : 0,
    });
    return existingTransaction == null;
  }

  /// Trims and stores [note]; empty/whitespace clears the note.
  Future<void> setNote({
    required String transactionId,
    required String? note,
  }) async {
    await _localDatabase.execute(
      'UPDATE transactions SET note = ? WHERE id = ?',
      [_normalizedNote(note), transactionId],
    );
  }

  /// Applies many note updates in one write transaction.
  Future<void> setNotes(Map<String, String> noteByTransactionId) async {
    if (noteByTransactionId.isEmpty) return;
    await _localDatabase.writeTransaction((tx) async {
      for (final entry in noteByTransactionId.entries) {
        final normalized = _normalizedNote(entry.value);
        if (normalized == null) continue;
        await tx.execute('UPDATE transactions SET note = ? WHERE id = ?', [
          normalized,
          entry.key,
        ]);
      }
    });
  }

  static String? _mergedNote({
    required String? existing,
    required String? incoming,
  }) {
    final incomingNote = _normalizedNote(incoming);
    if (incomingNote != null) return incomingNote;
    return _normalizedNote(existing);
  }

  static String? _normalizedNote(String? note) {
    final trimmed = note.trimmedOrEmpty;
    if (trimmed.isEmpty) return null;
    return trimmed;
  }

  Future<List<BankTransaction>> listCategorizedByRule(String ruleId) async {
    final transactionRows = await _localDatabase.getAll(
      'SELECT * FROM transactions WHERE category_rule_id = ? '
      'ORDER BY posted_at DESC',
      [ruleId],
    );
    return transactionRows.map(_fromRow).toList();
  }

  /// Writes the rule-derived category for each moved transaction in one batch.
  Future<void> setCategories(List<RecategorizedTransaction> moves) async {
    if (moves.isEmpty) return;
    await _localDatabase.writeTransaction((tx) async {
      for (final move in moves) {
        await tx.execute(
          'UPDATE transactions SET category_id = ?, category_rule_id = ?, '
          'excluded_from_lifestyle_costs = ? WHERE id = ?',
          [
            move.categoryId,
            move.rule?.id,
            move.excludedFromLifestyleCosts ? 1 : 0,
            move.transaction.id,
          ],
        );
      }
    });
  }

  Future<void> deleteTransaction(String transactionId) async {
    await _localDatabase.execute('DELETE FROM transactions WHERE id = ?', [
      transactionId,
    ]);
  }

  Future<MonthSummary> monthSummary({
    required String yearMonth,
    required Map<String, String> accountNames,
    DateTime? lastSyncedAt,
  }) async {
    final transactions = await listForMonth(yearMonth);
    final flows = _aggregateMonthFlows(transactions);

    return MonthSummary(
      yearMonth: yearMonth,
      outflowCents: flows.outflowCents,
      inflowCents: flows.inflowCents,
      accountSpend: _sortedAccountSpendRows(
        spentByAccount: flows.spentByAccount,
        accountNames: accountNames,
      ),
      lastSyncedAt: lastSyncedAt,
    );
  }

  _MonthFlowTotals _aggregateMonthFlows(List<BankTransaction> transactions) {
    var outflowCents = 0;
    var inflowCents = 0;
    final spentByAccount = <String, int>{};

    for (final transaction in transactions) {
      if (transaction.excluded) continue;
      if (transaction.amountCents < 0) {
        outflowCents += -transaction.amountCents;
        spentByAccount.update(
          transaction.accountId,
          (value) => value + -transaction.amountCents,
          ifAbsent: () => -transaction.amountCents,
        );
      } else if (transaction.amountCents > 0) {
        inflowCents += transaction.amountCents;
      }
    }

    return _MonthFlowTotals(
      outflowCents: outflowCents,
      inflowCents: inflowCents,
      spentByAccount: spentByAccount,
    );
  }

  List<AccountSpendRow> _sortedAccountSpendRows({
    required Map<String, int> spentByAccount,
    required Map<String, String> accountNames,
  }) {
    return spentByAccount.entries
        .map(
          (entry) => AccountSpendRow(
            accountId: entry.key,
            accountName: accountNames[entry.key] ?? 'Account',
            spentCents: entry.value,
          ),
        )
        .toList()
      ..sort((left, right) => right.spentCents.compareTo(left.spentCents));
  }

  static BankTransaction _fromRow(dynamic row) {
    final columns = (row as Map).cast<String, Object?>();
    return BankTransaction(
      id: columns['id'] as String,
      accountId: columns['account_id'] as String,
      externalId: columns['external_id'] as String,
      postedAtMillis: columns['posted_at'].asInt(),
      amountCents: columns['amount_cents'].asInt(),
      rawDescription: columns['raw_description'] as String,
      normalizedMerchant: columns['normalized_merchant'] as String,
      pending: columns['pending'].asInt() == 1,
      categoryId: columns['category_id'] as String?,
      categoryRuleId: columns['category_rule_id'] as String?,
      note: columns['note'] as String?,
      transactionType: columns['transaction_type'] as String?,
      excluded: columns['excluded'] != null && columns['excluded'].asInt() == 1,
      recurringSeries: columns['recurring_series'] as String?,
      importedAtMillis: columns['imported_at'].asIntOrNull(),
      excludedFromLifestyleCosts:
          columns['excluded_from_lifestyle_costs'].asIntOrNull() == 1,
    );
  }
}

final transactionsRepositoryProvider = FutureProvider<TransactionsRepository>((
  ref,
) async {
  final database = await ref.watch(powerSyncDatabaseProvider.future);
  return TransactionsRepository(database);
});

final transactionsListProvider = FutureProvider<List<BankTransaction>>((
  ref,
) async {
  ref.watch(spendDataChangedProvider);
  final repository = await ref.watch(transactionsRepositoryProvider.future);
  return repository.listAll();
});
