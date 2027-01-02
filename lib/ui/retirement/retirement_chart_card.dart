import 'dart:isolate';
import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/ui/theme/owned_asset_kind_color.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/accounts/owned_asset_kind.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement_turning_point.dart';
import 'package:finances/domain/retirement/savings_balances.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/ui/retirement/savings_history.dart';
import 'package:finances/ui/retirement/turning_point_marks.dart';
import 'package:finances/ui/retirement/turning_point_stepper.dart';
import 'package:finances/ui/theme/finance_colors.dart';

/// History through the plan's own "today", so the actual and simulated halves
/// of the chart meet on the same day.
final _savingsHistoryProvider = FutureProvider.family<SavingsHistory, DateTime>(
  (ref, today) async {
    final Map<String, Account> accounts = await ref.watch(
      accountsMapProvider.future,
    );
    final List<BankTransaction> transactions = await ref.watch(
      transactionsListProvider.future,
    );
    final List<AccountBalanceSnapshot> balanceSnapshots = await ref.watch(
      accountBalanceSnapshotsProvider.future,
    );
    final List<OwnedAssetWithValuations> ownedAssets = await ref.watch(
      ownedAssetsListProvider.future,
    );
    final List<Account> accountList = accounts.values.toList();
    return Isolate.run(
      () => SavingsHistory.reconstruct(
        today: today,
        accounts: accountList,
        transactions: transactions,
        balanceSnapshots: balanceSnapshots,
        ownedAssets: ownedAssets,
      ),
    );
  },
);

/// Liquid savings by tax type and home equity: actual month by month since
/// Trends history begins, then simulated year by year, with the age at each
/// [RetirementTurningPoint] above its line.
///
/// Dragging across the chart, tapping it, or the arrows select a turning
/// point: the legend then reads that year instead of today.
class const RetirementChartCard({
  required final Retirement retirement,

  /// Switches the card to another chart; sits above everything else.
  final Widget? chartPicker,

  /// Shares its line with Clear, which sits at the right.
  required final Widget heading,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<RetirementChartCard> createState() =>
      _RetirementChartCardState();
}

class _RetirementChartCardState() extends ConsumerState<RetirementChartCard> {
  static const _chartHeight = 290.0;
  static const _liquidTotalColor = Color(0xFFB9AFFF);

  /// What happens at the selected turning point, rather than its year: when
  /// an assumption moves the year, the selection moves with it. Null when
  /// cleared.
  PlanChange? _selectedChange;

  @override
  Widget build(BuildContext context) {
    final SavingsHistory? savingsHistory = ref
        .watch(
          _savingsHistoryProvider(widget.retirement.start.today.startOfDay),
        )
        .asData
        ?.value;
    final List<_DatedSavings> points = [
      for (final savingsOnDay
          in savingsHistory?.inDollarsOf(
                widget.retirement.start.today,
                inflationPercent:
                    widget.retirement.assumptions.inflationPercent,
              ) ??
              [_savingsToday()])
        _DatedSavings(date: savingsOnDay.day, savings: savingsOnDay),
      for (final year in widget.retirement.years)
        _DatedSavings(date: _dateOfYear(year.year), savings: year),
    ];
    final List<_RetirementLine> lines = _lines();
    final List<RetirementTurningPoint> turningPoints =
        RetirementTurningPoint.of(widget.retirement);
    final RetirementTurningPoint? selected = turningPoints
        .where((point) => point.changes.contains(_selectedChange))
        .firstOrNull;
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.chartPicker != null) ...[
            widget.chartPicker!,
            ELayout.vSpace.sm,
          ],
          Row(
            children: [
              Expanded(child: widget.heading),
              _clearButton(selected),
            ],
          ),
          ELayout.vSpace.sm,
          TurningPointStepper(
            turningPoints: turningPoints,
            selected: selected,
            onTurningPointSelected: _select,
          ),
          ELayout.vSpace.sm,
          SizedBox(
            height: _chartHeight,
            child: _chart(lines, points, turningPoints, selected),
          ),
          ELayout.vSpace.sm,
          _legendMoment(selected ?? turningPoints.first),
          EChartLegend(
            entries: lines.mapL(
              (line) => _legendEntry(
                line,
                selected?.projectedYear ?? _savingsToday(),
              ),
            ),
          ),
          ELayout.vSpace.xs,
          EBulletList(
            bullets: [
              'Actual through today, projected after.',
              if (!widget.retirement.canRetire)
                'Savings run out at every retirement age.',
            ],
          ),
        ],
      ),
    );
  }

  void _select(RetirementTurningPoint turningPoint) {
    if (turningPoint.changes.contains(_selectedChange)) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedChange = turningPoint.changes.first);
  }

  /// Keeps its place while nothing is selected, so the chart does not jump
  /// under the finger that selects the first turning point.
  Widget _clearButton(RetirementTurningPoint? selected) => Visibility(
    visible: selected != null,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: TextButton.icon(
      onPressed: () => setState(() => _selectedChange = null),
      style: TextButton.styleFrom(
        foregroundColor: EColors.textPrimary,
        backgroundColor: EColors.surfaceRaised,
        textStyle: EText.caption,
        iconSize: ELayout.typeSize(14),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(
          horizontal: ELayout.spaceSm,
          vertical: ELayout.spaceXs,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: ELayout.borderRadiusSm,
          side: BorderSide(color: EColors.borderStrong),
        ),
      ),
      icon: const Icon(Icons.close),
      iconAlignment: IconAlignment.end,
      label: const Text('Clear'),
    ),
  );

  /// Whose age and which year the legend's values are for.
  Widget _legendMoment(RetirementTurningPoint turningPoint) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: 'At ${turningPoint.age}',
          style: EText.body.small.semibold.copyWith(color: EColors.textPrimary),
        ),
        TextSpan(
          text: turningPoint.projectedYear == null
              ? '  ·  today'
              : '  ·  ${turningPoint.year}, projected',
          style: EText.caption.copyWith(color: EColors.textMuted),
        ),
      ],
    ),
  );

  /// The simulation's starting balances. They open the chart when there is no
  /// history, because the first simulated year ends a year from today and
  /// today would otherwise fall left of the plot.
  SavingsOnDay _savingsToday() {
    final RetirementStartingPoint start = widget.retirement.start;
    return SavingsOnDay(
      day: start.today,
      taxable: start.balanceFor(AccountTaxTreatment.taxable),
      traditional: start.balanceFor(AccountTaxTreatment.traditional),
      roth: start.balanceFor(AccountTaxTreatment.roth),
      college: start.balanceFor(AccountTaxTreatment.college),
      homeEquity: start.homeValue - start.mortgageBalance,
    );
  }

  List<_RetirementLine> _lines() => [
    _RetirementLine(
      id: 'liquid',
      label: 'Liquid total',
      color: _liquidTotalColor,
      balanceIn: (savings) => savings.liquid,
    ),
    for (final treatment in [
      AccountTaxTreatment.taxable,
      AccountTaxTreatment.traditional,
      AccountTaxTreatment.roth,
      AccountTaxTreatment.college,
    ])
      _RetirementLine(
        id: treatment.name,
        label: treatment.label,
        color: treatment.color,
        balanceIn: (savings) => savings.balanceFor(treatment),
      ),
    _RetirementLine(
      id: 'home',
      label: 'Home equity',
      color: OwnedAssetKind.home.lineColor,
      balanceIn: (savings) => savings.homeEquity,
      dash: EChartStrokeDash.dotted,
    ),
  ];

  Widget _chart(
    List<_RetirementLine> lines,
    List<_DatedSavings> points,
    List<RetirementTurningPoint> turningPoints,
    RetirementTurningPoint? selected,
  ) {
    final double peakMillions =
        points
            .map(
              (point) => lines
                  .map((line) => line.heightFor(point.savings))
                  .reduce(math.max),
            )
            .reduce(math.max) /
        1e6;
    final marks = TurningPointMarks(
      marks: [
        for (final turningPoint in turningPoints)
          TurningPointMark(
            age: turningPoint.age,
            date: _dateOfYear(turningPoint.year),
            color: _markColor(turningPoint),
            isSelected: turningPoint == selected,
            label: selected != null ? null : _markLabel(turningPoint),
          ),
      ],
      selectedDots: [
        if (selected != null)
          for (final line in lines)
            TurningPointDot(
              color: line.color,
              value:
                  line.heightFor(selected.projectedYear ?? _savingsToday()) /
                  1e6,
            ),
      ],
    );
    return EChart<int>(
      start: points.first.date,
      end: points.last.date,
      topPadding: TurningPointMarks.heightAbovePlot,
      valueScale: EChartValueScale.nice(peakMillions, tickSuffix: 'M'),
      series: lines.mapL(
        (line) => EChartSeries<int>.line(
          id: line.id,
          color: line.color,
          dash: line.dash,
          strokeWidth: line.id == 'liquid' ? 2.5 : 1.5,
          hits: EChartPointHits.ignore,
          points: [
            for (final point in points)
              EChartPoint<int>(
                date: point.date,
                value: line.heightFor(point.savings) / 1e6,
                id: point.date.millisecondsSinceEpoch,
              ),
          ],
        ),
      ),
      annotations: [marks],
      onPlotScrubbed: (local, plot) =>
          _select(turningPoints[marks.indexNearest(local.dx, plot)]),
    );
  }

  static const _retirementColor = Color(0xFF94D5BD);
  static const _todayColor = Color(0xFF9CAEC6);

  Color _markColor(RetirementTurningPoint turningPoint) {
    if (turningPoint.changes.contains(PlanChange.savingsRunOut)) {
      return EColors.danger;
    }
    if (turningPoint.changes.contains(PlanChange.retirement)) {
      return _retirementColor;
    }
    if (turningPoint.changes.contains(PlanChange.today)) return _todayColor;
    return EColors.textTertiary;
  }

  /// The two dates worth naming before anything is selected.
  String? _markLabel(RetirementTurningPoint turningPoint) {
    if (turningPoint.changes.contains(PlanChange.retirement)) {
      return 'Retirement';
    }
    if (turningPoint.changes.contains(PlanChange.today)) return 'Today';
    return null;
  }

  /// Each simulated year is one year-long step from today.
  DateTime _dateOfYear(int year) => DateTime(
    year,
    widget.retirement.start.today.month,
    widget.retirement.start.today.day,
  );

  EChartLegendEntry _legendEntry(
    _RetirementLine line,
    SavingsBalances savings,
  ) => EChartLegendEntry(
    swatch: Container(width: 10, height: 10, color: line.color),
    label: line.label,
    labelStyle: EText.caption.copyWith(
      color: Color.lerp(line.color, EColors.textPrimary, 0.4),
    ),
    valueStyle: EText.caption.semibold.copyWith(
      color: Color.lerp(line.color, EColors.textPrimary, 0.65),
    ),
    value: formatCentsWholeDollars((line.heightFor(savings) * 100).round()),
  );
}

class const _RetirementLine({
  required final String id,
  required final String label,
  required final Color color,
  required final double Function(SavingsBalances savings) balanceIn,
  final EChartStrokeDash dash = EChartStrokeDash.solid,
}) {
  /// What the line and the legend show: nothing held when the balance is
  /// debt, which the chart has no room for below zero.
  double heightFor(SavingsBalances savings) => math.max(0, balanceIn(savings));
}

class const _DatedSavings({
  required final DateTime date,
  required final SavingsBalances savings,
});
