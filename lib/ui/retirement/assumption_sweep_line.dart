import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';

/// The planned retirement age across a slider's range, under the slider:
/// the effect on the FIRE date of every value it could take, with a dot at
/// the current one, and a tick under each place the age changes (as many as
/// fit) naming the age, and under it the slider value where that happens.
/// Empty for the retirement age's own slider.
///
/// With [labeledValues], the ticks instead sit at those values, each naming
/// the value (a city) with its slider value under it; they stack in rows
/// where names would touch, and tapping one calls [onLabeledValueSelected].
class const AssumptionSweepLine({
  required final AssumptionSweepRange range,
  required final double shownValue,
  required final double plannedRetirementAge,
  final bool reverseAxis = false,

  /// How a slider value reads, as on the slider itself.
  required final String Function(double value) valueLabel,
  final List<LabeledSweepValue> labeledValues = const [],
  final ValueChanged<LabeledSweepValue>? onLabeledValueSelected,
}) extends ConsumerWidget {
  /// Thumb overlay radius of the slider above: its track, and this line
  /// under it, are inset by it.
  static const trackInset = 10.0;
  static const _lineHeight = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (range.min == range.max || range == AssumptionSweepRange.retirementAge) {
      return const SizedBox.shrink();
    }
    final List<SweepPoint> sweepPoints =
        ref.watch(assumptionSweepProvider(range)).value ?? const [];
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: trackInset),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final _LabeledValueLayout labelLayout = _LabeledValueLayout(
            labeledValues: labeledValues,
            width: constraints.maxWidth,
            range: range,
            reverseAxis: reverseAxis,
            textScaler: textScaler,
            valueLabel: valueLabel,
          );
          return SizedBox(
            height:
                _lineHeight +
                _SweepLinePainter.tickLabelHeight(
                  textScaler,
                  laneCount: math.max(1, labelLayout.laneCount),
                ),
            width: double.infinity,
            child: GestureDetector(
              onTapUp: (details) {
                final LabeledSweepValue? tapped = labelLayout.labeledValueAt(
                  details.localPosition,
                  labelsTop: _lineHeight + _SweepLinePainter._tickLength,
                );
                if (tapped != null) onLabeledValueSelected?.call(tapped);
              },
              child: CustomPaint(
                painter: _SweepLinePainter(
                  samples: sweepPoints,
                  range: range,
                  currentValue: shownValue,
                  currentPlannedRetirementAge: plannedRetirementAge,
                  reverseAxis: reverseAxis,
                  textScaler: textScaler,
                  valueLabel: valueLabel,
                  labelLayout: labelLayout,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A slider value worth naming, like a city's share of the usual budget.
class const LabeledSweepValue({
  required final String label,
  required final double value,
});

/// The planned retirement age across the slider's range as a stepped line
/// (higher is a later retirement), and a dot at the slider's current value
/// and the current planned age.
class _SweepLinePainter({
  required final List<SweepPoint> samples,
  required final AssumptionSweepRange range,
  required final double currentValue,
  required final double currentPlannedRetirementAge,
  required final bool reverseAxis,

  required final TextScaler textScaler,
  required final String Function(double value) valueLabel,
  required final _LabeledValueLayout labelLayout,
}) extends CustomPainter {
  static const _tickLength = 3.0;
  static const _minLabelGap = 6.0;
  static const _earlyRetirementAge = 40;
  static const _neutralRetirementAge = 50;
  static const _lateRetirementAge = 65;
  static const _earlyRetirementColor = Color(0xFF73C7BF);
  static const _neutralRetirementColor = Colors.white;
  static const _lateRetirementColor = Color(0xFFFF6B6B);
  static const _assumptionValueLabel = Color(0xFFA6B8D3);
  static const _currentAssumption = Color(0xFFB8B8FF);

  late final List<SweepPoint> points = reverseAxis
      ? samples.reversed.toList(growable: false)
      : samples;

  static TextStyle get _tickLabelStyle => EText.label.small
      .copyWith(
        fontSize: ELayout.typeSize(9.5),
        fontWeight: FontWeight.w400,
        height: 1.15,
        fontFeatures: const [FontFeature.tabularFigures()],
      )
      .inChartFont;

  /// One row of labels: a name and a value, two lines.
  static double laneHeight(TextScaler textScaler) =>
      2 * textScaler.scale(_tickLabelStyle.fontSize!) * 1.2;

  /// Room for a tick and [laneCount] rows of labels at the current text size.
  static double tickLabelHeight(TextScaler textScaler, {int laneCount = 1}) =>
      _tickLength + laneCount * laneHeight(textScaler);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    final lineHeight =
        size.height -
        tickLabelHeight(
          textScaler,
          laneCount: math.max(1, labelLayout.laneCount),
        );
    if (points.isNotEmpty) _paintSweep(canvas, size, lineHeight);
    if (labelLayout.laneCount > 0) {
      _paintLabeledValues(canvas, lineHeight);
    } else if (points.isNotEmpty) {
      _paintTicks(
        canvas,
        size,
        (value) => _fractionFromLeft(value) * size.width,
        lineHeight,
      );
    }
  }

  void _paintSweep(Canvas canvas, Size size, double lineHeight) {
    final plannedAges = points.mapL((point) => point.plannedRetirementAge);
    final lowest = plannedAges.reduce(math.min);
    final highest = plannedAges.reduce(math.max);
    double xOf(double value) => _fractionFromLeft(value) * size.width;
    double yOf(num plannedAge) => highest == lowest
        ? lineHeight / 2
        : lineHeight -
              2 -
              (plannedAge - lowest) / (highest - lowest) * (lineHeight - 4);

    _paintAgeTintedSweep(canvas, size, lineHeight, xOf, yOf);
    final marker = Offset(
      xOf(currentValue),
      yOf(currentPlannedRetirementAge.clamp(lowest, highest)),
    );
    canvas.drawCircle(marker, 4, Paint()..color = EColors.backgroundLift);
    canvas.drawCircle(marker, 2.75, Paint()..color = _currentAssumption);
  }

  void _paintAgeTintedSweep(
    Canvas canvas,
    Size size,
    double lineHeight,
    double Function(double value) xOf,
    double Function(num plannedAge) yOf,
  ) {
    final Path line = _steppedLine(xOf, yOf);
    final Path area = Path.from(line)
      ..lineTo(xOf(points.last.value), lineHeight)
      ..lineTo(xOf(points.first.value), lineHeight)
      ..close();
    final Shader ageColors = _steppedAgeGradient().createShader(
      Offset.zero & size,
    );
    canvas.drawPath(
      area,
      Paint()
        ..shader = ageColors
        ..colorFilter = const ColorFilter.mode(
          Color(0x24FFFFFF),
          BlendMode.dstIn,
        ),
    );
    canvas.drawLine(
      Offset(0, lineHeight),
      Offset(size.width, lineHeight),
      Paint()
        ..shader = ageColors
        ..colorFilter = const ColorFilter.mode(
          Color(0x40FFFFFF),
          BlendMode.dstIn,
        ),
    );
    canvas.drawPath(
      line,
      Paint()
        ..shader = ageColors
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke,
    );
  }

  static Color _retirementAgeColor(int age) {
    if (age <= _earlyRetirementAge) return _earlyRetirementColor;
    if (age >= _lateRetirementAge) return _lateRetirementColor;
    if (age <= _neutralRetirementAge) {
      return Color.lerp(
        _earlyRetirementColor,
        _neutralRetirementColor,
        (age - _earlyRetirementAge) /
            (_neutralRetirementAge - _earlyRetirementAge),
      )!;
    }
    return Color.lerp(
      _neutralRetirementColor,
      _lateRetirementColor,
      (age - _neutralRetirementAge) /
          (_lateRetirementAge - _neutralRetirementAge),
    )!;
  }

  double _fractionFromLeft(double value) =>
      range.fractionFromLeft(value, reverseAxis: reverseAxis);

  LinearGradient _steppedAgeGradient() {
    final colors = <Color>[
      _retirementAgeColor(points.first.plannedRetirementAge),
    ];
    final stops = <double>[0];
    for (var index = 1; index < points.length; index++) {
      final double midpoint =
          (points[index - 1].value + points[index].value) / 2;
      final double stop = _fractionFromLeft(midpoint);
      // The line changes age halfway between samples, so the tint steps there too.
      colors.addAll([
        colors.last,
        _retirementAgeColor(points[index].plannedRetirementAge),
      ]);
      stops.addAll([stop, stop]);
    }
    colors.add(colors.last);
    stops.add(1);
    return LinearGradient(colors: colors, stops: stops);
  }

  static TextPainter labelPainter(
    String text,
    Color color,
    TextScaler textScaler,
  ) => TextPainter(
    text: TextSpan(
      text: text,
      style: _tickLabelStyle.copyWith(color: color),
    ),
    textScaler: textScaler,
    textDirection: TextDirection.ltr,
  )..layout();

  /// The age tint where the sweep is at [value]; muted before it loads.
  Color _ageColorAt(double value) {
    if (points.isEmpty) return EColors.textMuted;
    final SweepPoint nearest = points.reduce(
      (best, challenger) =>
          (challenger.value - value).abs() < (best.value - value).abs()
          ? challenger
          : best,
    );
    return _retirementAgeColor(nearest.plannedRetirementAge);
  }

  /// A tick at each labeled value, tinted by the age there, with its name
  /// and value in the row [_LabeledValueLayout] gave it. A label in a lower
  /// row is joined to its tick by a line unless that would cross a label
  /// above.
  void _paintLabeledValues(Canvas canvas, double lineHeight) {
    final double labelsTop = lineHeight + _tickLength;
    final double laneHeight = _SweepLinePainter.laneHeight(textScaler);
    for (final _PlacedLabel placed in labelLayout.placed) {
      final Color tickColor = _ageColorAt(placed.labeled.value);
      final tickPaint = Paint()
        ..strokeWidth = 1
        ..color = tickColor.withValues(alpha: 0.6);
      final double top = labelsTop + placed.lane * laneHeight;
      canvas.drawLine(
        Offset(placed.centerX, lineHeight),
        Offset(placed.centerX, labelsTop),
        tickPaint,
      );
      if (placed.lane > 0 && !labelLayout.isCoveredAbove(placed)) {
        canvas.drawLine(
          Offset(placed.centerX, labelsTop),
          Offset(placed.centerX, top),
          tickPaint,
        );
      }
      final bool isShown = placed.labeled.value == currentValue;
      final TextPainter namePainter = labelPainter(
        placed.labeled.label,
        isShown ? _currentAssumption : EColors.textPrimary,
        textScaler,
      );
      final TextPainter valuePainter = labelPainter(
        valueLabel(placed.labeled.value),
        _assumptionValueLabel,
        textScaler,
      );
      namePainter.paint(
        canvas,
        Offset(placed.left + (placed.width - namePainter.width) / 2, top),
      );
      valuePainter.paint(
        canvas,
        Offset(
          placed.left + (placed.width - valuePainter.width) / 2,
          top + namePainter.height,
        ),
      );
    }
  }

  /// A tick and the planned age at each place it changes (and where the line
  /// starts), left to right, skipping any whose label would touch the last
  /// one drawn.
  void _paintTicks(
    Canvas canvas,
    Size size,
    double Function(double value) xOf,
    double lineHeight,
  ) {
    final tickPaint = Paint()..strokeWidth = 1;
    var lastLabelRight = double.negativeInfinity;
    for (var index = 0; index < points.length; index++) {
      final SweepPoint point = points[index];
      final SweepPoint? previous = index == 0 ? null : points[index - 1];
      if (point.plannedRetirementAge == previous?.plannedRetirementAge) {
        continue;
      }
      final double sliderValue = previous == null
          ? point.value
          : (previous.value + point.value) / 2;
      final double x = xOf(sliderValue);
      final Color ageColor = _retirementAgeColor(point.plannedRetirementAge);
      final agePainter = labelPainter(
        '${point.plannedRetirementAge}',
        ageColor,
        textScaler,
      );
      final valuePainter = labelPainter(
        valueLabel(sliderValue),
        _assumptionValueLabel,
        textScaler,
      );
      final double labelWidth = math.max(agePainter.width, valuePainter.width);
      final double labelLeft = (x - labelWidth / 2).clamp(
        0,
        math.max(0, size.width - labelWidth),
      );
      if (labelLeft < lastLabelRight + _minLabelGap) continue;
      canvas.drawLine(
        Offset(x, lineHeight),
        Offset(x, lineHeight + _tickLength),
        tickPaint..color = ageColor.withValues(alpha: 0.6),
      );
      final double ageTop = lineHeight + _tickLength;
      agePainter.paint(
        canvas,
        Offset(labelLeft + (labelWidth - agePainter.width) / 2, ageTop),
      );
      valuePainter.paint(
        canvas,
        Offset(
          labelLeft + (labelWidth - valuePainter.width) / 2,
          ageTop + agePainter.height,
        ),
      );
      lastLabelRight = labelLeft + labelWidth;
    }
  }

  /// Each sample holds its planned age until halfway to the next.
  Path _steppedLine(
    double Function(double value) xOf,
    double Function(num plannedAge) yOf,
  ) {
    final path = Path();
    for (var index = 0; index < points.length; index++) {
      final x = xOf(points[index].value);
      final left = index == 0 ? x : (xOf(points[index - 1].value) + x) / 2;
      final right = index == points.length - 1
          ? x
          : (x + xOf(points[index + 1].value)) / 2;
      final y = yOf(points[index].plannedRetirementAge);
      if (index == 0) {
        path.moveTo(left, y);
      } else {
        path.lineTo(left, y);
      }
      path.lineTo(right, y);
    }
    return path;
  }

  @override
  bool shouldRepaint(_SweepLinePainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.currentValue != currentValue ||
      oldDelegate.currentPlannedRetirementAge != currentPlannedRetirementAge ||
      oldDelegate.reverseAxis != reverseAxis ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.range != range ||
      oldDelegate.valueLabel != valueLabel ||
      oldDelegate.labelLayout != labelLayout;
}

extension _SweepRangeFraction on AssumptionSweepRange {
  /// How far along the slider [value] sits, 0 at its left end.
  double fractionFromLeft(double value, {required bool reverseAxis}) {
    final double position = positionOf(value);
    return reverseAxis ? 1 - position : position;
  }
}

/// Where each labeled value's label goes: centered under its value, in the
/// first row where it clears the labels already there.
class _LabeledValueLayout({
  required final List<LabeledSweepValue> labeledValues,
  required final double width,
  required final AssumptionSweepRange range,
  required final bool reverseAxis,
  required final TextScaler textScaler,
  required final String Function(double value) valueLabel,
}) {
  static const _minLabelGap = 6.0;

  late final List<_PlacedLabel> placed = _placeInRows();

  late final int laneCount = placed.fold(
    0,
    (count, label) => math.max(count, label.lane + 1),
  );

  /// The labeled value whose label (with a little slop) holds [position];
  /// [labelsTop] is where the first row starts.
  LabeledSweepValue? labeledValueAt(
    Offset position, {
    required double labelsTop,
  }) {
    final double laneHeight = _SweepLinePainter.laneHeight(textScaler);
    for (final _PlacedLabel label in placed) {
      final Rect labelArea = Rect.fromLTWH(
        label.left,
        labelsTop + label.lane * laneHeight,
        label.width,
        laneHeight,
      ).inflate(3);
      if (labelArea.contains(position)) return label.labeled;
    }
    return null;
  }

  /// Whether a label in a higher row is over [label]'s tick.
  bool isCoveredAbove(_PlacedLabel label) => placed.any(
    (other) =>
        other.lane < label.lane &&
        label.centerX >= other.left - 2 &&
        label.centerX <= other.left + other.width + 2,
  );

  List<_PlacedLabel> _placeInRows() {
    if (width <= 0) return const [];
    final laneRights = <double>[];
    final placedLabels = <_PlacedLabel>[];
    final inOrderFromLeft = labeledValues.toList()
      ..sort(
        (first, second) => range
            .fractionFromLeft(first.value, reverseAxis: reverseAxis)
            .compareTo(
              range.fractionFromLeft(second.value, reverseAxis: reverseAxis),
            ),
      );
    for (final LabeledSweepValue labeled in inOrderFromLeft) {
      final double labelWidth = math.max(
        _SweepLinePainter.labelPainter(
          labeled.label,
          EColors.textPrimary,
          textScaler,
        ).width,
        _SweepLinePainter.labelPainter(
          valueLabel(labeled.value),
          EColors.textPrimary,
          textScaler,
        ).width,
      );
      final double centerX =
          range.fractionFromLeft(labeled.value, reverseAxis: reverseAxis) *
          width;
      final double left = (centerX - labelWidth / 2).clamp(
        0,
        math.max(0, width - labelWidth),
      );
      var lane = laneRights.indexWhere((right) => left >= right + _minLabelGap);
      if (lane == -1) {
        lane = laneRights.length;
        laneRights.add(0);
      }
      laneRights[lane] = left + labelWidth;
      placedLabels.add(
        _PlacedLabel(
          labeled: labeled,
          centerX: centerX,
          left: left,
          width: labelWidth,
          lane: lane,
        ),
      );
    }
    return placedLabels;
  }
}

class const _PlacedLabel({
  required final LabeledSweepValue labeled,
  required final double centerX,
  required final double left,
  required final double width,
  required final int lane,
});
