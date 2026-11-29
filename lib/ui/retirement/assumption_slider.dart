import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

/// One assumption as a slider: its range and step, and how a value reads.
class const AssumptionSlider({
  required final String label,
  required final AssumptionSweepRange range,
  required final String Function(double value) caption,

  /// For an override: the actual figure over the last 365 days, used
  /// while the override is unset.
  final double? actualValue,
}) {
  String get _assumptionKey => range.assumptionKey;

  /// Label, slider, and value. Under the slider, a line traces the result
  /// (the headline's) across the slider's whole range, with a dot where the
  /// slider sits. Dragging re-runs the retirement as you go; letting go
  /// saves.
  ELabeledControlRow rowFor(Retirement retirement) {
    final bool isRetirementAge = _assumptionKey == 'retirementAge';
    return ELabeledControlRow.slider(
      label: label,
      caption: _captionIn(retirement, isRetirementAge: isRetirementAge),
      slider: _AssumptionSliderControl(
        key: ValueKey(_assumptionKey),
        slider: this,
        shownValue: _shownValueIn(retirement),
        isRetirementAge: isRetirementAge,
      ),
      valueText: isRetirementAge && !retirement.canRetire
          ? 'None lasts'
          : caption(_shownValueIn(retirement)),
      below: AssumptionSweepLine(
        range: range,
        shownValue: _shownValueIn(retirement),
        plannedRetirementAge: retirement.assumptions.retirementAge.toDouble(),
        valueLabel: caption,
      ),
    );
  }

  /// What the app assumes before you set it (an unset override reads the
  /// actual figure instead).
  num? get _defaultValue =>
      const RetirementAssumptions().toJson()[_assumptionKey] as num?;

  /// Under the label: the actual-figure note while an override is unset, a
  /// chip back to the default once it is changed. The retirement age is
  /// worked out from the others, so it says so instead and has no default
  /// to return to; neither does a setting that is off by default (the
  /// assumed move's year). Null when none apply.
  Widget? _captionIn(Retirement retirement, {required bool isRetirementAge}) {
    if (isRetirementAge) {
      return Text(
        retirement.canRetire
            ? 'worked out from the others'
            : 'savings run out at every age',
      );
    }
    final num? setValue = _setValueIn(retirement);
    final bool notesActual = actualValue != null && setValue == null;
    final bool hasDefault = _defaultValue != null || actualValue != null;
    final bool canClear = hasDefault && setValue != _defaultValue;
    if (!notesActual && !canClear) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ELayout.spaceSm,
      children: [
        if (notesActual) const Text('last 365 days'),
        if (canClear)
          _ClearChip(
            assumptionKey: _assumptionKey,
            defaultValue: _defaultValue,
          ),
      ],
    );
  }

  /// Null only for an unset override.
  num? _setValueIn(Retirement retirement) =>
      retirement.assumptions.toJson()[_assumptionKey] as num?;

  double _shownValueIn(Retirement retirement) =>
      (_setValueIn(retirement)?.toDouble() ?? actualValue ?? range.min).clamp(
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
          .read(retirementAssumptionDraftsProvider.notifier)
          .release(assumptionKey, defaultValue),
    );
  }
}

class const _AssumptionSliderControl({
  super.key,
  required final AssumptionSlider slider,
  required final double shownValue,
  required final bool isRetirementAge,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RetirementAssumptionDrafts drafts = ref.read(
      retirementAssumptionDraftsProvider.notifier,
    );
    final AssumptionSweepRange range = slider.range;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(
          overlayRadius: AssumptionSweepLine.trackInset,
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
          onChanged: isRetirementAge
              ? null
              : (value) =>
                    drafts.drag(slider._assumptionKey, slider._stored(value)),
          onChangeEnd: isRetirementAge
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
