import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:finances/ui/trends/explore_comparison_selection.dart';
import 'package:finances/ui/trends/comparison_date_controls.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/activity/activity_column_widths.dart';
import 'package:finances/ui/activity/activity_day_list.dart';
import 'package:finances/ui/activity/activity_detail_pane.dart';
import 'package:finances/ui/activity/activity_filter_bar.dart';
import 'package:finances/ui/activity/activity_transaction_tile.dart';
import 'package:finances/ui/activity/activity_visible_transactions.dart';
import 'package:finances/ui/activity/manage_rule_sheet.dart';
import 'package:finances/ui/activity/recategorize_sheet.dart';
import 'package:finances/ui/activity/suggest_categories_sheet.dart';
import 'package:finances/ui/amazon_orders/amazon_orders_reminder.dart';
import 'package:finances/ui/banks/banks_controller.dart';
import 'package:finances/ui/banks/banks_pull_live_session.dart';
import 'package:finances/data/simplefin/simplefin_access_store.dart';
import 'package:finances/ui/banks/connection_status.dart';
import 'package:finances/data/sync/spend_data_changed.dart';

class const ActivityScreen({
  final bool comparison = false,
  final SelectedSpendingCategory? category,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();

  /// Reloads the activity data, pulling from SimpleFIN when connected.
  ///
  /// Reads every provider it needs before the first await: the caller's [ref]
  /// is dead if the screen unmounts during the pull.
  static Future<void> refresh(BuildContext context, WidgetRef ref) async {
    final SpendDataChanged spendDataChanged = ref.read(
      spendDataChangedProvider.notifier,
    );
    final BanksPullLiveSession banksPullLiveSession = ref.read(
      banksPullLiveSessionProvider.notifier,
    );
    final BanksController banksController = ref.read(
      banksControllerProvider.notifier,
    );
    final bool connected = await ref
        .read(simpleFinAccessStoreProvider)
        .isConnected;
    if (!connected) {
      // The SimpleFIN access store is not a database table, so only an
      // explicit notify reloads what depends on it.
      spendDataChanged.notify();
      return;
    }
    if (!context.mounted) return;
    await banksPullLiveSession.runPull(
      (onProgress) => banksController.syncLatest(onProgress: onProgress),
    );
  }
}

class _ActivityScreenState() extends ConsumerState<ActivityScreen> {
  /// Left pane comfort width before the right pane starts growing.
  static const _leftComfortWidth = 880.0;

  /// After left hits comfort, grow right until the sum reads on one line each.
  static const _rightComfortWidth = 360.0;

  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _uncategorizedOnly = false;
  String? _selectedTransactionId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ActivityBrowseData> browseAsync = ref.watch(
      activityBrowseDataProvider,
    );
    final String? headerReloadProgressLabel =
        browseAsync.hasValue && browseAsync.isLoading
        ? 'Refreshing transactions'
        : null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        title: 'Activity',
        leading: widget.comparison
            ? const BackButton()
            : const ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
        reloadProgressLabel: headerReloadProgressLabel,
        actions: [
          if (ESplitPanes.showsBothPanes(context)) ...[
            TextButton(
              onPressed: () => SuggestCategoriesSheet.show(context),
              child: const Text('Suggest categories'),
            ),
            FilledButton(
              onPressed: () => ActivityScreen.refresh(context, ref),
              child: const Text('Pull bank transactions'),
            ),
          ] else
            _narrowHeaderActionsMenu(),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: browseAsync.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => ELoadErrorView(
            screenName: 'Activity',
            error: error,
            stackTrace: stackTrace,
          ),
          data: _transactionList,
        ),
      ),
    );
  }

  Widget _narrowHeaderActionsMenu() {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Activity actions',
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) => action(),
      itemBuilder: (menuContext) => [
        PopupMenuItem(
          value: () => SuggestCategoriesSheet.show(context),
          child: const Text('Suggest categories'),
        ),
        PopupMenuItem(
          value: () => ActivityScreen.refresh(context, ref),
          child: const Text('Pull bank transactions'),
        ),
      ],
    );
  }

  Widget _transactionList(ActivityBrowseData browseData) {
    if (browseData.transactions.isEmpty) return _emptyState();
    if (widget.comparison) {
      final AsyncValue<SpendingComparison> comparison = ref.watch(
        spendingComparisonProvider,
      );
      return comparison.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => ELoadErrorView(
          screenName: 'Comparison',
          error: error,
          stackTrace: stackTrace,
        ),
        data: (comparison) => _comparisonActivity(browseData, comparison),
      );
    }
    return _panes(_listSnapshot(browseData));
  }

  Widget _comparisonActivity(
    ActivityBrowseData browseData,
    SpendingComparison comparison,
  ) {
    final SelectedSpendingCategory? category = widget.category;
    final CategoryChange? change = category == null
        ? null
        : comparison.categories
              .where((item) => item.categoryId == category.id)
              .firstOrNull;
    final Set<String> ids = {
      for (final transaction
          in category == null
              ? comparison.earlier.transactions
              : change?.earlier.transactions ?? const <BankTransaction>[])
        transaction.id,
      for (final transaction
          in category == null
              ? comparison.later.transactions
              : change?.later.transactions ?? const <BankTransaction>[])
        transaction.id,
    };
    final List<BankTransaction> transactions = browseData.transactions
        .where((transaction) => ids.contains(transaction.id))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: ELayout.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                change?.name ??
                    (category == null
                        ? 'Both periods'
                        : browseData.categories[category.id]?.name ??
                              'Uncategorized'),
                style: EText.section,
              ),
              ComparisonDates(periods: comparison.periods),
            ],
          ),
        ),
        Expanded(
          child: _panes(
            _listSnapshot(
              ActivityBrowseData(
                transactions: transactions,
                accounts: browseData.accounts,
                categories: browseData.categories,
                rules: browseData.rules,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _panes(_ActivityListSnapshot snapshot) {
    return ESplitPanes(
      kind: ESplitPanesKind.browse,
      sizedSide: ESplitPaneSide.left,
      initialSizedWidth: _leftComfortWidth,
      growth: const ESplitPaneGrowth(
        leftComfortWidth: _leftComfortWidth,
        rightComfortWidth: _rightComfortWidth,
      ),
      left: _listPane(snapshot),
      right: _detailPane(snapshot),
    );
  }

  _ActivityListSnapshot _listSnapshot(ActivityBrowseData browseData) {
    final filtered = ActivityVisibleTransactionsQuery(
      transactions: browseData.transactions,
      accounts: browseData.accounts,
      categories: browseData.categories,
      rules: browseData.rules,
      searchQuery: _searchQuery,
      uncategorizedOnly: _uncategorizedOnly,
    ).run();
    return _ActivityListSnapshot(
      accounts: browseData.accounts,
      categories: browseData.categories,
      filtered: filtered,
      uncategorized: ActivityVisibleTransactionsQuery.uncategorized(
        transactions: browseData.transactions,
        accounts: browseData.accounts,
      ),
      naturalColumnWidths: ActivityColumnWidths.measure(
        context,
        transactions: filtered.visible,
        accounts: browseData.accounts,
      ),
      selectedTransaction: _transactionById(
        _selectedTransactionId,
        filtered.visible,
      ),
    );
  }

  Widget _listPane(_ActivityListSnapshot snapshot) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AmazonOrdersReminder(
          margin: EdgeInsets.fromLTRB(
            ELayout.spaceLg,
            ELayout.spaceSm,
            ELayout.spaceLg,
            0,
          ),
        ),
        ActivityFilterBar(
          searchController: _searchController,
          onSearchChanged: (query) => setState(() => _searchQuery = query),
          uncategorizedOnly: _uncategorizedOnly,
          searchMatchCount: snapshot.filtered.searchMatchCount,
          visibleCount: snapshot.filtered.visible.length,
          onUncategorizedOnlyChanged: (uncategorizedOnly) {
            setState(() => _uncategorizedOnly = uncategorizedOnly);
          },
        ),
        if (!ESplitPanes.showsBothPanes(context))
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ELayout.spaceLg,
              0,
              ELayout.spaceLg,
              ELayout.spaceSm,
            ),
            child: ActivityVisibleSumBar(
              visibleTransactions: snapshot.filtered.visible,
            ),
          ),
        Expanded(
          child: _visibleTransactionsScroll(
            filtered: snapshot.filtered,
            accounts: snapshot.accounts,
            categories: snapshot.categories,
            naturalColumnWidths: snapshot.naturalColumnWidths,
            hasSearch: _searchQuery.trim().isNotEmpty,
          ),
        ),
      ],
    );
  }

  Widget _detailPane(_ActivityListSnapshot snapshot) {
    return ActivityDetailPane(
      uncategorized: snapshot.uncategorized,
      visibleTransactions: snapshot.filtered.visible,
      selected: snapshot.selectedTransaction,
      uncategorizedOnly: _uncategorizedOnly,
      onUncategorizedFilterApplied: () {
        setState(() {
          _uncategorizedOnly = true;
          _selectedTransactionId = null;
        });
      },
      onUncategorizedFilterCleared: () {
        setState(() => _uncategorizedOnly = false);
      },
      onCategorized: () {
        setState(() => _selectedTransactionId = null);
      },
    );
  }

  /// Width-allocated day list (or empty) inside a pull-to-refresh scroll.
  Widget _visibleTransactionsScroll({
    required ActivityVisibleTransactions filtered,
    required Map<String, Account> accounts,
    required Map<String, SpendCategory> categories,
    required ActivityColumnWidths naturalColumnWidths,
    required bool hasSearch,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidths = naturalColumnWidths.allocate(constraints.maxWidth);
        return EPullToRefresh(
          onRefresh: () => ActivityScreen.refresh(context, ref),
          child: ECopyableRowsSelectionArea(
            headerCells: ActivityTransactionTile.copiedHeaderCells,
            child: EPageSliverScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (filtered.visible.isEmpty)
                  _noResultsSliver(
                    hasSearch: hasSearch,
                    searchMatchCount: filtered.searchMatchCount,
                  )
                else
                  ActivityDayListSliver(
                    transactions: filtered.visible,
                    accounts: accounts,
                    categories: categories,
                    ruleMatchIndex: filtered.ruleMatchIndex,
                    selectedTransactionId: _selectedTransactionId,
                    columnWidths: columnWidths,
                    onTransactionSelected: _selectTransaction,
                    onRuleSelected: (rule) =>
                        ManageRuleSheet.show(context, ref: ref, rule: rule),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _selectTransaction(BankTransaction transaction) {
    if (!ESplitPanes.showsBothPanes(context)) {
      RecategorizeSheet.show(context, ref: ref, transaction: transaction);
      return;
    }
    setState(() => _selectedTransactionId = transaction.id);
  }

  BankTransaction? _transactionById(
    String? id,
    List<BankTransaction> transactions,
  ) {
    if (id == null) return null;
    for (final transaction in transactions) {
      if (transaction.id == id) return transaction;
    }
    return null;
  }

  Widget _noResultsSliver({
    required bool hasSearch,
    required int searchMatchCount,
  }) {
    final message = widget.comparison && !hasSearch && !_uncategorizedOnly
        ? 'No transactions in this comparison.'
        : hasSearch && searchMatchCount == 0
        ? 'No transactions match this search.'
        : hasSearch
        ? 'No unmatched transactions for this search. '
              'Turn off “Hide auto-categorized” to see more.'
        : 'All loaded transactions are already categorized. '
              'Turn off the filter to see them.';
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceLg),
      sliver: SliverToBoxAdapter(
        child: ECard(
          kind: ESurfaceKind.row,
          child: Text(message, style: EText.body.medium),
        ),
      ),
    );
  }

  Widget _emptyState() {
    final connected =
        ref.watch(connectionStatusProvider).asData?.value.isConnected ?? false;
    return EPageList(
      children: [
        ECard(
          kind: ESurfaceKind.row,
          child: Text(
            connected
                ? 'No transactions yet.'
                : 'Connect a bank in Banks to see activity.',
            style: EText.body.medium,
          ),
        ),
      ],
    );
  }
}

class const _ActivityListSnapshot({
  required final Map<String, Account> accounts,
  required final Map<String, SpendCategory> categories,
  required final ActivityVisibleTransactions filtered,
  required final List<BankTransaction> uncategorized,
  required final ActivityColumnWidths naturalColumnWidths,
  required final BankTransaction? selectedTransaction,
});
