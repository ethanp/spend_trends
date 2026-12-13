import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/category_spend_pace.dart';
import 'package:finances/domain/categories/special_category.dart';
import 'package:finances/ui/activity/activity_browse_data_provider.dart';
import 'package:finances/ui/activity/activity_column_widths.dart';
import 'package:finances/ui/activity/activity_day_list.dart';
import 'package:finances/ui/activity/activity_transaction_tile.dart';
import 'package:finances/ui/activity/activity_visible_transactions.dart';
import 'package:finances/ui/activity/manage_rule_sheet.dart';
import 'package:finances/ui/activity/recategorize_sheet.dart';
import 'package:finances/ui/categories/categories_providers.dart';
import 'package:finances/ui/categories/category_editor_sheet.dart';
import 'package:finances/ui/categories/category_spend_windows_row.dart';

/// One category: its average spend per month, then every transaction
/// categorized into it, newest first.
class const CategoryDetailScreen({required final String categoryId})
    extends ConsumerWidget {
  static Future<void> show(BuildContext context, {required String categoryId}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryDetailScreen(categoryId: categoryId),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ActivityBrowseData> browseAsync = ref.watch(
      activityBrowseDataProvider,
    );
    final SpendCategory? category =
        browseAsync.asData?.value.categories[categoryId];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        eyebrow: 'Categories',
        title: category?.name ?? 'Category',
        actions: [
          if (category != null)
            TextButton(
              onPressed: () => CategoryEditorSheet.show(
                context,
                ref: ref,
                category: category,
              ),
              child: const Text('Edit'),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: browseAsync.when(
          skipLoadingOnReload: true,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => ELoadErrorView(
            screenName: 'Category',
            error: error,
            stackTrace: stackTrace,
          ),
          data: (browseData) => category == null
              ? _message('This category no longer exists.')
              : _categoryBody(context, ref, category, browseData),
        ),
      ),
    );
  }

  Widget _categoryBody(
    BuildContext context,
    WidgetRef ref,
    SpendCategory category,
    ActivityBrowseData browseData,
  ) {
    final ActivityVisibleTransactions categoryTransactions =
        ActivityVisibleTransactionsQuery(
          transactions: browseData.transactions,
          accounts: browseData.accounts,
          categories: browseData.categories,
          rules: browseData.rules,
          searchQuery: '',
          uncategorizedOnly: false,
          categoryId: category.id,
        ).run();
    final CategorySpendPace? spendPace = ref
        .watch(categorySpendPacesProvider)
        .asData
        ?.value
        .paces
        .where((candidate) => candidate.categoryId == category.id)
        .firstOrNull;

    return LayoutBuilder(
      builder: (context, constraints) {
        final ActivityColumnWidths columnWidths = ActivityColumnWidths.measure(
          context,
          transactions: categoryTransactions.visible,
          accounts: browseData.accounts,
          categories: browseData.categories,
        ).withoutCategory().allocate(constraints.maxWidth);
        return ECopyableRowsSelectionArea(
          headerCells: ActivityTransactionTile.copiedHeaderCellsWithoutCategory,
          child: CustomScrollView(
            slivers: [
              if (!category.isFlow) _averageSpendPerMonth(spendPace),
              if (categoryTransactions.visible.isEmpty)
                _noTransactionsSliver(context)
              else
                ActivityDayListSliver(
                  transactions: categoryTransactions.visible,
                  accounts: browseData.accounts,
                  categories: browseData.categories,
                  ruleMatchIndex: categoryTransactions.ruleMatchIndex,
                  selectedTransactionId: null,
                  columnWidths: columnWidths,
                  showsCategory: false,
                  onTransactionSelected: (transaction) =>
                      RecategorizeSheet.show(
                        context,
                        ref: ref,
                        transaction: transaction,
                      ),
                  onRuleSelected: (rule) =>
                      ManageRuleSheet.show(context, ref: ref, rule: rule),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _averageSpendPerMonth(CategorySpendPace? spendPace) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceLg,
        ELayout.spaceLg,
        ELayout.spaceLg,
        ELayout.spaceSm,
      ),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Average spend per month',
              style: EText.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            ELayout.vSpace.xs,
            CategorySpendWindowsRow(
              monthlyCents: (window) => spendPace?.monthlyCents(window) ?? 0,
            ),
          ],
        ),
      ),
    );
  }

  Widget _noTransactionsSliver(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.all(ELayout.spaceLg).plusBottomInset(context),
      sliver: SliverToBoxAdapter(
        child: ECard(
          kind: ESurfaceKind.row,
          child: Text(
            'No transactions in this category yet.',
            style: EText.body.medium,
          ),
        ),
      ),
    );
  }

  Widget _message(String text) {
    return Center(child: Text(text, style: EText.body.medium));
  }
}
