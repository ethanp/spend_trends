import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

/// The planned retirement age across a slider's range, under the slider:
/// the effect on the FIRE date of every value it could take, with a dot at
/// the current one, and a tick under each place the age changes (as many as
/// fit) naming the age, and under it the slider value where that happens. Empty for the retirement age's own slider.
class const AssumptionSweepLine({
  required final AssumptionSweepRange range,
  required final double shownValue,
  required final double plannedRetirementAge,

  /// How a slider value reads, as on the slider itself.
  required final String Function(double value) valueLabel,
}) extends ConsumerWidget {
  /// Thumb overlay radius of the slider above: its track, and this line
  /// under it, are inset by it.
  static const trackInset = 10.0;
  static const _lineHeight = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SweepPoint>? sweepPoints = ref
        .watch(assumptionSweepProvider(range))
        .value;
    final double tickLabelHeight = range.assumptionKey == 'retirementAge'
        ? 0
        : _SweepLinePainter.tickLabelHeightIn(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: trackInset),
      child: SizedBox(
        height: _lineHeight + tickLabelHeight,
        width: double.infinity,
        child: sweepPoints == null
            ? null
            : CustomPaint(
                painter: _SweepLinePainter(
                  points: sweepPoints,
                  range: range,
                  currentValue: shownValue,
                  currentPlannedRetirementAge: plannedRetirementAge,
                  tickLabelHeight: tickLabelHeight,
                  valueLabel: valueLabel,
                ),
              ),
      ),
    );
  }
}

/// The planned retirement age across the slider's range as a stepped line
/// (higher is a later retirement), and a dot at the slider's current value
/// and the current planned age.
class _SweepLinePainter({
  required final List<SweepPoint> points,
  required final AssumptionSweepRange range,
  required final double currentValue,
  required final double currentPlannedRetirementAge,

  /// Height under the line kept for the tick labels.
  required final double tickLabelHeight,
  required final String Function(double value) valueLabel,
}) extends CustomPainter {
  static const _tickLength = 3.0;
  static const _minLabelGap = 6.0;

  static TextStyle get _tickLabelStyle => EText.label.small.copyWith(
    color: EColors.textMuted,
    fontSize: ELayout.typeSize(9),
    fontWeight: FontWeight.w300,
    height: 1.1,
  );

  /// Room for a tick and its two label lines at the current text size.
  static double tickLabelHeightIn(BuildContext context) =>
      _tickLength +
      2 *
          MediaQuery.textScalerOf(context).scale(_tickLabelStyle.fontSize!) *
          1.2;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final lineHeight = size.height - tickLabelHeight;
    final plannedAges = points.mapL((point) => point.plannedRetirementAge);
    final lowest = plannedAges.reduce(math.min);
    final highest = plannedAges.reduce(math.max);
    double xOf(double value) =>
        (value - range.min) / (range.max - range.min) * size.width;
    double yOf(num plannedAge) => highest == lowest
        ? lineHeight / 2
        : lineHeight - (plannedAge - lowest) / (highest - lowest) * lineHeight;

    canvas.drawPath(
      _steppedLine(xOf, yOf),
      Paint()
        ..color = EColors.textMuted
        ..strokeWidth = 1.25
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(
      Offset(
        xOf(currentValue),
        yOf(currentPlannedRetirementAge.clamp(lowest, highest)),
      ),
      3,
      Paint()..color = EColors.accentGlow,
    );
    if (tickLabelHeight > 0) _paintTicks(canvas, size, xOf, lineHeight);
  }

  TextPainter _labelPainter(String text) => TextPainter(
    text: TextSpan(text: text, style: _tickLabelStyle),
    textDirection: TextDirection.ltr,
  )..layout();

  /// A tick and the planned age at each place it changes (and where the line
  /// starts), left to right, skipping any whose label would touch the last
  /// one drawn.
  void _paintTicks(
    Canvas canvas,
    Size size,
    double Function(double value) xOf,
    double lineHeight,
  ) {
    final tickPaint = Paint()
      ..color = EColors.textMuted
      ..strokeWidth = 1;
    var lastLabelRight = double.negativeInfinity;
    for (var index = 0; index < points.length; index++) {
      final bool isStart = index == 0;
      if (!isStart &&
          points[index].plannedRetirementAge ==
              points[index - 1].plannedRetirementAge) {
        continue;
      }
      final double x = isStart
          ? xOf(points[index].value)
          : (xOf(points[index - 1].value) + xOf(points[index].value)) / 2;
      final double sliderValue = isStart
          ? points[index].value
          : (points[index - 1].value + points[index].value) / 2;
      final agePainter = _labelPainter('${points[index].plannedRetirementAge}');
      final valuePainter = _labelPainter(valueLabel(sliderValue));
      final double labelWidth = math.max(agePainter.width, valuePainter.width);
      final double labelLeft = (x - labelWidth / 2).clamp(
        0,
        math.max(0, size.width - labelWidth),
      );
      if (labelLeft < lastLabelRight + _minLabelGap) continue;
      canvas.drawLine(
        Offset(x, lineHeight),
        Offset(x, lineHeight + _tickLength),
        tickPaint,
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
      oldDelegate.points != points ||
      oldDelegate.currentValue != currentValue ||
      oldDelegate.currentPlannedRetirementAge != currentPlannedRetirementAge ||
      oldDelegate.tickLabelHeight != tickLabelHeight;
}
