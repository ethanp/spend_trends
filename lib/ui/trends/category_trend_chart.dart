import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/trends/category_trend_point.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/domain/trends/trend_spend_rate.dart';
import 'package:finances/ui/trends/category_trend_inspect_overlay.dart';
import 'package:finances/ui/trends/category_trend_painter.dart';
import 'package:finances/ui/trends/category_trend_plot.dart';
import 'package:finances/ui/trends/category_trend_series.dart';
import 'package:finances/ui/trends/category_trend_series_legend.dart';
import 'package:finances/ui/trends/trend_chart_catalog.dart';
import 'package:finances/ui/trends/trend_point_contributors.dart';
import 'package:finances/ui/trends/trend_point_contributors_sheet.dart';
import 'package:finances/ui/widgets/help_tooltip.dart';

import 'trends_providers.dart';

/// Labeled amount shown under a Trends chart title.
class const ChartHeadlineFigure({
  required final String label,
  required final int cents,
});

/// One SimCity-style multi-line chart with a color legend.
class const CategoryTrendChart({
  super.key,
  required final String title,
  required final List<CategoryTrendSeries> seriesList,
  required final List<BankTransaction> transactions,
  required final List<SpendCategory> categories,
  final List<Account> accounts = const [],
  final List<LifeEvent> lifeEvents = const [],
  final String? subtitle =
      'Annual pace · tap a line for top contributors · hover to inspect · '
      'tap legend to show/hide · double-tap to solo',
  final String? titleHelp,
  final ValueChanged<LifeEvent>? onLifeEventSelected,
  final List<DateTimeRange> comparisonRanges = const [],
  final bool showLegend = true,
  final bool useSharedVisibleRange = true,
  final Set<String> initiallyHiddenSeriesIds = const {},
  final TrendValueKind valueKind = TrendValueKind.pace,

  /// Tap-to-open top contributors (disabled for level charts like net worth).
  final bool enableContributors = true,

  /// Optional labeled amounts under the title (e.g. current + smoothed NW).
  final List<ChartHeadlineFigure> headlineFigures = const [],

  /// Shown between the plot and the legend; drives every Trends chart's window.
  final Widget? rangeScrubber,

  /// Height on wide screens; phone-width charts scale down with their width.
  final double maxChartHeight = 560,

  /// While the series still compute, the card keeps its full height so the
  /// lines land in place instead of pushing the page down.
  final bool seriesStillComputing = false,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<CategoryTrendChart> createState() => _CategoryTrendChartState();
}

class _CategoryTrendChartState() extends ConsumerState<CategoryTrendChart> {
  static final _headlineAmountStyle = EText.section.copyWith(fontSize: 22);

  /// Keeps a phone-width plot (overlay lanes included) inside one screen.
  static const _narrowHeightPerWidth = 1.05;

  late final Set<String> _hiddenSeriesIds = {
    ...widget.initiallyHiddenSeriesIds,
  };
  late List<CategoryTrendSeries> _visibleSeries = _filterVisibleSeries();
  final ValueNotifier<CategoryTrendInspect?> _inspect = ValueNotifier(null);

  @override
  void didUpdateWidget(CategoryTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seriesList != widget.seriesList) {
      _visibleSeries = _filterVisibleSeries();
    }
  }

  @override
  void dispose() {
    _inspect.dispose();
    super.dispose();
  }

  List<CategoryTrendSeries> _filterVisibleSeries() => [
    for (final series in widget.seriesList)
      if (!_hiddenSeriesIds.contains(series.id)) series,
  ];

  @override
  Widget build(BuildContext context) {
    final TrendSpendRate spendRate = widget.useSharedVisibleRange
        ? ref.watch(trendSpendRateProvider)
        : TrendSpendRate.perYear;
    final EChartVisibleRange? visibleRange = widget.useSharedVisibleRange
        ? ref.watch(trendVisibleRangeProvider)
        : null;
    return Container(
      padding: const EdgeInsets.all(ELayout.spaceMd),
      decoration: BoxDecoration(
        color: EColors.backgroundLift,
        borderRadius: ELayout.borderRadiusMd,
        border: Border.all(color: EColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _selectableHeading(),
          ELayout.vSpace.md,
          _chartArea(spendRate, visibleRange),
          if (widget.rangeScrubber != null) ...[
            ELayout.vSpace.sm,
            widget.rangeScrubber!,
          ],
          if (widget.showLegend || widget.seriesList.isNotEmpty)
            ELayout.vSpace.md,
          if (widget.showLegend)
            ValueListenableBuilder<CategoryTrendInspect?>(
              valueListenable: _inspect,
              builder: (context, inspect, _) => CategoryTrendSeriesLegend(
                seriesList: widget.seriesList,
                hiddenSeriesIds: _hiddenSeriesIds,
                spendRate: spendRate,
                valueKind: widget.valueKind,
                inspectDate: inspect?.date,
                onSeriesToggled: _toggleSeries,
                onSeriesSoloed: _soloSeries,
              ),
            ),
          if (!widget.showLegend) _inspectedValue(spendRate),
        ],
      ),
    );
  }

  /// The heading's text can be selected and copied. The plot stays outside,
  /// so dragging on it is never taken as a text selection.
  Widget _selectableHeading() => ESelectableLines(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(child: Text(widget.title, style: EText.cardTitle)),
            if (widget.titleHelp != null) ...[
              ELayout.hSpace.xs,
              HelpTooltip(message: widget.titleHelp!),
            ],
          ],
        ),
        if (widget.headlineFigures.isNotEmpty) ...[
          ELayout.vSpace.sm,
          _headlineFigures(widget.headlineFigures),
        ],
        if (widget.subtitle != null) ...[
          ELayout.vSpace.xs,
          Text(widget.subtitle!, style: EText.caption),
        ],
      ],
    ),
  );

  /// The key to the lines, with each one's value on the inspected day.
  Widget _inspectedValue(
    TrendSpendRate spendRate,
  ) => ValueListenableBuilder<CategoryTrendInspect?>(
    valueListenable: _inspect,
    builder: (context, inspect, _) => Wrap(
      spacing: ELayout.spaceMd,
      runSpacing: ELayout.spaceXs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final series in _visibleSeries)
          _seriesValue(series, inspect?.date, spendRate),
        if (inspect != null)
          Text(inspect.date.monthDayCaption, style: EText.caption.inChartFont)
        else if (widget.enableContributors)
          Text('Tap a line to inspect its contributors', style: EText.caption),
      ],
    ),
  );

  Widget _seriesValue(
    CategoryTrendSeries series,
    DateTime? inspectDate,
    TrendSpendRate spendRate,
  ) {
    final CategoryTrendPoint? point = inspectDate == null
        ? null
        : series.nearestPoint(inspectDate);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceXs,
      children: [
        Container(width: 10, height: 10, color: series.lineColor),
        Text(
          point == null
              ? series.name
              : '${series.name} ${formatCentsWholeDollars((point.smoothedCents / spendRate.annualDivisor).round())}',
          style: EText.caption.inChartFont,
        ),
      ],
    );
  }

  Widget _headlineFigures(List<ChartHeadlineFigure> figures) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (
          var figureIndex = 0;
          figureIndex < figures.length;
          figureIndex++
        ) ...[
          if (figureIndex > 0) ELayout.hSpace.xl,
          Expanded(child: _headlineFigure(figures[figureIndex])),
        ],
      ],
    );
  }

  Widget _headlineFigure(ChartHeadlineFigure figure) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(figure.label, style: EText.caption),
        ELayout.vSpace.xs,
        Text(
          formatCentsWholeDollars(figure.cents),
          style: figure.cents < 0
              ? _headlineAmountStyle.copyWith(color: EColors.danger)
              : _headlineAmountStyle,
        ),
      ],
    );
  }

  Widget _chartArea(
    TrendSpendRate spendRate,
    EChartVisibleRange? visibleRange,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final plotSize = Size(
          constraints.maxWidth,
          math.min(
            widget.maxChartHeight,
            constraints.maxWidth * _narrowHeightPerWidth,
          ),
        );
        return SizedBox.fromSize(
          size: plotSize,
          child: _plotOrPlaceholder(plotSize, spendRate, visibleRange),
        );
      },
    );
  }

  Widget _plotOrPlaceholder(
    Size plotSize,
    TrendSpendRate spendRate,
    EChartVisibleRange? visibleRange,
  ) {
    if (!_visibleSeries.any((series) => series.canPlot)) {
      return Center(
        child: Text(
          widget.seriesStillComputing ? 'Computing…' : 'Need more history',
          style: EText.caption,
        ),
      );
    }
    final plot = CategoryTrendPlot.from(
      size: plotSize,
      seriesList: _visibleSeries,
      visibleRange: visibleRange,
      lifeEvents: widget.lifeEvents,
    );
    if (plot.drawableSeries.isEmpty) {
      return Center(
        child: Text('No history in this range', style: EText.caption),
      );
    }
    return _inspectablePlot(
      plot,
      plotSize: plotSize,
      spendRate: spendRate,
      visibleRange: visibleRange,
    );
  }

  /// Hover draws the inspect hairline; tap opens top contributors.
  Widget _inspectablePlot(
    CategoryTrendPlot plot, {
    required Size plotSize,
    required TrendSpendRate spendRate,
    required EChartVisibleRange? visibleRange,
  }) {
    return MouseRegion(
      onHover: (event) {
        _inspect.value = CategoryTrendInspect(
          date: plot.dateForX(event.localPosition.dx),
        );
      },
      onExit: (_) => _inspect.value = null,
      child: GestureDetector(
        onTapUp: widget.enableContributors || widget.onLifeEventSelected != null
            ? (details) => _inspectAt(details.localPosition, plot)
            : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                isComplex: true,
                willChange: false,
                size: plotSize,
                painter: CategoryTrendPainter(
                  seriesList: _visibleSeries,
                  visibleRange: visibleRange,
                  lifeEvents: widget.lifeEvents,
                  comparisonRanges: widget.comparisonRanges,
                  spendRate: spendRate,
                  valueKind: widget.valueKind,
                ),
              ),
            ),
            ValueListenableBuilder<CategoryTrendInspect?>(
              valueListenable: _inspect,
              builder: (context, inspect, _) => CustomPaint(
                willChange: inspect != null,
                size: plotSize,
                painter: CategoryTrendInspectPainter(
                  plot: plot,
                  inspect: inspect,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSeries(String seriesId) {
    setState(() {
      if (_hiddenSeriesIds.contains(seriesId)) {
        _hiddenSeriesIds.remove(seriesId);
      } else {
        _hiddenSeriesIds.add(seriesId);
      }
      _visibleSeries = _filterVisibleSeries();
    });
  }

  /// Hide every series except [seriesId]. Double-tap again to restore defaults.
  void _soloSeries(String seriesId) {
    setState(() {
      if (_isSoloed(seriesId)) {
        _hiddenSeriesIds
          ..clear()
          ..addAll(widget.initiallyHiddenSeriesIds);
      } else {
        _hiddenSeriesIds
          ..clear()
          ..addAll(
            widget.seriesList
                .where((series) => series.id != seriesId)
                .map((series) => series.id),
          );
      }
      _visibleSeries = _filterVisibleSeries();
    });
  }

  bool _isSoloed(String seriesId) {
    for (final series in widget.seriesList) {
      final isHidden = _hiddenSeriesIds.contains(series.id);
      if (series.id == seriesId) {
        if (isHidden) return false;
      } else if (!isHidden) {
        return false;
      }
    }
    return true;
  }

  void _inspectAt(Offset position, CategoryTrendPlot plot) {
    if (widget.onLifeEventSelected case final onLifeEventSelected?) {
      for (final lane in plot.overlayLanes) {
        final LifeEvent? event = lane.eventAt(position);
        if (event == null) continue;
        onLifeEventSelected(event);
        return;
      }
    }
    if (!widget.enableContributors) return;
    final tapDate = plot.dateForX(position.dx);
    final series = _nearestVisibleSeries(position, plot, tapDate);
    if (series == null) return;

    final contributors = TrendPointContributors.topForSeries(
      series: series,
      tapDate: tapDate,
      transactions: widget.transactions,
      categories: widget.categories,
      accounts: widget.accounts,
      signedCentsByTransaction: series.contributorCents,
    );
    if (contributors.isEmpty) return;

    final tapPoint = series.nearestPoint(tapDate);
    if (tapPoint == null) return;

    TrendPointContributorsSheet.show(
      context,
      seriesName: series.name,
      tapDate: tapDate,
      contributors: contributors,
      linePaceCents: tapPoint.smoothedCents.round(),
    );
  }

  CategoryTrendSeries? _nearestVisibleSeries(
    Offset position,
    CategoryTrendPlot plot,
    DateTime tapDate,
  ) {
    if (position.dy < plot.chart.top || position.dy > plot.chart.bottom) {
      return null;
    }

    CategoryTrendSeries? nearestSeries;
    var nearestDistance = double.infinity;
    for (final series in plot.drawableSeries) {
      if (series.guide ||
          series.id == TrendChartCatalog.housingAffordabilitySeriesId ||
          series.id == TrendChartCatalog.fireSavingsGuideSeriesId) {
        continue;
      }
      final point = series.nearestPoint(tapDate);
      if (point == null) continue;
      final seriesY = plot.scale.yForCents(point.smoothedCents, plot.chart);
      final distance = (seriesY - position.dy).abs();
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestSeries = series;
      }
    }
    return nearestSeries;
  }
}
