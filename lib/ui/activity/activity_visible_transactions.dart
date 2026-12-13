import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/transactions/canceling_merchant_pairs.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/rule_match_index.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_search.dart';

/// Result of the Activity list filter pipeline.
class const ActivityVisibleTransactions({
  required final int searchMatchCount,
  required final List<BankTransaction> visible,
  required final RuleMatchIndex ruleMatchIndex,
});

/// Filters Activity transactions: Copilot links, search, canceling pairs,
/// optional uncategorized-only, and an optional single category.
class const ActivityVisibleTransactionsQuery({
  required final List<BankTransaction> transactions,
  required final Map<String, Account> accounts,
  required final Map<String, SpendCategory> categories,
  required final List<CategorizationRule> rules,
  required final String searchQuery,
  required final bool uncategorizedOnly,

  /// When set, only transactions categorized into this category remain.
  final String? categoryId,
}) {
  ActivityVisibleTransactions run() {
    final hasSearch = searchQuery.trim().isNotEmpty;
    final searchHits = [
      for (final transaction in transactions)
        if (!transaction.isLinkedCopilotEnrichment(accounts) &&
            activityMatchesSearch(
              transaction: transaction,
              query: searchQuery,
              account: accounts[transaction.accountId],
              category: categories[transaction.categoryId],
            ))
          transaction,
    ];
    // Default view hides canceling pairs; search still surfaces them.
    final searchMatches = hasSearch
        ? searchHits
        : CancelingMerchantPairs.excludingCancelingPairs(
            searchHits,
            accountsById: accounts,
          );

    final visible = [
      for (final transaction in searchMatches)
        if ((!uncategorizedOnly || transaction.isUncategorized) &&
            (categoryId == null || transaction.categoryId == categoryId))
          transaction,
    ];

    return ActivityVisibleTransactions(
      searchMatchCount: searchMatches.length,
      visible: visible,
      ruleMatchIndex: RuleMatchIndex(rules),
    );
  }

  /// Uncategorized transactions after the same noise filters as the Activity
  /// list (linked Copilot rows and canceling pairs). Used by the list filter
  /// and the right-pane summary so both stay in sync.
  static List<BankTransaction> uncategorized({
    required List<BankTransaction> transactions,
    required Map<String, Account> accounts,
  }) {
    final withoutHidden = [
      for (final transaction in transactions)
        if (!transaction.isLinkedCopilotEnrichment(accounts)) transaction,
    ];
    final withoutCanceling = CancelingMerchantPairs.excludingCancelingPairs(
      withoutHidden,
      accountsById: accounts,
    );
    return [
      for (final transaction in withoutCanceling)
        if (transaction.isUncategorized) transaction,
    ];
  }
}
