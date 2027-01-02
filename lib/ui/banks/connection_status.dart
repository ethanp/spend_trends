import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/data/sync/spend_data_changed.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/simplefin_pull_history.dart';

import 'package:finances/data/simplefin/simplefin_access_store.dart';

/// SimpleFIN bank-link status (not PowerSync).
class const ConnectionStatus({
  required final bool isConnected,
  required final bool fromEnv,
  required final List<Account> accounts,
  required final List<SimpleFinError> errors,
  final DateTime? lastSyncedAt,
  final SimpleFinPullRecord? latestFinishedPull,
  final SimpleFinPullRecord? latestRunningPull,
}) {
  /// Whether nothing has been pulled successfully since the newest failure.
  bool get lastPullFailed {
    final SimpleFinPullRecord? finished = latestFinishedPull;
    if (finished?.status != SimpleFinPullStatus.failed) return false;
    return lastSyncedAt == null ||
        (finished!.finishedAt ?? finished.startedAt).isAfter(lastSyncedAt!);
  }
}

final connectionStatusProvider = FutureProvider<ConnectionStatus>((ref) async {
  ref.watch(spendDataChangedProvider);
  final accessStore = ref.watch(simpleFinAccessStoreProvider);
  final accountsRepository = await ref.watch(accountsRepositoryProvider.future);
  final simpleFinPullHistory = await ref.watch(
    simpleFinPullHistoryProvider.future,
  );
  return ConnectionStatus(
    isConnected: await accessStore.isConnected,
    fromEnv: accessStore.isConfiguredInEnv,
    accounts: await accountsRepository.listAccounts(),
    errors: await simpleFinPullHistory.lastErrors(),
    lastSyncedAt: await simpleFinPullHistory.lastSuccessfulPullAt(),
    latestFinishedPull: await simpleFinPullHistory.latestFinished(),
    latestRunningPull: await simpleFinPullHistory.latestRunning(),
  );
});
