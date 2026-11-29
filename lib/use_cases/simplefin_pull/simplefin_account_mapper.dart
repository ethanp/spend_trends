import 'package:spend_trends/domain/accounts/account.dart';
import 'package:spend_trends/domain/accounts/account_kind.dart';
import 'package:spend_trends/data/simplefin/simplefin_models.dart';
import 'package:spend_trends/data/repositories/account_balance_snapshots_repository.dart';
import 'package:spend_trends/data/repositories/accounts_repository.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:uuid/uuid.dart';

const _log = ELogger('SimpleFinAccountMapper');

/// Maps SimpleFIN remote accounts into local [Account] rows, saving each
/// pulled balance as that day's snapshot for net worth history.
class SimpleFinAccountMapper({
  required final AccountsRepository _accountsRepository,
  required final AccountBalanceSnapshotsRepository _snapshotsRepository,
  Uuid? uuid,
}) {
  final Uuid _uuid = uuid ?? const Uuid();

  static String labelFor(SimpleFinAccount remoteAccount) {
    final institution = remoteAccount.connName?.trim();
    if (institution != null && institution.isNotEmpty) {
      return '$institution · ${remoteAccount.name}';
    }
    return remoteAccount.name;
  }

  static bool needsRelink({
    required SimpleFinAccount remoteAccount,
    required Iterable<SimpleFinError> authErrors,
  }) {
    return authErrors.any(
      (error) => error.connId == null || error.connId == remoteAccount.connId,
    );
  }

  Future<String> upsertFromRemote({
    required SimpleFinAccount remoteAccount,
    required Iterable<SimpleFinError> authErrors,
    required DateTime syncedAt,
  }) async {
    final existingAccount = await _accountsRepository.findByExternalId(
      remoteAccount.id,
    );
    final localId = existingAccount?.id ?? _uuid.v4();
    final relink = needsRelink(
      remoteAccount: remoteAccount,
      authErrors: authErrors,
    );

    final draft = Account(
      id: localId,
      externalId: remoteAccount.id,
      name: remoteAccount.name,
      currency: remoteAccount.currency,
      balanceCents: remoteAccount.balance.asCents,
      balanceAsOf: remoteAccount.balanceDate > 0
          ? DateTime.fromMillisecondsSinceEpoch(
              remoteAccount.balanceDate * 1000,
            )
          : null,
      connId: remoteAccount.connId,
      connName: remoteAccount.connName,
      lastSyncedAt: syncedAt,
      status: relink ? AccountStatus.needsRelink : AccountStatus.ok,
      statusMessage: relink
          ? 'Authentication required — re-link in SimpleFIN'
          : null,
      userLabel: existingAccount?.userLabel,
      connUserLabel: existingAccount?.connUserLabel,
      belongsToAccountId: existingAccount?.belongsToAccountId,
    );
    final AccountKind kind =
        existingAccount?.kind ?? AccountKindClassifier.classify(draft);
    final int? availableCents = remoteAccount.availableBalance?.asCents;
    final int balanceCents = kind.balanceCentsFromReported(
      draft.balanceCents,
      availableCents: availableCents,
    );
    if (balanceCents != draft.balanceCents) {
      _log.log(
        '${labelFor(remoteAccount)}: ${kind.name} balance reported as '
        '${draft.balanceCents} cents (available $availableCents), '
        'stored as $balanceCents',
      );
    }
    await _accountsRepository.upsertAccount(
      draft.copyWith(kind: kind, balanceCents: balanceCents),
    );
    await _snapshotsRepository.recordDailyBalance(
      accountId: localId,
      balanceCents: balanceCents,
      day: (draft.balanceAsOf ?? syncedAt).toLocal(),
    );
    return localId;
  }
}
