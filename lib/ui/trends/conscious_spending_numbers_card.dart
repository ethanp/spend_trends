import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/categories/conscious_spending_area.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:finances/domain/categories/conscious_spending_numbers.dart';
import 'package:finances/ui/theme/finance_colors.dart';
import 'package:finances/ui/trends/trends_providers.dart';
import 'package:finances/ui/trends/where_pay_went_tile.dart';
import 'package:finances/ui/widgets/help_tooltip.dart';

/// The three numbers over 2y · 1y · 6mo against their guidelines, dollars
/// always as a month over a year. Investments' guideline is what retiring at
/// the planned age needs, once the retirement plan can run (birth year set);
/// Ramit's 10% until then. Null [consciousSpendingNumbers] (still computing)
/// keeps the card's full shape with dashes, so the numbers land without a jump.
///
/// Where pay went leads as donuts, then each area is a tile; tiles reflow
/// into balanced rows with the card's width and their type grows with the
/// tile.
class const ConsciousSpendingNumbersCard({
  required final ConsciousSpendingNumbers? consciousSpendingNumbers,
}) extends ConsumerWidget {
  static const _tileTypeScale = EWidthScaledTypeBounds(
    referenceWidth: 360,
    maxScale: 1.6,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SpendCategory> categories =
        ref.watch(categoriesListProvider).value ?? const [];
    final RetirementSavingsTarget? retirementTarget = ref
        .watch(retirementProvider)
        .asData
        ?.value
        .savingsTarget;
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ECardHeader(title: 'Where my income goes'),
          if (retirementTarget != null) ...[
            ELayout.vSpace.sm,
            Text(
              _retirementTargetCaption(retirementTarget),
              style: EText.body.medium,
            ),
          ],
          ELayout.vSpace.md,
          EBalancedRowsTileGrid(
            minTileWidth: 260,
            gutter: ELayout.spaceMd,
            tileTypeScale: _tileTypeScale,
            sideBySideTileSurface: ESurfaceKind.inset,
            tiles: [
              WherePayWentTile(
                consciousSpendingNumbers: consciousSpendingNumbers,
              ),
              ..._numberTiles(retirementTarget, categories),
            ],
            trailing: _captions(),
          ),
        ],
      ),
    );
  }

  /// One per area, then spending left out of the plan, then Savings (what is
  /// left).
  List<Widget> _numberTiles(
    RetirementSavingsTarget? retirementTarget,
    List<SpendCategory> categories,
  ) {
    return [
      for (final area in ConsciousSpendingArea.values)
        _ConsciousSpendingNumberTile(
          consciousSpendingNumbers: consciousSpendingNumbers,
          name: area.displayName,
          explanation: _areaExplanation(area, categories),
          color: area.color,
          guideline: ConsciousSpendingGuideline.forArea(
            area,
            retirementTarget: retirementTarget,
          ),
          isFirst: area == ConsciousSpendingArea.values.first,
          percentOfPay: (totals) => totals.percentOfPay(area),
          annualCents: (totals) => totals.annualCents(area),
        ),
      if (consciousSpendingNumbers?.totalsByWindow.values.any(
            (totals) => totals.unclassifiedCents != 0,
          ) ??
          false)
        _ConsciousSpendingNumberTile(
          consciousSpendingNumbers: consciousSpendingNumbers,
          name: 'Unclassified',
          explanation:
              'Spending that belongs to no area yet, so the three areas '
              'understate where pay went.\n\nUncategorized rows, and '
              'categories with no area. Set areas on Categories.',
          color: EColors.textMuted,
          percentOfPay: (totals) => totals.unclassifiedPercentOfPay,
          annualCents: (totals) => totals.annualUnclassifiedCents,
        ),
      _ConsciousSpendingNumberTile(
        consciousSpendingNumbers: consciousSpendingNumbers,
        name: 'Left out of plan',
        explanation:
            'Real money spent that is not part of what your life normally '
            'costs, such as paying for two homes during a move, or closing '
            'costs. It does not count toward lifestyle cost or the spending '
            'your retirement plan assumes.\n\nRows whose rule has “Leave out '
            'of plan” switched on.',
        color: FinanceColors.excludedFromLifestyleCosts,
        percentOfPay: (totals) => totals.excludedFromLifestylePercentOfPay,
        annualCents: (totals) => totals.annualExcludedFromLifestyleCents,
      ),
      _ConsciousSpendingNumberTile(
        consciousSpendingNumbers: consciousSpendingNumbers,
        name: 'Savings',
        explanation:
            'Whether cash is piling up or draining. Investing is counted '
            'separately, so near 0% means every dollar was given a job. '
            'Negative means cash was drawn down.\n\nPay, less every card '
            'beside this one.',
        color: FinanceColors.savings,
        guideline: ConsciousSpendingGuideline.savings,
        percentOfPay: (totals) => totals.savingsPercentOfPay,
        annualCents: (totals) => totals.annualSavingsCents,
      ),
    ];
  }

  Widget _captions() =>
      EReadableMeasure(child: EBulletList(bullets: _readingKeyBullets));

  /// What to change to retire as planned, in this month's terms.
  String _retirementTargetCaption(RetirementSavingsTarget target) {
    final String spendingCap = _perMonthPhrase(
      (target.maxNonHousingSpendingAnnual * 100).round(),
    );
    final String investing = _perMonthPhrase(
      (target.requiredInvestingAnnual.clamp(0, double.infinity) * 100).round(),
    );
    return 'To retire at ${target.retirementAge} as planned: spend at most '
        '$spendingCap outside housing and invest $investing, mortgage '
        'principal included.';
  }

  /// How fresh the numbers are, how to read their colors, and the
  /// definitions that change what a number means.
  List<String> get _readingKeyBullets => [
    consciousSpendingNumbers == null
        ? 'Computing.'
        : 'Through ${DateFormat.MMMd().format(consciousSpendingNumbers!.lastDay)}.',
    'Shares are of pay: take-home plus payroll contributions.',
    'Percentages beside headings are guidelines. The plan sets the investment target when available.',
  ];

  /// The area's meaning, followed by the categories that fill it.
  String _areaExplanation(
    ConsciousSpendingArea area,
    List<SpendCategory> categories,
  ) {
    final List<String> names = categories
        .whereL(
          (category) =>
              !category.archived && category.consciousSpendingArea == area,
        )
        .mapL((category) => category.name);
    if (names.isEmpty) return area.explanation;
    return '${area.explanation}\n\nCategories: ${names.join(', ')}.';
  }

  static String _perMonthPhrase(int annualCents) =>
      '${formatCentsWholeDollars((annualCents / 12).round())}/mo';
}

/// One small multiple: the name and its guideline, then 2y · 1y · 6mo of
/// share of pay (the figure to read first), actual dollars, and the
/// guideline's dollars on that window's pay. Dollar cells stack the month
/// over the year. Color marks only how far each share sits from its
/// guideline. A null [guideline] (excluded spending) has no target row and
/// no color.
///
/// Alone in a row (a phone), only the first repeats the window header; side
/// by side, each tile has its own.
class const _ConsciousSpendingNumberTile({
  required final ConsciousSpendingNumbers? consciousSpendingNumbers,
  required final String name,
  required final String explanation,
  required final Color color,
  final ConsciousSpendingGuideline? guideline,
  final bool isFirst = false,
  required final int? Function(ConsciousSpendingWindowTotals totals)
  percentOfPay,
  required final int? Function(ConsciousSpendingWindowTotals totals)
  annualCents,
}) extends StatelessWidget {
  static const _rowLabels = ['of pay', 'actual', 'target'];

  @override
  Widget build(BuildContext context) {
    final _TileTypeRamp typeRamp = _TileTypeRamp(EWidthScaledType.of(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceXs,
      children: [
        _heading(typeRamp),
        _figures(
          typeRamp,
          showColumnHeaders:
              isFirst || EBalancedRowsTileGrid.columnCountOf(context) > 1,
        ),
      ],
    );
  }

  Widget _heading(_TileTypeRamp typeRamp) => Row(
    spacing: ELayout.spaceXs,
    children: [
      Flexible(child: _nameAndGuideline(typeRamp)),
      HelpTooltip(message: explanation),
    ],
  );

  Widget _nameAndGuideline(_TileTypeRamp typeRamp) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: name,
            style: typeRamp.heading.copyWith(color: color),
          ),
          if (guideline != null)
            TextSpan(
              text: '  ${guideline!.boundedTargetLabel}',
              style: typeRamp.label,
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _figures(_TileTypeRamp typeRamp, {required bool showColumnHeaders}) {
    const windows = ConsciousSpendingWindow.values;
    return EAlignedFigureColumns(
      labelStyle: typeRamp.label,
      labelsToAlignWith: _rowLabels,
      maxFigureColumnWidth: 96,
      columnHeaders: showColumnHeaders
          ? windows.mapL((window) => window.label)
          : const [],
      rows: [
        EFigureRow(
          label: 'of pay',
          figures: windows.mapL(
            (window) => _percentFigure(typeRamp, _totalsFor(window)),
          ),
        ),
        EFigureRow(
          label: 'actual',
          figures: windows.mapL(
            (window) => _monthOverYearFigure(
              typeRamp,
              _actualAnnualCents(window),
              monthStyle: typeRamp.dollars,
            ),
          ),
        ),
        if (guideline != null && guideline!.targetPercent > 0)
          EFigureRow(
            label: 'target',
            figures: windows.mapL(
              (window) => _monthOverYearFigure(
                typeRamp,
                _targetAnnualCents(window),
                monthStyle: typeRamp.targetDollars,
              ),
            ),
          ),
      ],
    );
  }

  ConsciousSpendingWindowTotals? _totalsFor(ConsciousSpendingWindow window) =>
      consciousSpendingNumbers?.totalsFor(window);

  int? _actualAnnualCents(ConsciousSpendingWindow window) {
    final ConsciousSpendingWindowTotals? totals = _totalsFor(window);
    if (totals == null) return null;
    return annualCents(totals);
  }

  /// The guideline's dollars on that window's pay.
  int? _targetAnnualCents(ConsciousSpendingWindow window) {
    final ConsciousSpendingWindowTotals? totals = _totalsFor(window);
    if (totals == null) return null;
    return guideline!.impliedCents(totals.annualPayCents);
  }

  Widget _percentFigure(
    _TileTypeRamp typeRamp,
    ConsciousSpendingWindowTotals? totals,
  ) {
    final int? percent = totals == null ? null : percentOfPay(totals);
    if (percent == null) return Text('—', style: typeRamp.percent);
    return Text(
      '${percent < 0 ? '−${-percent}' : percent}%',
      style: typeRamp.percent,
    );
  }

  /// The month's dollars, with the year's beneath in muted small type. Null
  /// (still computing) keeps both lines as dashes.
  Widget _monthOverYearFigure(
    _TileTypeRamp typeRamp,
    int? annualCents, {
    required TextStyle monthStyle,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: annualCents == null
                    ? '—'
                    : _signedWholeDollars((annualCents / 12).round()),
                style: monthStyle,
              ),
              TextSpan(text: ' /mo', style: typeRamp.unit),
            ],
          ),
        ),
        Text(
          '${annualCents == null ? '—' : _signedWholeDollars(annualCents)} /yr',
          style: typeRamp.unit,
        ),
      ],
    );
  }

  /// `−$2.3k` for a draw-down; the shared formatter only handles the sign
  /// for small amounts.
  static String _signedWholeDollars(int cents) {
    if (cents < 0) return '−${formatCentsWholeDollars(-cents)}';
    return formatCentsWholeDollars(cents);
  }
}

/// The tile's styles at its width: share of pay leads, actual dollars next,
/// target dollars and units muted.
class _TileTypeRamp(final EWidthTypeScale typeScale) {
  static const _tabularFigures = [FontFeature.tabularFigures()];

  late final TextStyle heading = typeScale.apply(
    EText.body.medium.copyWith(fontWeight: FontWeight.w700),
  );

  late final TextStyle label = typeScale.apply(
    EText.caption.copyWith(color: EColors.textMuted),
  );

  late final TextStyle percent = typeScale.apply(
    EText.body.large.copyWith(
      color: EColors.textPrimary,
      fontWeight: FontWeight.w700,
      height: 1.25,
      fontFeatures: _tabularFigures,
    ),
  );

  late final TextStyle dollars = typeScale.apply(
    EText.body.small.copyWith(
      color: EColors.textPrimary,
      fontFeatures: _tabularFigures,
    ),
  );

  late final TextStyle targetDollars = dollars.copyWith(
    color: EColors.textMuted,
  );

  late final TextStyle unit = typeScale.apply(
    EText.body.tiny.copyWith(
      color: EColors.textMuted,
      fontFeatures: _tabularFigures,
    ),
  );
}

/// The card on live numbers, for a page that only has to place it.
class const IncomeAllocation() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ConsciousSpendingNumbers> numbers = ref.watch(
      consciousSpendingNumbersProvider,
    );
    if (numbers.hasError && !numbers.hasValue) {
      return ELoadErrorView(
        screenName: 'Where my income goes',
        error: numbers.error!,
        stackTrace: numbers.stackTrace,
      );
    }
    return ConsciousSpendingNumbersCard(
      consciousSpendingNumbers: numbers.value,
    );
  }
}
