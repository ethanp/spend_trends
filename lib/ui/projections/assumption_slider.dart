import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/projection/assumption_sweep.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/ui/projections/projections_providers.dart';
import 'package:spend_trends/use_cases/projection/projection_assumptions_editor.dart';

/// One assumption as a slider: its range and step, and how a value reads.
class const AssumptionSlider({
  required final String label,
  required final AssumptionSweepRange range,
  required final String Function(double value) caption,

  /// For an override: the actual figure over the last 365 days, used
  /// while the override is unset.
  final double? actualValue,
}) {
  /// Thumb overlay radius: the track (and the line under it) is inset by it.
  static const _trackInset = 10.0;

  String get _assumptionKey => range.assumptionKey;

  /// Label, slider, and value. Under the slider, a line traces the result
  /// (the headline's) across the slider's whole range, with a dot where the
  /// slider sits. Dragging re-runs the projection as you go; letting go
  /// saves.
  ELabeledControlRow rowFor(RetirementProjection projection) {
    final bool isResponder = projection.assumptions.responder == _assumptionKey;
    return ELabeledControlRow.slider(
      label: label,
      caption: _captionIn(projection, isResponder: isResponder),
      slider: _AssumptionSliderControl(
        key: ValueKey(_assumptionKey),
        slider: this,
        shownValue: _shownValueIn(projection),
        isResponder: isResponder,
      ),
      valueText: caption(_shownValueIn(projection)),
      below: _AssumptionSweepLine(
        slider: this,
        shownValue: _shownValueIn(projection),
        responderValue:
            (projection.assumptions.toJson()[projection.assumptions.responder]
                    as num)
                .toDouble(),
      ),
    );
  }

  /// What the app assumes before you set it (an unset override reads the
  /// actual figure instead).
  num? get _defaultValue =>
      const ProjectionAssumptions().toJson()[_assumptionKey] as num?;

  /// Under the label: the actual-figure note while an override is unset, a
  /// chip back to the default once it is changed, and whether this slider
  /// responds. A responder's value is worked out, so it has no default to
  /// return to, and neither does a setting that is off by default (the
  /// assumed move's year). Null when none apply.
  Widget? _captionIn(
    RetirementProjection projection, {
    required bool isResponder,
  }) {
    final bool canRespond = AssumptionSweepRange.responderCandidates
        .containsKey(_assumptionKey);
    final num? setValue = _setValueIn(projection);
    final bool notesActual = actualValue != null && setValue == null;
    final bool hasDefault = _defaultValue != null || actualValue != null;
    final bool canClear =
        !isResponder && hasDefault && setValue != _defaultValue;
    if (!canRespond && !notesActual && !canClear) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceSm,
      children: [
        if (notesActual && !isResponder) const Text('last 365 days'),
        if (canClear)
          _ClearChip(
            assumptionKey: _assumptionKey,
            defaultValue: _defaultValue,
          ),
        if (canRespond)
          _ResponderCaption(
            assumptionKey: _assumptionKey,
            isResponder: isResponder,
            responderBefore: projection.assumptions.responder,
            responderBeforeValue: projection.assumptions
                .toJson()[projection.assumptions.responder],
          ),
      ],
    );
  }

  /// Null only for an unset override.
  num? _setValueIn(RetirementProjection projection) =>
      projection.assumptions.toJson()[_assumptionKey] as num?;

  double _shownValueIn(RetirementProjection projection) =>
      (_setValueIn(projection)?.toDouble() ?? actualValue ?? range.min).clamp(
        range.min,
        range.max,
      );

  /// Snapped to the step; whole-number assumptions are stored as ints.
  Object _stored(double value) {
    final double snapped = (value / range.step).round() * range.step;
    if (range.step >= 1) return snapped.round();
    return double.parse(snapped.toStringAsFixed(1));
  }
}

/// Sets the assumption back to its default (an unset override for the
/// actual figure).
class const _ClearChip({
  required final String assumptionKey,
  required final num? defaultValue,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EFilterChip(
      label: 'Clear',
      icon: Icons.close,
      color: EColors.textMuted,
      selected: false,
      compact: true,
      textStyle: EText.label.small,
      onActivated: () => ref
          .read(projectionAssumptionDraftsProvider.notifier)
          .release(assumptionKey, defaultValue),
    );
  }
}

/// A toggle chip, on for the responder; turning it on for another slider
/// makes that slider the responder. The previous responder keeps the value it had
/// found, so the others do not jump.
class const _ResponderCaption({
  required final String assumptionKey,
  required final bool isResponder,
  required final String responderBefore,
  required final Object? responderBeforeValue,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EFilterChip(
      label: 'Respond',
      color: isResponder ? EColors.accentGlow : EColors.textMuted,
      selected: isResponder,
      compact: true,
      textStyle: EText.label.small,
      onActivated: () {
        if (isResponder) return;
        ref.read(projectionAssumptionsEditorProvider).apply({
          'responder': assumptionKey,
          responderBefore: responderBeforeValue,
        });
      },
    );
  }
}

class const _AssumptionSliderControl({
  super.key,
  required final AssumptionSlider slider,
  required final double shownValue,
  required final bool isResponder,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ProjectionAssumptionDrafts drafts = ref.read(
      projectionAssumptionDraftsProvider.notifier,
    );
    final AssumptionSweepRange range = slider.range;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(
          overlayRadius: AssumptionSlider._trackInset,
        ),
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      child: SizedBox(
        height: 18,
        child: Slider(
          value: shownValue,
          min: range.min,
          max: range.max,
          divisions: ((range.max - range.min) / range.step).round(),
          onChanged: isResponder
              ? null
              : (value) =>
                    drafts.drag(slider._assumptionKey, slider._stored(value)),
          onChangeEnd: isResponder
              ? null
              : (value) => drafts.release(
                  slider._assumptionKey,
                  slider._stored(value),
                ),
        ),
      ),
    );
  }
}

class const _AssumptionSweepLine({
  required final AssumptionSlider slider,
  required final double shownValue,
  required final double responderValue,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<SweepPoint>? sweepPoints = ref
        .watch(assumptionSweepProvider(slider.range))
        .value;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AssumptionSlider._trackInset,
      ),
      child: SizedBox(
        height: 16,
        width: double.infinity,
        child: sweepPoints == null
            ? null
            : CustomPaint(
                painter: _SweepLinePainter(
                  points: sweepPoints,
                  range: slider.range,
                  currentValue: shownValue,
                  currentResponderValue: responderValue,
                ),
              ),
      ),
    );
  }
}

/// Where the responder settles across the slider's range as a stepped line
/// (higher is a higher responder value: a later retirement, more spending),
/// and a dot at the slider's current value and the responder's current one.
class _SweepLinePainter({
  required final List<SweepPoint> points,
  required final AssumptionSweepRange range,
  required final double currentValue,
  required final double currentResponderValue,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final responderValues = points.mapL((point) => point.responderValue);
    final lowest = responderValues.reduce(math.min);
    final highest = responderValues.reduce(math.max);
    double xOf(double value) =>
        (value - range.min) / (range.max - range.min) * size.width;
    double yOf(double responderValue) => highest == lowest
        ? size.height / 2
        : size.height -
              (responderValue - lowest) / (highest - lowest) * size.height;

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
        yOf(currentResponderValue.clamp(lowest, highest)),
      ),
      3,
      Paint()..color = EColors.accentGlow,
    );
  }

  /// Each sample holds its responder value until halfway to the next.
  Path _steppedLine(
    double Function(double value) xOf,
    double Function(double responderValue) yOf,
  ) {
    final path = Path();
    for (var index = 0; index < points.length; index++) {
      final x = xOf(points[index].value);
      final left = index == 0 ? x : (xOf(points[index - 1].value) + x) / 2;
      final right = index == points.length - 1
          ? x
          : (x + xOf(points[index + 1].value)) / 2;
      final y = yOf(points[index].responderValue);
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
      oldDelegate.currentResponderValue != currentResponderValue;
}
