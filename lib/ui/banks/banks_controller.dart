import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/data/sync/spend_data_changed.dart';
import 'package:spend_trends/data/simplefin/simplefin_access_store.dart';
import 'package:spend_trends/data/simplefin/simplefin_client.dart';
import 'package:spend_trends/data/simplefin/simplefin_models.dart';
import 'package:spend_trends/use_cases/simplefin_pull/simplefin_pull_progress.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:spend_trends/use_cases/simplefin_pull/pull_simplefin_transactions.dart';

class const BanksActionState({
  final bool busy = false,
  final String? actionError,
}) {
  BanksActionState copyWith({
    bool? busy,
    String? actionError,
    bool clearError = false,
  }) {
    return BanksActionState(
      busy: busy ?? this.busy,
      actionError: clearError ? null : (actionError ?? this.actionError),
    );
  }
}

final banksControllerProvider =
    NotifierProvider<BanksController, BanksActionState>(BanksController.new);

/// Shared SimpleFIN connect / sync / disconnect actions for Banks + Settings.
class BanksController() extends Notifier<BanksActionState> {
  @override
  BanksActionState build() => const BanksActionState();

  Future<void> openSimpleFin() async {
    await launchUrl(
      Uri.parse(simpleFinCreateUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> openSimpleFinBridge() async {
    await launchUrl(
      Uri.parse(simpleFinBridgeUrl),
      mode: LaunchMode.externalApplication,
    );
  }

  /// Claims a Setup Token and pulls. Returns a new Access URL when claim created one.
  Future<Uri?> connect(
    String setupToken, {
    void Function(SimpleFinPullProgress progress)? onProgress,
  }) async {
    Uri? accessUrl;
    await _runBusyAction(() async {
      final puller = await ref.read(pullSimpleFinTransactionsProvider.future);
      final connectResult = await puller.connectWithSetupToken(
        setupToken,
        onProgress: onProgress,
      );
      ref.read(spendDataChangedProvider.notifier).notify();
      accessUrl = connectResult.accessUrl;
    });
    return accessUrl;
  }

  Future<void> syncLatest({
    void Function(SimpleFinPullProgress progress)? onProgress,
  }) async {
    await _runBusyAction(() async {
      final puller = await ref.read(pullSimpleFinTransactionsProvider.future);
      await puller.pull(onProgress: onProgress);
      ref.read(spendDataChangedProvider.notifier).notify();
    });
  }

  Future<void> refreshFullHistory({
    void Function(SimpleFinPullProgress progress)? onProgress,
  }) async {
    await _runBusyAction(() async {
      final puller = await ref.read(pullSimpleFinTransactionsProvider.future);
      final pullResult = await puller.pull(
        fullHistory: true,
        onProgress: onProgress,
      );
      ref.read(spendDataChangedProvider.notifier).notify();
      if (pullResult.errors.isNotEmpty) {
        state = state.copyWith(
          actionError:
              'Pulled ${pullResult.transactionCount} txs; '
              '${pullResult.errors.length} bridge warning(s).',
        );
      }
    });
  }

  /// Returns false when disconnect is blocked (e.g. connection comes from `.env`).
  Future<bool> disconnect({required bool confirmed}) async {
    final fromEnv = ref.read(simpleFinAccessStoreProvider).isConfiguredInEnv;
    if (fromEnv) {
      state = state.copyWith(
        actionError:
            'Connection comes from .env. Remove '
            '${SimpleFinAccessStore.envAccessUrlKey} and restart to disconnect.',
      );
      return false;
    }
    if (!confirmed) return false;

    await _runBusyAction(() async {
      final puller = await ref.read(pullSimpleFinTransactionsProvider.future);
      await puller.disconnect(wipeLocalData: true);
      ref.read(spendDataChangedProvider.notifier).notify();
    });
    return true;
  }

  Future<void> _runBusyAction(Future<void> Function() action) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await action();
    } on SimpleFinClaimException catch (error) {
      state = state.copyWith(actionError: error.message);
    } on SimpleFinFetchException catch (error) {
      state = state.copyWith(actionError: error.message);
    } catch (error) {
      state = state.copyWith(actionError: '$error');
    } finally {
      state = state.copyWith(busy: false);
    }
  }
}

Future<void> promptPersistAccessUrl(BuildContext context, Uri accessUrl) async {
  await Clipboard.setData(ClipboardData(text: accessUrl.toString()));
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Save Access URL to .env'),
        content: const Text(
          'Setup Tokens are one-time. The Access URL was copied to the clipboard.\n\n'
          'Add this line to budgets/.env so reconnects survive reinstall:\n\n'
          '${SimpleFinAccessStore.envAccessUrlKey}=<paste>\n\n'
          'Then hot-restart or rebuild the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      );
    },
  );
}

Future<bool> confirmDisconnectAndErase(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Disconnect & erase local data?'),
        content: const Text(
          'Removes the SimpleFIN connection and deletes all local accounts '
          'and transactions. If device sync is enabled, those deletes can '
          'propagate to your server. Reconnect later with a new Setup Token.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: EColors.danger),
            child: const Text('Disconnect & erase'),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
