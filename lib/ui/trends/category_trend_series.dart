import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/trends/category_trend_point.dart';
import 'package:finances/ui/trends/trend_chart_catalog.dart';

class const CategoryTrendSeries({
  /// Category id, or `'__all__'` for total spend.
  required final String id,
  required final String name,
  required final Color lineColor,
  required final List<CategoryTrendPoint> points,

  /// Total-spend overlay uses a dotted stroke so it reads apart from categories.
  final bool dotted = false,

  /// Thin long-dash reference line (e.g. affordability threshold).
  final bool guide = false,

  /// The line is dashed from here on, where new data can still move it.
  final DateTime? provisionalFrom,

  /// Fill under the line; opacity encodes each point's percentile in the series.
  final bool percentileAreaFill = false,

  /// What each transaction adds to this line, by id, when the line's id does
  /// not already say which transactions make it up.
  final Map<String, int>? contributorCents,

  /// Optional legend section header (e.g. bank institution for net worth).
  final String? legendGroup,
  final String? legendCaption,
}) {
  double get latestSmoothedCents =>
      points.isEmpty ? 0 : points.last.smoothedCents;

  double get latestRollingCents =>
      points.isEmpty ? 0 : points.last.rollingCents;

  static const minMeaningfulCents = 100.0;

  /// Enough magnitude to show in Trends (smoothed or rolling).
  bool get hasMeaningfulTrend {
    for (final point in points) {
      if (point.smoothedCents.abs() >= minMeaningfulCents ||
          point.rollingCents.abs() >= minMeaningfulCents) {
        return true;
      }
    }
    return false;
  }

  bool get isAllSpend => id == TrendChartCatalog.allSpendSeriesId;

  bool get isMetaLegend =>
      isAllSpend ||
      id == TrendChartCatalog.netWorthSeriesId ||
      id == TrendChartCatalog.assetSalesSeriesId ||
      id == TrendChartCatalog.housingAffordabilitySeriesId ||
      id == TrendChartCatalog.uncategorizedSeriesId;

  bool get canPlot => points.length >= 2;

  bool hasPointsBetween(DateTime start, DateTime end) =>
      points.isNotEmpty &&
      !points.first.date.isAfter(end) &&
      !points.last.date.isBefore(start);

  /// Peak of the plotted line from [start] to [end], edges interpolated.
  double highestSmoothedCentsBetween(DateTime start, DateTime end) {
    var highest = math.max(smoothedCentsAt(start), smoothedCentsAt(end));
    for (final point in points) {
      if (point.date.isBefore(start) || point.date.isAfter(end)) continue;
      highest = math.max(highest, point.smoothedCents);
    }
    return highest;
  }

  /// Linear interpolation of [smoothedCents] at [sampleDate].
  double smoothedCentsAt(DateTime sampleDate) {
    if (points.isEmpty) return 0;
    final firstPoint = points.first;
    final lastPoint = points.last;
    if (sampleDate.isBefore(firstPoint.date)) return firstPoint.smoothedCents;
    if (sampleDate.isAfter(lastPoint.date)) return lastPoint.smoothedCents;

    final rightIndex = _firstIndexOnOrAfter(sampleDate);
    final rightPoint = points[rightIndex];
    if (rightIndex == 0) return rightPoint.smoothedCents;
    final leftPoint = points[rightIndex - 1];
    final spanSeconds = rightPoint.date
        .difference(leftPoint.date)
        .inSeconds
        .toDouble();
    if (spanSeconds <= 0) return leftPoint.smoothedCents;
    final t = sampleDate.difference(leftPoint.date).inSeconds / spanSeconds;
    return leftPoint.smoothedCents +
        (rightPoint.smoothedCents - leftPoint.smoothedCents) *
            t.clamp(0.0, 1.0);
  }

  CategoryTrendPoint? nearestPoint(DateTime hoverDate) {
    if (points.isEmpty) return null;
    if (points.length == 1) return points.first;

    final rightIndex = _firstIndexOnOrAfter(hoverDate);
    final rightPoint = points[rightIndex];
    if (rightIndex == 0) return rightPoint;
    final leftPoint = points[rightIndex - 1];
    final rightDelta = rightPoint.date.difference(hoverDate).inSeconds.abs();
    final leftDelta = leftPoint.date.difference(hoverDate).inSeconds.abs();
    return leftDelta <= rightDelta ? leftPoint : rightPoint;
  }

  /// First index whose date is >= [sampleDate], or the last index if all are before.
  int _firstIndexOnOrAfter(DateTime sampleDate) {
    var low = 0;
    var high = points.length - 1;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (points[mid].date.isBefore(sampleDate)) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }
}
