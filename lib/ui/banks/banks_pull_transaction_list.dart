import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/transactions/canceling_merchant_pairs.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/rule_match_index.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_column_widths.dart';
import 'package:finances/ui/activity/activity_day_list.dart';
import 'package:finances/ui/activity/activity_transaction_tile.dart';
import 'package:finances/ui/activity/manage_rule_sheet.dart';
import 'package:finances/ui/activity/recategorize_sheet.dart';
import 'package:finances/data/repositories/categories_repository.dart';

import 'package:finances/data/repositories/accounts_repository.dart';

/// Interactive transaction list for one pull import window.
class const BanksPullTransactionList({
  required final List<BankTransaction> transactions,
  required final String? selectedTransactionId,
  required final void Function(BankTransaction transaction)
  onTransactionSelected,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<BanksPullTransactionList> createState() =>
      _BanksPullTransactionListState();
}

class _BanksPullTransactionListState()
    extends ConsumerState<BanksPullTransactionList> {
  bool _hideOffsettingPairs = true;
  bool _uncategorizedOnly = false;

  @override
  Widget build(BuildContext context) {
    final Map<String, Account> accounts =
        ref.watch(accountsMapProvider).asData?.value ?? {};
    final categories = {
      for (final category
          in ref.watch(categoriesListProvider).asData?.value ??
              <SpendCategory>[])
        category.id: category,
    };
    final List<CategorizationRule> rules =
        ref.watch(categorizationRulesProvider).asData?.value ??
        const <CategorizationRule>[];

    final visible = _visibleTransactions(
      accounts: accounts,
      categories: categories,
      rules: rules,
    );
    final offsettingIds = CancelingMerchantPairs.transactionIds(
      widget.transactions,
      investmentAccountIds: CancelingMerchantPairs.investmentIdsFrom(accounts),
    );
    final ruleMatchIndex = RuleMatchIndex(rules);

    if (widget.transactions.isEmpty) {
      return ECard(
        kind: ESurfaceKind.row,
        child: Text(
          'No new transactions in this pull yet.',
          style: EText.body.medium,
        ),
      );
    }

    final columnWidths = ActivityColumnWidths.measure(
      context,
      transactions: visible,
      accounts: accounts,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filterRow(
          totalCount: widget.transactions.length,
          visibleCount: visible.length,
          offsettingCount: offsettingIds.length,
        ),
        if (offsettingIds.isNotEmpty) ...[
          ELayout.vSpace.sm,
          Text(
            _offsettingCaption(offsettingIds.length),
            style: EText.caption.copyWith(color: EColors.textMuted),
          ),
        ],
        ELayout.vSpace.md,
        if (visible.isEmpty)
          ECard(
            kind: ESurfaceKind.row,
            child: Text(
              _uncategorizedOnly
                  ? 'No uncategorized transactions in this pull.'
                  : 'All transactions are hidden as offsetting pairs. '
                        'Turn off “Hide offsetting pairs” to see them.',
              style: EText.body.medium,
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final allocatedWidths = columnWidths.allocate(
                constraints.maxWidth,
              );
              final listItems = ActivityDayGrouping.items(visible, categories);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < listItems.length; index++) ...[
                    switch (listItems[index]) {
                      ActivityDayHeader(:final label) => ActivityDayHeaderTile(
                        label: label,
                        isFirst: index == 0,
                      ),
                      final ActivityDayCategoryGroup group => Padding(
                        padding: const EdgeInsets.only(bottom: ELayout.spaceSm),
                        child: ActivityCategoryCard(
                          category: group.category,
                          rows: [
                            for (final transaction in group.transactions)
                              _transactionTile(
                                transaction: transaction,
                                accounts: accounts,
                                categories: categories,
                                columnWidths: allocatedWidths,
                                ruleMatchIndex: ruleMatchIndex,
                                offsettingIds: offsettingIds,
                              ),
                          ],
                        ),
                      ),
                    },
                  ],
                ],
              );
            },
          ),
      ],
    );
  }

  List<BankTransaction> _visibleTransactions({
    required Map<String, Account> accounts,
    required Map<String, SpendCategory> categories,
    required List<CategorizationRule> rules,
  }) {
    var visible = [
      for (final transaction in widget.transactions)
        if (!transaction.isLinkedCopilotEnrichment(accounts)) transaction,
    ];
    if (_uncategorizedOnly) {
      visible = [
        for (final transaction in visible)
          if (transaction.isUncategorized) transaction,
      ];
    }
    if (_hideOffsettingPairs) {
      visible = CancelingMerchantPairs.excludingCancelingPairs(
        visible,
        accountsById: accounts,
      );
    }
    return visible;
  }

  Widget _filterRow({
    required int totalCount,
    required int visibleCount,
    required int offsettingCount,
  }) {
    return Wrap(
      spacing: ELayout.spaceMd,
      runSpacing: ELayout.spaceSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '$visibleCount of $totalCount transactions',
          style: EText.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        FilterChip(
          label: const Text('Uncategorized only'),
          selected: _uncategorizedOnly,
          onSelected: (selected) =>
              setState(() => _uncategorizedOnly = selected),
        ),
        if (offsettingCount > 0)
          FilterChip(
            label: const Text('Hide offsetting pairs'),
            selected: _hideOffsettingPairs,
            onSelected: (selected) =>
                setState(() => _hideOffsettingPairs = selected),
          ),
      ],
    );
  }

  Widget _transactionTile({
    required BankTransaction transaction,
    required Map<String, Account> accounts,
    required Map<String, SpendCategory> categories,
    required ActivityColumnWidths columnWidths,
    required RuleMatchIndex ruleMatchIndex,
    required Set<String> offsettingIds,
  }) {
    final account = accounts[transaction.accountId];
    final category = categories[transaction.categoryId];
    final CategorizationRule? categorizingRule =
        ruleMatchIndex.rulesById[transaction.categoryRuleId];
    final isOffsetting = offsettingIds.contains(transaction.id);
    final String? ruleSummary = categorizingRule != null && category != null
        ? '${categorizingRule.pattern} → ${category.name}'
        : null;

    return ActivityTransactionTile(
      transaction: transaction,
      account: account,
      category: category,
      ruleSummary: ruleSummary,
      selected: widget.selectedTransactionId == transaction.id,
      columnWidths: columnWidths,
      onActivated: () => _selectTransaction(transaction),
      onRuleSelected: categorizingRule == null
          ? null
          : () =>
                ManageRuleSheet.show(context, ref: ref, rule: categorizingRule),
      extraTrailing: isOffsetting
          ? const Tooltip(
              message: 'Offsets another transaction in this pull',
              child: Icon(Icons.link, size: 15, color: EColors.textMuted),
            )
          : null,
    );
  }

  void _selectTransaction(BankTransaction transaction) {
    if (!ESplitPanes.showsBothPanes(context)) {
      RecategorizeSheet.show(context, ref: ref, transaction: transaction);
      return;
    }
    widget.onTransactionSelected(transaction);
  }

  static String _offsettingCaption(int offsettingCount) {
    final pairCount = offsettingCount ~/ 2;
    return '$pairCount offsetting '
        '${pairCount == 1 ? 'pair' : 'pairs'} in this pull '
        '($offsettingCount transactions)';
  }
}
