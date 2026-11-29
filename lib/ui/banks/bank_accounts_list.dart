import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/ui/banks/bank_account_balance_row.dart';
import 'package:spend_trends/ui/banks/bank_accounts_by_institution.dart';
import 'package:spend_trends/ui/banks/bank_institution_header.dart';
import 'package:spend_trends/data/simplefin/simplefin_models.dart';
import 'package:spend_trends/data/repositories/simplefin_pull_history.dart';
import 'package:spend_trends/ui/theme/finance_colors.dart';

import 'connection_status.dart';

/// Dense institution-grouped account balances with exception-only status.
class const BankAccountsList({
  required final ConnectionStatus status,
  final String? actionError,
  final Color accentColor = FinanceColors.accentPrimary,
  final String? selectedAccountId,
  final void Function(String accountId)? onAccountSelected,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<BankAccountsList> createState() => _BankAccountsListState();
}

class _BankAccountsListState() extends ConsumerState<BankAccountsList> {
  bool _copilotAccountsExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_caption, style: EText.caption),
        const SizedBox(height: ELayout.spaceMd),
        ..._institutionGroups(),
        ..._otherBridgeErrors(),
        if (widget.actionError != null) ...[
          const SizedBox(height: ELayout.spaceSm),
          SelectableText(
            widget.actionError!,
            style: EText.caption.copyWith(color: EColors.danger),
          ),
        ],
      ],
    );
  }

  String get _caption {
    final status = widget.status;
    final source = status.fromEnv ? 'SimpleFIN (.env)' : 'SimpleFIN';
    final updated = status.lastSyncedAt == null
        ? 'never synced'
        : 'updated ${status.lastSyncedAt!.relativeTimeAgo()}';
    final accountCount = status.accounts.length;
    final accountLabel =
        '$accountCount ${accountCount == 1 ? 'account' : 'accounts'}';
    return '$source · $updated · $accountLabel${_pullOutcomeSuffix()}';
  }

  String _pullOutcomeSuffix() {
    final status = widget.status;
    final running = status.latestRunningPull;
    if (running != null) return ' · pulling…';

    final finished = status.latestFinishedPull;
    if (finished == null) return '';

    if (finished.status == SimpleFinPullStatus.failed) {
      final lastSuccess = status.lastSyncedAt;
      final failedAt = finished.finishedAt ?? finished.startedAt;
      if (lastSuccess == null || failedAt.isAfter(lastSuccess)) {
        return ' · last pull failed';
      }
    }

    if (finished.isPartialSuccess) {
      final count = finished.issueAccountCount;
      return ' · $count account issue${count == 1 ? '' : 's'}';
    }
    return '';
  }

  List<Widget> _institutionGroups() {
    final groups = BankAccountsByInstitution.groups(widget.status.accounts);
    final amountColumnWidth = BankAccountsByInstitution.amountColumnWidth(
      context,
      widget.status.accounts,
    );
    final showInstitutionLabels =
        groups.length > 1 ||
        (groups.length == 1 && groups.first.displayName != 'Other');
    return [
      for (var groupIndex = 0; groupIndex < groups.length; groupIndex++) ...[
        if (groupIndex > 0) const SizedBox(height: ELayout.spaceMd),
        _institutionCard(
          group: groups[groupIndex],
          amountColumnWidth: amountColumnWidth,
          showInstitutionLabel: showInstitutionLabels,
        ),
      ],
    ];
  }

  Widget _institutionCard({
    required BankInstitutionGroup group,
    required double amountColumnWidth,
    required bool showInstitutionLabel,
  }) {
    final isCopilotGroup = group.accounts.first.isCopilot;
    final showAccountRows = !isCopilotGroup || _copilotAccountsExpanded;
    return ECard(
      kind: ESurfaceKind.row,
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceMd,
        ELayout.spaceMd,
        ELayout.spaceMd,
        ELayout.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showInstitutionLabel)
            _institutionGroupHeader(
              group: group,
              isCopilotGroup: isCopilotGroup,
              showAccountRows: showAccountRows,
            ),
          if (showInstitutionLabel && showAccountRows)
            const SizedBox(height: ELayout.spaceMd),
          if (showAccountRows) ..._accountRows(group, amountColumnWidth),
        ],
      ),
    );
  }

  List<Widget> _accountRows(
    BankInstitutionGroup group,
    double amountColumnWidth,
  ) {
    final bankRows = <Widget>[];
    for (final account in group.accounts) {
      if (bankRows.isNotEmpty) {
        bankRows.add(const SizedBox(height: ELayout.spaceXs));
      }
      bankRows.add(
        BankAccountBalanceRow(
          account: account,
          amountColumnWidth: amountColumnWidth,
          selected: widget.selectedAccountId == account.id,
          onActivated: widget.onAccountSelected == null
              ? null
              : () => widget.onAccountSelected!(account.id),
        ),
      );
    }
    return bankRows;
  }

  Widget _institutionGroupHeader({
    required BankInstitutionGroup group,
    required bool isCopilotGroup,
    required bool showAccountRows,
  }) {
    final header = BankInstitutionHeader(
      sampleAccount: group.accounts.first,
      displayName: group.displayName,
      accentColor: widget.accentColor,
    );
    if (!isCopilotGroup) return header;

    final accountCount = group.accounts.length;
    final accountCountLabel =
        '$accountCount ${accountCount == 1 ? 'account' : 'accounts'}';
    return GestureDetector(
      onTap: () => setState(() => _copilotAccountsExpanded = !showAccountRows),
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Expanded(child: header),
          Text(accountCountLabel, style: EText.caption),
          const SizedBox(width: ELayout.spaceXs),
          Icon(
            showAccountRows ? Icons.expand_more : Icons.chevron_right,
            size: 18,
            color: EColors.textMuted,
          ),
        ],
      ),
    );
  }

  List<Widget> _otherBridgeErrors() {
    final otherErrors = [
      for (final error in widget.status.errors)
        if (!error.asksToReauthenticate) error,
    ];
    if (otherErrors.isEmpty) return const [];
    return [
      const SizedBox(height: ELayout.spaceMd),
      for (final error in otherErrors) _bridgeError(error),
    ];
  }

  Widget _bridgeError(SimpleFinError error) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ELayout.spaceXs),
      child: SelectableText(
        error.message,
        style: EText.caption.copyWith(color: EColors.danger),
      ),
    );
  }
}
