import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/trends/trend_spend_rate.dart';
import 'package:spend_trends/ui/activity/recategorize_sheet.dart';
import 'package:spend_trends/ui/trends/trend_point_contributors.dart';
import 'package:spend_trends/data/repositories/categories_repository.dart';
import 'package:spend_trends/ui/widgets/app_sheet_panel.dart';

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
  static const _contentMaxWidth = 720.0;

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
  /// Local category picks so rows update before the chart snapshot refreshes.
  final Map<String, String> _categoryOverrides = {};

  @override
  Widget build(BuildContext context) {
    return AppSheetPanel(
      heightFraction: 0.55,
      padForKeyboard: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: TrendPointContributorsSheet._contentMaxWidth,
          ),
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
        ),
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
          const SizedBox(height: ELayout.spaceXs),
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
    final TrendSpendRate spendRate = ref.watch(trendSpendRateProvider);
    final columnWidths = ContributorColumnWidths.measure(
      context,
      contributors: widget.contributors,
      spendRate: spendRate,
      categoryNameFor: (contributor) =>
          _categoryFor(contributor, categoryById)?.name ?? 'Uncategorized',
    );

    return Expanded(
      child: ECopyableRowsSelectionArea(
        headerCells: ContributorHeaderRow.copiedCells,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ELayout.spaceLg,
                ELayout.spaceXs,
                ELayout.spaceLg,
                0,
              ),
              child: ContributorHeaderRow(columnWidths: columnWidths),
            ),
            Expanded(
              child: ListView.builder(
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
                    showDivider: index < widget.contributors.length - 1,
                    category: _categoryFor(contributor, categoryById),
                    onCategorySelected: () => _changeCategory(contributor),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  SpendCategory? _categoryFor(
    TrendPointContributor contributor,
    Map<String, SpendCategory> categoryById,
  ) {
    final categoryId =
        _categoryOverrides[contributor.transaction.id] ??
        contributor.transaction.categoryId;
    if (categoryId == null) return null;
    return categoryById[categoryId];
  }

  Future<void> _changeCategory(TrendPointContributor contributor) async {
    final categoryId = await RecategorizeSheet.show(
      context,
      ref: ref,
      transaction: contributor.transaction,
    );
    if (!mounted || categoryId == null) return;
    setState(() => _categoryOverrides[contributor.transaction.id] = categoryId);
  }
}
