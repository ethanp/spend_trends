import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/rule_match_index.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/activity/activity_column_widths.dart';
import 'package:finances/ui/theme/category_color.dart';
import 'package:finances/ui/activity/activity_transaction_tile.dart';

/// Day-grouped Activity transaction list (sliver).
class const ActivityDayListSliver({
  required final List<BankTransaction> transactions,
  required final Map<String, Account> accounts,
  required final Map<String, SpendCategory> categories,
  required final RuleMatchIndex ruleMatchIndex,
  required final String? selectedTransactionId,
  required final ActivityColumnWidths columnWidths,
  required final void Function(BankTransaction transaction)
  onTransactionSelected,
  required final void Function(CategorizationRule rule) onRuleSelected,

  /// False on a list where every row shares one category, so naming it over
  /// each day would only repeat it.
  final bool groupsByCategory = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final listItems = ActivityDayGrouping.items(transactions, categories);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceLg,
        0,
        ELayout.spaceLg,
        ELayout.spaceLg,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final listItem = listItems[index];
          return switch (listItem) {
            ActivityDayHeader() => ActivityDayHeaderTile(
              label: listItem.label,
              isFirst: index == 0,
            ),
            ActivityDayCategoryGroup() => Padding(
              padding: const EdgeInsets.only(bottom: ELayout.spaceSm),
              child: groupsByCategory
                  ? ActivityCategoryCard(
                      category: listItem.category,
                      rows: [
                        for (final transaction in listItem.transactions)
                          _tile(transaction),
                      ],
                    )
                  : Column(
                      spacing: ELayout.spaceSm,
                      children: [
                        for (final transaction in listItem.transactions)
                          _tile(transaction),
                      ],
                    ),
            ),
          };
        }, childCount: listItems.length),
      ),
    );
  }

  Widget _tile(BankTransaction transaction) {
    final CategorizationRule? categorizingRule =
        ruleMatchIndex.rulesById[transaction.categoryRuleId];
    return ActivityTransactionTile(
      transaction: transaction,
      account: accounts[transaction.accountId],
      category: categories[transaction.categoryId],
      selected: selectedTransactionId == transaction.id,
      columnWidths: columnWidths,
      inCategoryGroup: groupsByCategory,
      onActivated: () => onTransactionSelected(transaction),
      onRuleSelected: categorizingRule == null
          ? null
          : () => onRuleSelected(categorizingRule),
    );
  }
}

/// Groups transactions under Today / Yesterday / weekday headers, and within
/// each day by category. A day's categories come in the order each first
/// appears in [transactions], which must already be sorted by day.
class ActivityDayGrouping._() {
  static List<ActivityDayListItem> items(
    List<BankTransaction> transactions,
    Map<String, SpendCategory> categories,
  ) {
    final today = CalendarDay.today();
    final yesterday = today.plusDays(-1);
    final listItems = <ActivityDayListItem>[];
    CalendarDay? currentDay;
    final groupsOfCurrentDay = <String?, ActivityDayCategoryGroup>{};

    for (final transaction in transactions) {
      final CalendarDay day = transaction.postedDay;
      if (currentDay != day) {
        currentDay = day;
        groupsOfCurrentDay.clear();
        listItems.add(
          ActivityDayHeader(label: _dayHeaderLabel(day, today, yesterday)),
        );
      }
      final SpendCategory? category = categories[transaction.categoryId];
      groupsOfCurrentDay
          .putIfAbsent(category?.id, () {
            final group = ActivityDayCategoryGroup(
              category: category,
              transactions: [],
            );
            listItems.add(group);
            return group;
          })
          .transactions
          .add(transaction);
    }
    return listItems;
  }

  static String _dayHeaderLabel(
    CalendarDay day,
    CalendarDay today,
    CalendarDay yesterday,
  ) {
    if (day == today) return 'Today';
    if (day == yesterday) return 'Yesterday';
    final DateTime midnight = day.localMidnight;
    if (day.year == today.year) {
      return DateFormat('EEEE, MMM d').format(midnight);
    }
    return DateFormat('EEEE, MMM d, y').format(midnight);
  }
}

sealed class const ActivityDayListItem();

class const ActivityDayHeader({required final String label})
    extends ActivityDayListItem;

/// One day's transactions in one category; a null [category] is uncategorized.
class const ActivityDayCategoryGroup({
  required final SpendCategory? category,
  required final List<BankTransaction> transactions,
}) extends ActivityDayListItem;

/// One card in the category's color, naming it over its [rows].
class const ActivityCategoryCard({
  required final SpendCategory? category,
  required final List<Widget> rows,
}) extends StatelessWidget {
  static const _colorBarWidth = 5.0;

  @override
  Widget build(BuildContext context) {
    final Color categoryColor = CategoryColor.forCategoryId(
      category?.id,
      categoryName: category?.name,
    );
    return ESurface(
      kind: ESurfaceKind.row,
      borderRadius: ELayout.borderRadiusMd,
      child: ClipRRect(
        borderRadius: ELayout.borderRadiusMd,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: _colorBarWidth,
              child: ColoredBox(color: categoryColor),
            ),
            Padding(
              padding: const EdgeInsets.only(left: _colorBarWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _categoryName(categoryColor),
                  for (var index = 0; index < rows.length; index++) ...[
                    if (index > 0)
                      const Divider(
                        height: 1,
                        indent: ELayout.spaceMd,
                        color: EColors.border,
                      ),
                    rows[index],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryName(Color categoryColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceMd,
        ELayout.spaceSm,
        ELayout.spaceMd,
        0,
      ),
      child: Text(
        category?.name ?? 'Uncategorized',
        style: EText.caption.copyWith(
          fontWeight: FontWeight.w700,
          color: categoryColor,
        ),
      ),
    );
  }
}

class const ActivityDayHeaderTile({
  required final String label,
  required final bool isFirst,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: isFirst ? ELayout.spaceXs : ELayout.spaceLg,
        bottom: ELayout.spaceSm,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: EText.body.medium.copyWith(
              fontWeight: FontWeight.w600,
              color: EColors.textSecondary,
              letterSpacing: 0.2,
            ),
          ),
          ELayout.hSpace.md,
          Expanded(child: Container(height: 1, color: EColors.border)),
        ],
      ),
    );
  }
}
