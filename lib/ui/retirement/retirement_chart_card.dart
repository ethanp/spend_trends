import 'dart:isolate';
import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/ui/theme/owned_asset_kind_color.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/account_balance_snapshot.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/accounts/owned_asset_kind.dart';
import 'package:finances/domain/accounts/account_tax_treatment.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/savings_balances.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/ui/retirement/savings_history.dart';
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
/// Trends history begins, then simulated year by year, with today and the
/// retirement age marked.
class const RetirementChartCard({
  required final Retirement retirement,

  /// What tops the card, above the chart.
  final Widget header = const ECardHeader(
    title: 'Account totals (today’s dollars)',
  ),
}) extends ConsumerWidget {
  static const _chartHeight = 320.0;
  static const _retirementColor = Color(0xFF94D5BD);
  static const _todayColor = Color(0xFF9CAEC6);
  static const _liquidTotalColor = Color(0xFFB9AFFF);

  /// Years of chart a label spans, so labels closer than this stack.
  static const _labelClearanceYears = 14;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SavingsHistory? savingsHistory = ref
        .watch(_savingsHistoryProvider(retirement.start.today.startOfDay))
        .asData
        ?.value;
    final List<_DatedSavings> points = [
      for (final savingsOnDay
          in savingsHistory?.inDollarsOf(
                retirement.start.today,
                inflationPercent: retirement.assumptions.inflationPercent,
              ) ??
              [_savingsToday()])
        _DatedSavings(date: savingsOnDay.day, savings: savingsOnDay),
      for (final year in retirement.years)
        _DatedSavings(date: _dateOfYear(year.year), savings: year),
    ];
    final lines = _lines();
    final SavingsOnDay today = _savingsToday();
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          ELayout.vSpace.md,
          SizedBox(height: _chartHeight, child: _chart(lines, points)),
          ELayout.vSpace.md,
          EChartLegend(
            entries: lines.mapL((line) => _legendEntry(line, today)),
          ),
          ELayout.vSpace.xs,
          EBulletList(
            bullets: [
              'Actual through today, projected after.',
              if (!retirement.canRetire)
                'Savings run out at every retirement age.',
              'Legend values are today’s.',
            ],
          ),
        ],
      ),
    );
  }

  /// The simulation's starting balances. They open the chart when there is no
  /// history, because the first simulated year ends a year from today and
  /// today would otherwise fall left of the plot.
  SavingsOnDay _savingsToday() => SavingsOnDay(
    day: retirement.start.today,
    taxable: retirement.start.balanceFor(AccountTaxTreatment.taxable),
    traditional: retirement.start.balanceFor(AccountTaxTreatment.traditional),
    roth: retirement.start.balanceFor(AccountTaxTreatment.roth),
    college: retirement.start.balanceFor(AccountTaxTreatment.college),
    homeEquity: retirement.start.homeValue - retirement.start.mortgageBalance,
  );

  List<_RetirementLine> _lines() => [
    _RetirementLine(
      id: 'liquid',
      label: 'Liquid total',
      color: _liquidTotalColor,
      valueOf: (savings) => savings.liquid,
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
        valueOf: (savings) => switch (treatment) {
          AccountTaxTreatment.taxable => savings.taxable,
          AccountTaxTreatment.traditional => savings.traditional,
          AccountTaxTreatment.college => savings.college,
          _ => savings.roth,
        },
      ),
    _RetirementLine(
      id: 'home',
      label: 'Home equity',
      color: OwnedAssetKind.home.lineColor,
      valueOf: (savings) => savings.homeEquity,
      dash: EChartStrokeDash.dotted,
    ),
  ];

  Widget _chart(List<_RetirementLine> lines, List<_DatedSavings> points) {
    final double peakMillions =
        points
            .map(
              (point) => lines
                  .map((line) => line.valueOf(point.savings))
                  .reduce(math.max),
            )
            .reduce(math.max) /
        1e6;
    return EChart<int>(
      start: points.first.date,
      end: points.last.date,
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
                value: math.max(0, line.valueOf(point.savings)) / 1e6,
                id: point.date.millisecondsSinceEpoch,
              ),
          ],
        ),
      ),
      annotations: _yearMarkers(),
    );
  }

  /// Today and the retirement age, each labeled at the top. The planned age
  /// is the earliest one that lasts, so one marker stands for both. A label
  /// that would run into an earlier one drops a row.
  List<_YearMarker> _yearMarkers() {
    final markers = <(String, DateTime, Color)>[
      ('Today', retirement.start.today, _todayColor),
      if (retirement.canRetire)
        (
          'Retirement',
          _dateAtAge(retirement.assumptions.retirementAge),
          _retirementColor,
        ),
    ];
    final labelRows = <DateTime, int>{};
    return [
      for (final (label, date, color) in markers)
        _YearMarker(
          label: label,
          date: date,
          color: color,
          labelRow: _freeLabelRow(date, labelRows),
        ),
    ];
  }

  /// The first row whose labels so far are all at least
  /// [_labelClearanceYears] from [date]; claims it.
  int _freeLabelRow(DateTime date, Map<DateTime, int> rowByDate) {
    var row = 0;
    while (rowByDate.entries.any(
      (claimed) =>
          claimed.value == row &&
          (claimed.key.year - date.year).abs() < _labelClearanceYears,
    )) {
      row++;
    }
    rowByDate[date] = row;
    return row;
  }

  /// Each simulated year is one year-long step from today.
  DateTime _dateOfYear(int year) =>
      DateTime(year, retirement.start.today.month, retirement.start.today.day);

  DateTime _dateAtAge(int age) =>
      _dateOfYear(retirement.assumptions.birthDate!.year + age);

  EChartLegendEntry _legendEntry(_RetirementLine line, SavingsOnDay today) =>
      EChartLegendEntry(
        swatch: Container(width: 10, height: 10, color: line.color),
        label: line.label,
        labelStyle: EText.caption.copyWith(
          color: Color.lerp(line.color, EColors.textPrimary, 0.4),
        ),
        valueStyle: EText.caption.semibold.copyWith(
          color: Color.lerp(line.color, EColors.textPrimary, 0.65),
        ),
        value: formatCentsWholeDollars((line.valueOf(today) * 100).round()),
      );
}

class const _RetirementLine({
  required final String id,
  required final String label,
  required final Color color,
  required final double Function(SavingsBalances savings) valueOf,
  final EChartStrokeDash dash = EChartStrokeDash.solid,
});

class const _DatedSavings({
  required final DateTime date,
  required final SavingsBalances savings,
});

/// A vertical rule at today or a retirement year, named in small thin type
/// at the top, on [labelRow] when another label is close.
class _YearMarker({
  required final String label,
  required final DateTime date,
  required final Color color,
  required final int labelRow,
}) extends EChartAnnotation {
  static const _labelGap = 4.0;

  @override
  void paint(Canvas canvas, EChartPlot plot) {
    final x = plot.xForDate(date);
    canvas.drawLine(
      Offset(x, plot.top),
      Offset(x, plot.bottom),
      Paint()
        ..color = color
        ..strokeWidth = 1.5,
    );
    final labelPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: EText.label.small
            .copyWith(
              color: color,
              fontSize: ELayout.typeSize(10),
              fontWeight: FontWeight.w300,
            )
            .inChartFont,
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Right of the rule, or left of it where that would run off the plot.
    final fitsRight = x + _labelGap + labelPainter.width <= plot.right;
    labelPainter.paint(
      canvas,
      Offset(
        fitsRight ? x + _labelGap : x - _labelGap - labelPainter.width,
        plot.top + labelRow * labelPainter.height,
      ),
    );
  }
}
