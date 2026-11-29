import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/use_cases/csv_import/remove_copilot_duplicates.dart';
import 'package:spend_trends/ui/settings/settings_action_row.dart';
import 'package:spend_trends/data/sync/spend_data_changed.dart';

/// Removes duplicate transactions from Copilot re-imports and linked SimpleFIN.
class const RemoveDuplicateTransactionsTile() extends ConsumerStatefulWidget {
  @override
  ConsumerState<RemoveDuplicateTransactionsTile> createState() =>
      _RemoveDuplicateTransactionsTileState();
}

class _RemoveDuplicateTransactionsTileState()
    extends ConsumerState<RemoveDuplicateTransactionsTile> {
  bool _busy = false;
  String? _message;

  @override
  Widget build(BuildContext context) {
    return SettingsActionRow(
      icon: Icons.layers,
      title: 'Remove duplicate transactions',
      caption: 'Delete repeats across Copilot and banks',
      onActivated: _run,
      style: SettingsSectionStyle.copilotMigration,
      busy: _busy,
      message: _message,
    );
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final remover = await ref.read(removeCopilotDuplicatesProvider.future);
      final removalResult = await remover.run();
      ref.read(spendDataChangedProvider.notifier).notify();
      setState(() => _message = _resultMessage(removalResult));
    } catch (error) {
      setState(() => _message = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _resultMessage(RemoveCopilotDuplicatesResult result) {
    final parts = <String>[];
    if (result.deletedCopilotCount > 0) {
      parts.add(
        'Removed ${result.deletedCopilotCount} Copilot↔SimpleFIN duplicates',
      );
    }
    if (result.deletedSameAccountCount > 0) {
      parts.add(
        'removed ${result.deletedSameAccountCount} same-account duplicates',
      );
    }
    if (parts.isEmpty) {
      if (result.linkedAccountMasks == 0) {
        return 'No linked accounts and no same-account duplicates found.';
      }
      return 'No duplicates found across ${result.linkedAccountMasks} linked '
          'accounts.';
    }
    return '${parts.join('; ')}.';
  }
}
