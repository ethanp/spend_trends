import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/trend_spend_rate.dart';
import 'package:finances/ui/trends/category_trend_plot.dart';
import 'package:finances/ui/trends/category_trend_series.dart';
import 'package:finances/ui/trends/pace_line_samples.dart';
import 'package:finances/ui/theme/draw/date_range_band.dart';

class CategoryTrendPainter({
  required final List<CategoryTrendSeries> seriesList,
  final EChartVisibleRange? visibleRange,
  final List<LifeEvent> lifeEvents = const [],
  final List<DateTimeRange> comparisonRanges = const [],
  required final TrendSpendRate spendRate,
  required final TrendValueKind valueKind,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (!seriesList.any((series) => series.canPlot)) return;

    _CategoryTrendChartFrame(
      canvas: canvas,
      plot: CategoryTrendPlot.from(
        size: size,
        seriesList: seriesList,
        visibleRange: visibleRange,
        lifeEvents: lifeEvents,
      ),
      comparisonRanges: comparisonRanges,
      spendRate: spendRate,
      valueKind: valueKind,
    ).paint();
  }

  @override
  bool shouldRepaint(covariant CategoryTrendPainter oldDelegate) =>
      seriesList != oldDelegate.seriesList ||
      visibleRange != oldDelegate.visibleRange ||
      lifeEvents != oldDelegate.lifeEvents ||
      comparisonRanges != oldDelegate.comparisonRanges ||
      spendRate != oldDelegate.spendRate ||
      valueKind != oldDelegate.valueKind;
}

/// One chart frame: canvas + date-range layout + value scale.
class _CategoryTrendChartFrame({
  required final Canvas canvas,
  required final CategoryTrendPlot plot,
  required final List<DateTimeRange> comparisonRanges,
  required final TrendSpendRate spendRate,
  required final TrendValueKind valueKind,
}) {
  void paint() {
    _paintComparisonRanges();
    _paintDashedValueTicksAndDateLanes();
    for (final series in plot.drawableSeries) {
      final samples = PaceLineSamples.alongPlot(series: series, plot: plot);
      if (series.percentileAreaFill) {
        samples.paintPercentileRankAsFillOpacity(canvas, plot);
      }
      samples.paintStroke(canvas);
    }
    for (final overlayLane in plot.overlayLanes) {
      overlayLane.paint(canvas, plot.chart);
    }
    _paintValueTickLabels();
  }

  void _paintComparisonRanges() {
    for (final (int index, DateTimeRange range) in comparisonRanges.indexed) {
      final geometry = dateRangeBandGeometry(
        plot: plot.chart,
        rangeStart: range.start,
        rangeEnd: range.end,
        showLeftEdge: true,
        showRightEdge: true,
      );
      if (geometry == null) continue;
      paintDateRangeBand(
        canvas,
        plot: plot.chart,
        geometry: geometry,
        edgePaint: Paint()..color = EColors.textMuted.withValues(alpha: 0.4),
        fillColor: EColors.textMuted,
        fillStyle: index == 0
            ? DateRangeBandFillStyle.hatch
            : DateRangeBandFillStyle.solid,
        fillTop: plot.chart.top,
        fillBottom: plot.chart.bottom,
        edgeTop: plot.chart.top,
        edgeBottom: plot.chart.bottom,
      );
    }
  }

  void _paintDashedValueTicksAndDateLanes() {
    final gridPaint = Paint()
      ..color = EColors.border.withValues(alpha: 0.55)
      ..strokeWidth = 0.75
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final tickPath = Path();
    for (final tickCents in plot.scale.tickCents) {
      if (tickCents <= 0) continue;
      tickPath.addPath(
        PaceLineSamples.dashedHorizontalPath(
          start: Offset(
            plot.chart.left,
            plot.scale.yForCents(tickCents, plot.chart),
          ),
          endX: plot.chart.right,
        ),
        Offset.zero,
      );
    }
    canvas.drawPath(tickPath, gridPaint);
    final chrome = EChartChrome(plot.chart);
    chrome.strokePlotEdges(canvas);
    chrome.paintYearBoundaryGuides(canvas);
    chrome.paintDateTicks(canvas);
  }

  void _paintValueTickLabels() {
    final chrome = EChartChrome(plot.chart);
    final axisStyle = EChartAxis.tickLabel;
    for (final tickCents in plot.scale.tickCents) {
      final label = formatAxisCents(
        valueKind == TrendValueKind.pace
            ? tickCents / spendRate.annualDivisor
            : tickCents,
      );
      final textPainter = TextPainter(
        text: TextSpan(text: label, style: axisStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelY =
          plot.scale.yForCents(tickCents, plot.chart) - textPainter.height / 2;
      chrome.paintCaptionBesideBothEdges(
        canvas,
        textPainter,
        top: labelY.clamp(
          plot.chart.top - 2,
          plot.chart.bottom - textPainter.height,
        ),
      );
    }
  }
}
