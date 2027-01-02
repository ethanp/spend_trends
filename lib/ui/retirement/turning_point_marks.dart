import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// One turning point as the chart draws it.
class const TurningPointMark({
  required final int age,
  required final DateTime date,
  required final Color color,
  required final bool isSelected,

  /// Named beside the line, inside the plot.
  final String? label,
});

/// Where the selected line crosses one of the chart's lines, in the chart's
/// own value units.
class const TurningPointDot({
  required final Color color,
  required final double value,
});

/// A line through the chart at each turning point, with the age above it:
/// dashed, or solid and dotted where it crosses the balances when selected.
///
/// Ages closer together than their chips are wide spread apart, each joined to
/// its own line, so every one stays readable and reachable.
class TurningPointMarks({
  /// Oldest first.
  required final List<TurningPointMark> marks,
  required final List<TurningPointDot> selectedDots,
}) extends EChartAnnotation {
  /// The top padding the chart needs for the ages.
  static double get heightAbovePlot => _chipHeight + _stemHeight + 2;

  static double get _chipHeight => ELayout.typeSize(20);
  static double get _chipWidth => ELayout.typeSize(28);
  static const _stemHeight = 6.0;
  static const _chipGap = 3.0;
  static const _labelGap = 4.0;
  static const _dashLength = 3.0;
  static const _dashedLineAlpha = 0.7;

  /// The mark whose age is nearest [x]. Ages and not lines decide, because
  /// lines a year apart are too close to touch separately.
  int indexNearest(double x, EChartPlot plot) {
    final List<double> centers = chipCenters(plot);
    var nearest = 0;
    for (var index = 1; index < centers.length; index++) {
      if ((centers[index] - x).abs() < (centers[nearest] - x).abs()) {
        nearest = index;
      }
    }
    return nearest;
  }

  /// Each chip as near its line as the others and the plot's sides allow.
  ///
  /// Measured less the room the chips before it take, positions only have to
  /// not decrease. Neighbors that would are given their shared average, which
  /// moves each group the least.
  List<double> chipCenters(EChartPlot plot) {
    final double spacing = _chipWidth + _chipGap;
    final groups = <_ChipGroup>[];
    for (final (index, mark) in marks.indexed) {
      var group = _ChipGroup(
        offset: plot.xForDate(mark.date) - index * spacing,
        count: 1,
      );
      while (groups.isNotEmpty && groups.last.offset > group.offset) {
        group = groups.removeLast().mergedWith(group);
      }
      groups.add(group);
    }
    final double lastOffset = math.max(
      plot.left,
      plot.right - (marks.length - 1) * spacing,
    );
    final List<double> offsets = [
      for (final group in groups)
        for (var member = 0; member < group.count; member++)
          group.offset.clamp(plot.left, lastOffset),
    ];
    return [
      for (final (index, offset) in offsets.indexed) offset + index * spacing,
    ];
  }

  @override
  void paint(Canvas canvas, EChartPlot plot) {
    final List<double> centers = chipCenters(plot);
    _paintLabels(canvas, plot);
    // The selected line goes over the others where they meet.
    for (final paintsSelected in [false, true]) {
      for (final (index, mark) in marks.indexed) {
        if (mark.isSelected != paintsSelected) continue;
        _paintLine(canvas, plot, mark, chipCenter: centers[index]);
        _paintAge(canvas, plot, mark, chipCenter: centers[index]);
      }
    }
  }

  void _paintLine(
    Canvas canvas,
    EChartPlot plot,
    TurningPointMark mark, {
    required double chipCenter,
  }) {
    final double x = plot.xForDate(mark.date);
    final linePaint = Paint()
      ..color = mark.isSelected
          ? EColors.textPrimary
          : mark.color.withValues(alpha: _dashedLineAlpha)
      ..strokeWidth = mark.isSelected ? 1.5 : 1;
    canvas.drawLine(
      Offset(chipCenter, plot.top - _stemHeight),
      Offset(x, plot.top),
      linePaint,
    );
    if (!mark.isSelected) {
      for (var y = plot.top; y < plot.bottom; y += _dashLength * 2) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, math.min(y + _dashLength, plot.bottom)),
          linePaint,
        );
      }
      return;
    }
    canvas.drawLine(Offset(x, plot.top), Offset(x, plot.bottom), linePaint);
    // Reversed, so the total, which comes first, is on top.
    for (final dot in selectedDots.reversed) {
      final center = Offset(x, plot.yForValue(dot.value));
      canvas.drawCircle(center, 4.5, Paint()..color = EColors.surface);
      canvas.drawCircle(center, 3.2, Paint()..color = dot.color);
    }
  }

  void _paintAge(
    Canvas canvas,
    EChartPlot plot,
    TurningPointMark mark, {
    required double chipCenter,
  }) {
    final center = Offset(chipCenter, plot.top - _stemHeight - _chipHeight / 2);
    final chip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: _chipWidth, height: _chipHeight),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      chip,
      mark.isSelected
          ? (Paint()..color = EColors.textPrimary)
          : (Paint()
              ..color = mark.color
              ..style = PaintingStyle.stroke),
    );
    final TextPainter age = _text(
      '${mark.age}',
      color: mark.isSelected ? EColors.background : mark.color,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    age.paint(canvas, center - Offset(age.width / 2, age.height / 2));
  }

  /// A label that would run into an earlier one drops a row.
  void _paintLabels(Canvas canvas, EChartPlot plot) {
    final rowEnds = <double>[];
    for (final mark in marks) {
      final String? label = mark.label;
      if (label == null) continue;
      final TextPainter name = _text(
        label,
        color: mark.color,
        fontSize: 10,
        fontWeight: FontWeight.w300,
      );
      final double x = plot.xForDate(mark.date);
      // Right of the line, or left of it where that would run off the plot.
      final double left = x + _labelGap + name.width <= plot.right
          ? x + _labelGap
          : x - _labelGap - name.width;
      var row = rowEnds.indexWhere((rowEnd) => rowEnd + _labelGap <= left);
      if (row < 0) {
        row = rowEnds.length;
        rowEnds.add(0);
      }
      rowEnds[row] = left + name.width;
      name.paint(canvas, Offset(left, plot.top + row * name.height));
    }
  }

  TextPainter _text(
    String text, {
    required Color color,
    required double fontSize,
    required FontWeight fontWeight,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: EText.label.small
          .copyWith(
            color: color,
            fontSize: ELayout.typeSize(fontSize),
            fontWeight: fontWeight,
          )
          .inChartFont,
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

/// Neighboring chips that share one offset.
class const _ChipGroup({
  required final double offset,
  required final int count,
}) {
  _ChipGroup mergedWith(_ChipGroup next) => _ChipGroup(
    offset: (offset * count + next.offset * next.count) / (count + next.count),
    count: count + next.count,
  );
}
