import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';

import 'assumption_sweep_line.dart';

class const RetirementSlider({
  super.key,
  required final AssumptionSweepRange range,
  required final double value,
  final double? defaultValue,
  final bool reverseAxis = false,
  required final ValueChanged<double> onDragged,
  required final ValueChanged<double> onReleased,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final int divisions = range.stepCount;
    final double? defaultPosition = _defaultPosition(divisions);
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 2,
        trackShape: defaultPosition == null
            ? null
            : _DefaultMarkedTrack(defaultPosition),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(
          overlayRadius: AssumptionSweepLine.trackInset,
        ),
        tickMarkShape: SliderTickMarkShape.noTickMark,
      ),
      child: SizedBox(
        height: 18,
        child: Directionality(
          textDirection: reverseAxis ? TextDirection.rtl : TextDirection.ltr,
          child: Slider(
            value: range.stepIndexOf(value),
            min: 0,
            max: divisions.toDouble(),
            divisions: divisions > 0 ? divisions : null,
            onChanged: range.min == range.max
                ? null
                : (dragged) => onDragged(range.valueAtStep(dragged.round())),
            onChangeEnd: (released) =>
                onReleased(range.valueAtStep(released.round())),
          ),
        ),
      ),
    );
  }

  double? _defaultPosition(int divisions) {
    final double? baseline = defaultValue;
    if (baseline == null || range.min == range.max) return null;
    final double fraction = range.positionOf(baseline);
    return divisions > 0
        ? (fraction * divisions).round() / divisions
        : fraction;
  }
}

class const _DefaultMarkedTrack(final double defaultPosition)
    extends RoundedRectSliderTrackShape {
  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    super.paint(
      context,
      offset,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      enableAnimation: enableAnimation,
      textDirection: textDirection,
      thumbCenter: thumbCenter,
      secondaryOffset: secondaryOffset,
      isDiscrete: isDiscrete,
      isEnabled: isEnabled,
      additionalActiveTrackHeight: additionalActiveTrackHeight,
    );
    final Rect track = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    // Discrete thumbs sit half a track height inside the rounded ends.
    final double inset = isDiscrete ? track.height / 2 : 0;
    final double fraction = textDirection == TextDirection.rtl
        ? 1 - defaultPosition
        : defaultPosition;
    final Offset nubCenter = Offset(
      track.left + inset + fraction * (track.width - 2 * inset),
      track.center.dy,
    );
    context.canvas
      ..drawCircle(nubCenter, 4.5, Paint()..color = EColors.backgroundLift)
      ..drawCircle(nubCenter, 3.5, Paint()..color = EColors.textMuted);
  }
}
