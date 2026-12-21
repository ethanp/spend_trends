import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_kind.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/sqlite_async.dart';
import 'package:finances/data/sync/spend_data_changed.dart';

class AccountsRepository(final SqliteConnection _localDatabase) {
  Future<List<Account>> listAccounts() async {
    final accountRows = await _localDatabase.getAll(
      'SELECT * FROM accounts ORDER BY name COLLATE NOCASE',
    );
    final accounts = accountRows.map(_fromRow).toList();
    accounts.sort(
      (left, right) => left.displayName.toLowerCase().compareTo(
        right.displayName.toLowerCase(),
      ),
    );
    return accounts;
  }

  Future<Account?> findByExternalId(String externalId) async {
    final row = await _localDatabase.getOptional(
      'SELECT * FROM accounts WHERE external_id = ? LIMIT 1',
      [externalId],
    );
    if (row == null) return null;
    return _fromRow(row);
  }

  Future<Account?> findById(String accountId) async {
    final row = await _localDatabase.getOptional(
      'SELECT * FROM accounts WHERE id = ? LIMIT 1',
      [accountId],
    );
    if (row == null) return null;
    return _fromRow(row);
  }

  Future<void> upsertAccount(Account account) async {
    final existingAccount = await findByExternalId(account.externalId);
    final id = existingAccount?.id ?? account.id;
    await _localDatabase.upsert('accounts', {
      'id': id,
      'external_id': account.externalId,
      'name': account.name,
      'currency': account.currency,
      'balance_cents': account.balanceCents,
      'balance_as_of': account.balanceAsOf?.millisecondsSinceEpoch,
      'conn_id': account.connId,
      'conn_name': account.connName,
      'last_synced_at': account.lastSyncedAt?.millisecondsSinceEpoch,
      'status': account.status.storageValue,
      'status_message': account.statusMessage,
      'user_label': account.userLabel,
      'conn_user_label': account.connUserLabel,
      'account_kind': account.kind.storageValue,
      'belongs_to_account_id':
          account.belongsToAccountId ?? existingAccount?.belongsToAccountId,
    });
  }

  /// Sets or clears the user-visible label. Empty/whitespace clears to official name.
  Future<void> updateUserLabel({
    required String accountId,
    required String? userLabel,
  }) async {
    final trimmed = userLabel?.trim();
    final stored = trimmed == null || trimmed.isEmpty ? null : trimmed;
    await _localDatabase.execute(
      'UPDATE accounts SET user_label = ? WHERE id = ?',
      [stored, accountId],
    );
  }

  /// Sets or clears the bank/institution label for every account in that bank.
  Future<void> updateInstitutionUserLabel({
    required Account account,
    required String? connUserLabel,
  }) async {
    if (account.isCopilot) {
      throw StateError('Copilot has no editable institution label.');
    }
    final trimmed = connUserLabel?.trim();
    final stored = trimmed == null || trimmed.isEmpty ? null : trimmed;
    final connId = account.connId?.trim();
    if (connId != null && connId.isNotEmpty) {
      await _localDatabase.execute(
        'UPDATE accounts SET conn_user_label = ? WHERE conn_id = ?',
        [stored, connId],
      );
      return;
    }
    final connName = account.connName?.trim();
    if (connName == null || connName.isEmpty) {
      throw StateError('Account has no institution to rename.');
    }
    await _localDatabase.execute(
      '''
UPDATE accounts
SET conn_user_label = ?
WHERE conn_name = ?
  AND (conn_id IS NULL OR conn_id = '')
''',
      [stored, connName],
    );
  }

  /// Sets the balance a manual account shows (its newest snapshot).
  Future<void> setBalance({
    required String accountId,
    required int balanceCents,
    required DateTime? asOf,
  }) async {
    await _localDatabase.execute(
      'UPDATE accounts SET balance_cents = ?, balance_as_of = ? WHERE id = ?',
      [balanceCents, asOf?.millisecondsSinceEpoch, accountId],
    );
  }

  /// Re-identifies an account (e.g. a history import becoming manual),
  /// keeping its id and transactions.
  Future<void> reidentify({
    required String accountId,
    required String externalId,
    required String name,
    required AccountKind kind,
    String? institution,
  }) async {
    await _localDatabase.execute(
      '''
      UPDATE accounts
      SET external_id = ?, name = ?, account_kind = ?, conn_name = ?
      WHERE id = ?
      ''',
      [externalId, name, kind.storageValue, institution, accountId],
    );
  }

  /// Null goes back to the inferred tax treatment.
  Future<void> updateTaxTreatment({
    required String accountId,
    required AccountTaxTreatment? taxTreatment,
  }) async {
    await _localDatabase.execute(
      'UPDATE accounts SET tax_treatment = ? WHERE id = ?',
      [taxTreatment?.name, accountId],
    );
  }

  /// Null forgets it: the retirement plan assumes a share of the balance again.
  Future<void> updateTaxBasis({
    required String accountId,
    required TaxBasis? taxBasis,
  }) async {
    await _localDatabase.execute(
      'UPDATE accounts SET tax_basis_cents = ?, tax_basis_as_of = ? WHERE id = ?',
      [taxBasis?.cents, taxBasis?.asOf.millisecondsSinceEpoch, accountId],
    );
  }

  Future<void> updateKind({
    required String accountId,
    required AccountKind kind,
  }) async {
    await _localDatabase.execute(
      'UPDATE accounts SET account_kind = ? WHERE id = ?',
      [kind.storageValue, accountId],
    );
  }

  /// Marks [accountId] as a prior/history account of [belongsToAccountId],
  /// or clears the link.
  Future<void> updateBelongsTo({
    required String accountId,
    required String? belongsToAccountId,
  }) async {
    final child = await findById(accountId);
    if (child == null) {
      throw StateError('Account $accountId not found.');
    }

    if (belongsToAccountId != null) {
      if (belongsToAccountId == accountId) {
        throw ArgumentError('An account cannot belong to itself.');
      }
      final parent = await findById(belongsToAccountId);
      if (parent == null) {
        throw StateError('Parent account $belongsToAccountId not found.');
      }
      if (parent.isCopilot) {
        throw StateError('Parent must not be a Copilot account.');
      }
      if (parent.hasParent) {
        throw StateError('Parent cannot already be a prior account.');
      }
      final dependent = await _localDatabase.getOptional(
        'SELECT id FROM accounts WHERE belongs_to_account_id = ? LIMIT 1',
        [accountId],
      );
      if (dependent != null) {
        throw StateError('Cannot nest a prior account under another.');
      }
    }

    await _localDatabase.execute(
      'UPDATE accounts SET belongs_to_account_id = ? WHERE id = ?',
      [belongsToAccountId, accountId],
    );
  }

  Future<void> deleteAll() async {
    await _localDatabase.execute('DELETE FROM transactions');
    await _localDatabase.execute('DELETE FROM accounts');
  }

  static Account _fromRow(dynamic row) {
    final columns = (row as Map).cast<String, Object?>();
    final draft = Account(
      id: columns['id'] as String,
      externalId: columns['external_id'] as String,
      name: columns['name'] as String,
      currency: columns['currency'] as String,
      balanceCents: columns['balance_cents'].asInt(),
      balanceAsOf: columns['balance_as_of'].asIntOrNull().dateTimeFromMillis,
      connId: columns['conn_id'] as String?,
      connName: columns['conn_name'] as String?,
      lastSyncedAt: columns['last_synced_at'].asIntOrNull().dateTimeFromMillis,
      status: AccountStatus.fromStorage(columns['status'] as String),
      statusMessage: columns['status_message'] as String?,
      userLabel: columns['user_label'] as String?,
      connUserLabel: columns['conn_user_label'] as String?,
      belongsToAccountId: columns['belongs_to_account_id'] as String?,
      chosenTaxTreatment: AccountTaxTreatment.tryFromStorage(
        columns['tax_treatment'] as String?,
      ),
      recordedTaxBasis: switch ((
        columns['tax_basis_cents'].asIntOrNull(),
        columns['tax_basis_as_of'].asIntOrNull().dateTimeFromMillis,
      )) {
        (final int cents, final DateTime asOf) => TaxBasis(
          cents: cents,
          asOf: asOf,
        ),
        _ => null,
      },
    );
    final storedKind = AccountKind.tryFromStorage(
      columns['account_kind'] as String?,
    );
    return draft.copyWith(
      kind: storedKind ?? AccountKindClassifier.classify(draft),
    );
  }
}

final accountsRepositoryProvider = FutureProvider<AccountsRepository>((
  ref,
) async {
  final database = await ref.watch(powerSyncDatabaseProvider.future);
  return AccountsRepository(database);
});

final accountsMapProvider = FutureProvider<Map<String, Account>>((ref) async {
  ref.watch(spendDataChangedProvider);
  final repository = await ref.watch(accountsRepositoryProvider.future);
  final accounts = await repository.listAccounts();
  return {for (final account in accounts) account.id: account};
});
