import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/trends/trend_spend_rate.dart';
import 'package:finances/ui/trends/trend_point_contributors.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:finances/ui/widgets/app_spreadsheet.dart';

enum _MoneyColumn() {
  pace,
  amount,
}

class const ContributorColumnWidths({
  required final double rank,
  required final double date,
  required final double merchant,
  required final double pace,
  required final double amount,
  required final double category,
}) {
  EAlignedColumns<_MoneyColumn> get _moneyColumns => EAlignedColumns(
    widths: {_MoneyColumn.pace: pace, _MoneyColumn.amount: amount},
    gap: ELayout.spaceMd,
  );

  static const paceHeader = 'Pace';
  static const amountHeader = 'Amount';

  /// Narrower than this, a merchant column says too little to identify the
  /// purchase.
  static const _legibleMerchantWidth = 140.0;

  /// The least width a one-line row needs. Narrower hosts stack each row.
  double get oneLineRowWidth =>
      rank +
      date +
      merchant.clamp(0.0, _legibleMerchantWidth) +
      pace +
      amount +
      category +
      3 * ELayout.spaceSm +
      2 * ELayout.spaceMd;

  static const _categoryChevronWidth = 12.0;
  static const _categoryChevronGap = 2.0;

  static ContributorColumnWidths measure(
    BuildContext context, {
    required List<TrendPointContributor> contributors,
    required TrendSpendRate spendRate,
    required String Function(TrendPointContributor contributor) categoryNameFor,
  }) {
    final rankStyle = EText.body.medium.copyWith(
      fontWeight: FontWeight.w600,
      color: EColors.textMuted,
    );
    final dateStyle = EText.body.medium.copyWith(color: EColors.textMuted);
    final merchantStyle = EText.body.medium.copyWith(
      fontWeight: FontWeight.w600,
    );
    final paceStyle = EText.body.medium.copyWith(
      fontWeight: FontWeight.w600,
      color: EColors.textMuted,
    );
    final amountStyle = EText.body.medium.copyWith(fontWeight: FontWeight.w600);
    final categoryStyle = EText.caption.copyWith(
      fontWeight: FontWeight.w600,
      color: FinanceColors.accentPrimary,
    );
    final headerStyle = EText.caption;

    var rankWidth = 0.0;
    var dateWidth = 0.0;
    var merchantWidth = 0.0;
    var paceWidth = paceHeader.laidOutWidthIn(context, headerStyle);
    var amountWidth = amountHeader.laidOutWidthIn(context, headerStyle);
    var categoryWidth = 0.0;

    for (var index = 0; index < contributors.length; index++) {
      final contributor = contributors[index];
      final transaction = contributor.transaction;
      final paceLabel = spendRate.paceLabel(
        contributor.smoothedContributionCents.round(),
      );
      final categoryLabel = categoryNameFor(contributor);

      rankWidth = _maxWidth(context, rankWidth, '${index + 1}', rankStyle);
      dateWidth = _maxWidth(
        context,
        dateWidth,
        DateFormat.yMMMd().format(transaction.postedDay.localMidnight),
        dateStyle,
      );
      merchantWidth = _maxWidth(
        context,
        merchantWidth,
        transaction.merchantLabel,
        merchantStyle,
      );
      paceWidth = _maxWidth(context, paceWidth, paceLabel, paceStyle);
      amountWidth = _maxWidth(
        context,
        amountWidth,
        formatCents(transaction.amountCents),
        amountStyle,
      );
      categoryWidth = _maxWidth(
        context,
        categoryWidth,
        categoryLabel,
        categoryStyle,
      );
    }

    return ContributorColumnWidths(
      rank: rankWidth,
      date: dateWidth,
      merchant: merchantWidth,
      pace: paceWidth,
      amount: amountWidth,
      category: categoryWidth + _categoryChevronGap + _categoryChevronWidth,
    );
  }

  static double _maxWidth(
    BuildContext context,
    double current,
    String text,
    TextStyle style,
  ) {
    final width = text.laidOutWidthIn(context, style);
    return width > current ? width : current;
  }
}

class const ContributorHeaderRow({
  required final ContributorColumnWidths columnWidths,
}) extends StatelessWidget {
  static const copiedCells = [
    '#',
    'Date',
    'Merchant',
    ContributorColumnWidths.paceHeader,
    ContributorColumnWidths.amountHeader,
    'Category',
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ELayout.spaceXs),
      child: Row(
        children: [
          AppSpreadsheetCell(width: columnWidths.rank, child: const SizedBox()),
          ELayout.hSpace.sm,
          AppSpreadsheetCell(width: columnWidths.date, child: const SizedBox()),
          ELayout.hSpace.sm,
          Flexible(
            fit: FlexFit.loose,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return AppSpreadsheetCell(
                  width: columnWidths.merchant.clamp(0.0, constraints.maxWidth),
                  child: const SizedBox(),
                );
              },
            ),
          ),
          ELayout.hSpace.md,
          ...columnWidths._moneyColumns.line(_MoneyColumn.values, {
            _MoneyColumn.pace: _moneyHeader(ContributorColumnWidths.paceHeader),
            _MoneyColumn.amount: _moneyHeader(
              ContributorColumnWidths.amountHeader,
            ),
          }),
          ELayout.hSpace.sm,
          AppSpreadsheetCell(
            width: columnWidths.category,
            child: const SizedBox(),
          ),
        ],
      ),
    );
  }

  Widget _moneyHeader(String label) => Align(
    alignment: Alignment.centerRight,
    child: Text(
      label,
      style: EText.caption,
      maxLines: 1,
      textAlign: TextAlign.right,
    ),
  );
}

class const ContributorRow({
  required final TrendPointContributor contributor,
  required final int rank,
  required final TrendSpendRate spendRate,
  required final ContributorColumnWidths columnWidths,

  /// Two lines for hosts too narrow for [ContributorColumnWidths].
  required final bool stacked,
  required final bool showDivider,
  required final SpendCategory? category,
  required final VoidCallback onCategorySelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ECopyableRow(
      cells: [
        '$rank',
        _postedDate,
        _merchantName,
        _pace,
        formatCents(contributor.transaction.amountCents),
        _categoryName,
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: ELayout.spaceSm),
        decoration: showDivider ? _rowDivider : null,
        child: stacked ? _twoLines() : _oneLine(),
      ),
    );
  }

  Widget _oneLine() {
    return Row(
      children: [
        _rankLabel(),
        ELayout.hSpace.sm,
        _postedDateLabel(),
        ELayout.hSpace.sm,
        _merchantTitle(),
        ELayout.hSpace.md,
        ...columnWidths._moneyColumns.line(_MoneyColumn.values, {
          _MoneyColumn.pace: Align(
            alignment: Alignment.centerRight,
            child: _paceText(),
          ),
          _MoneyColumn.amount: _amountText(),
        }),
        ELayout.hSpace.sm,
        _categoryColumn(),
      ],
    );
  }

  /// Merchant and amount first: they identify the purchase. Date, category and
  /// pace sit under them.
  Widget _twoLines() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rankLabel(),
        ELayout.hSpace.sm,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: _merchantText()),
                  ELayout.hSpace.md,
                  _amountLabel(),
                ],
              ),
              // The pace drops to its own line before the category gets
              // clipped.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ELayout.spaceSm,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_postedDate, style: _mutedStyle, maxLines: 1),
                      ELayout.hSpace.sm,
                      Flexible(child: _categoryPicker()),
                    ],
                  ),
                  _paceText(),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const _rowDivider = BoxDecoration(
    border: Border(bottom: BorderSide(color: EColors.border, width: 0.5)),
  );

  static TextStyle get _mutedStyle =>
      EText.body.medium.copyWith(color: EColors.textMuted);

  Widget _rankLabel() {
    return AppSpreadsheetCell(
      width: columnWidths.rank,
      child: Text(
        '$rank',
        style: EText.body.medium.copyWith(
          fontWeight: FontWeight.w600,
          color: EColors.textMuted,
        ),
        maxLines: 1,
      ),
    );
  }

  Widget _postedDateLabel() {
    return AppSpreadsheetCell(
      width: columnWidths.date,
      child: Text(_postedDate, style: _mutedStyle, maxLines: 1),
    );
  }

  Widget _merchantTitle() {
    return Flexible(
      fit: FlexFit.loose,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = columnWidths.merchant.clamp(0.0, constraints.maxWidth);
          return AppSpreadsheetCell(width: width, child: _merchantText());
        },
      ),
    );
  }

  Widget _merchantText() {
    return Text(
      _merchantName,
      style: EText.body.medium.copyWith(fontWeight: FontWeight.w600),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _paceText() {
    return Text(
      _pace,
      style: _mutedStyle.copyWith(fontWeight: FontWeight.w600),
      maxLines: 1,
      textAlign: TextAlign.right,
    );
  }

  Widget _amountLabel() {
    return AppSpreadsheetCell(width: columnWidths.amount, child: _amountText());
  }

  Widget _amountText() {
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        formatCents(contributor.transaction.amountCents),
        style: EText.body.medium.copyWith(fontWeight: FontWeight.w600),
        maxLines: 1,
        textAlign: TextAlign.right,
      ),
    );
  }

  Widget _categoryColumn() {
    return AppSpreadsheetCell(
      width: columnWidths.category,
      child: _categoryPicker(),
    );
  }

  Widget _categoryPicker() {
    return InkWell(
      onTap: onCategorySelected,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                _categoryName,
                style: EText.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: FinanceColors.accentPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.expand_more,
              size: 12,
              color: FinanceColors.accentPrimary,
            ),
          ],
        ),
      ),
    );
  }

  String get _postedDate => DateFormat.yMMMd().format(
    contributor.transaction.postedDay.localMidnight,
  );

  String get _pace =>
      spendRate.paceLabel(contributor.smoothedContributionCents.round());

  String get _categoryName => category?.name ?? 'Uncategorized';

  String get _merchantName => contributor.transaction.merchantLabel;
}
