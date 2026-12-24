import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/trend_spend_rate.dart';
import 'package:finances/ui/activity/recategorize_sheet.dart';
import 'package:finances/ui/trends/trend_point_contributors.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/ui/widgets/app_sheet_panel.dart';

import 'contributors/contributor_table.dart';
import 'trends_providers.dart';

/// Modal listing the top transactions feeding a trendline at a tap date.
class const TrendPointContributorsSheet({
  required final String seriesName,
  required final DateTime tapDate,
  required final List<TrendPointContributor> contributors,

  /// Series smoothed value at [tapDate], annualized; shown at the Trends rate.
  required final int linePaceCents,
}) extends ConsumerStatefulWidget {
  /// Wide enough for one-line rows with a whole merchant name. Material caps a
  /// bottom sheet at 640 unless told otherwise.
  static const _sheetMaxWidth = 800.0;

  static Future<void> show(
    BuildContext context, {
    required String seriesName,
    required DateTime tapDate,
    required List<TrendPointContributor> contributors,
    required int linePaceCents,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: _sheetMaxWidth),
      builder: (_) => TrendPointContributorsSheet(
        seriesName: seriesName,
        tapDate: tapDate,
        contributors: contributors,
        linePaceCents: linePaceCents,
      ),
    );
  }

  @override
  ConsumerState<TrendPointContributorsSheet> createState() =>
      _TrendPointContributorsSheetState();
}

class _TrendPointContributorsSheetState()
    extends ConsumerState<TrendPointContributorsSheet> {
  @override
  Widget build(BuildContext context) {
    return AppSheetPanel(
      heightFraction: 0.55,
      padForKeyboard: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHeader(),
          if (widget.contributors.isEmpty)
            _emptyState()
          else
            _contributorList(),
        ],
      ),
    );
  }

  Widget _sheetHeader() {
    final linePaceLabel = ref
        .watch(trendSpendRateProvider)
        .paceLabel(widget.linePaceCents);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceLg,
        ELayout.spaceLg,
        ELayout.spaceLg,
        ELayout.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Top contributors', style: EText.sectionTitle),
          ELayout.vSpace.xs,
          Text(
            '${widget.seriesName} · '
            '${DateFormat.yMMMd().format(widget.tapDate)} · '
            'line $linePaceLabel',
            style: EText.caption,
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Expanded(
      child: Center(
        child: Text(
          'No transactions in this window.',
          style: EText.body.medium,
        ),
      ),
    );
  }

  Widget _contributorList() {
    final categories =
        ref.watch(categoriesListProvider).asData?.value ??
        const <SpendCategory>[];
    final categoryById = {
      for (final category in categories) category.id: category,
    };
    final List<BankTransaction> savedTransactions =
        ref.watch(transactionsListProvider).value ?? const [];
    final TrendSpendRate spendRate = ref.watch(trendSpendRateProvider);
    final columnWidths = ContributorColumnWidths.measure(
      context,
      contributors: widget.contributors,
      spendRate: spendRate,
      categoryNameFor: (contributor) =>
          _categoryFor(contributor, categoryById, savedTransactions)?.name ??
          'Uncategorized',
    );

    return Expanded(
      child: ECopyableRowsSelectionArea(
        headerCells: ContributorHeaderRow.copiedCells,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bool stacked =
                constraints.maxWidth - 2 * ELayout.spaceLg <
                columnWidths.oneLineRowWidth;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!stacked) _columnHeader(columnWidths),
                Expanded(
                  child: _rows(
                    columnWidths: columnWidths,
                    stacked: stacked,
                    spendRate: spendRate,
                    categoryById: categoryById,
                    savedTransactions: savedTransactions,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _columnHeader(ContributorColumnWidths columnWidths) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceLg,
        ELayout.spaceXs,
        ELayout.spaceLg,
        0,
      ),
      child: ContributorHeaderRow(columnWidths: columnWidths),
    );
  }

  Widget _rows({
    required ContributorColumnWidths columnWidths,
    required bool stacked,
    required TrendSpendRate spendRate,
    required Map<String, SpendCategory> categoryById,
    required List<BankTransaction> savedTransactions,
  }) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceLg,
        0,
        ELayout.spaceLg,
        ELayout.spaceLg,
      ),
      itemCount: widget.contributors.length,
      itemBuilder: (context, index) {
        final contributor = widget.contributors[index];
        return ContributorRow(
          contributor: contributor,
          rank: index + 1,
          spendRate: spendRate,
          columnWidths: columnWidths,
          stacked: stacked,
          showDivider: index < widget.contributors.length - 1,
          category: _categoryFor(contributor, categoryById, savedTransactions),
          onCategorySelected: () => _changeCategory(contributor),
        );
      },
    );
  }

  SpendCategory? _categoryFor(
    TrendPointContributor contributor,
    Map<String, SpendCategory> categoryById,
    List<BankTransaction> savedTransactions,
  ) {
    final categoryId = _savedTransaction(
      contributor,
      savedTransactions,
    ).categoryId;
    if (categoryId == null) return null;
    return categoryById[categoryId];
  }

  /// The contributor's transaction as last saved. [contributor] holds it as it
  /// was when the sheet opened, before any note or category edit made here.
  BankTransaction _savedTransaction(
    TrendPointContributor contributor,
    List<BankTransaction> savedTransactions,
  ) {
    return savedTransactions.firstWhere(
      (transaction) => transaction.id == contributor.transaction.id,
      orElse: () => contributor.transaction,
    );
  }

  Future<void> _changeCategory(TrendPointContributor contributor) async {
    await RecategorizeSheet.show(
      context,
      ref: ref,
      transaction: _savedTransaction(
        contributor,
        ref.read(transactionsListProvider).value ?? const [],
      ),
    );
  }
}
