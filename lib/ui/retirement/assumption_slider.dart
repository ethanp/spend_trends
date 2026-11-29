import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

import 'assumption_benchmark_cards.dart';
import 'retirement_slider.dart';
import 'retirement_value_stepper.dart';

/// One assumption as a slider: its range and step, and how a value reads.
class const AssumptionSlider({
  required final String label,
  required final AssumptionSweepRange range,
  required final String Function(double value) caption,
  final AssumptionBenchmarks? benchmarks,

  /// For an override: the actual figure over the last 365 days, used
  /// while the override is unset.
  final double? actualValue,
}) {
  String get _assumptionKey => range.assumptionKey;

  bool get _reverseAxis => benchmarks?.lowerIsWorse ?? false;

  /// Label, slider, and value. Under the slider, a line traces the result
  /// (the headline's) across the slider's whole range, with a dot where the
  /// slider sits. Dragging re-runs the retirement as you go; letting go
  /// saves.
  ELabeledControlRow rowFor(
    Retirement retirement,
    RetirementAssumptionDrafts drafts,
  ) {
    final num? setValue = _setValueIn(retirement);
    final num? defaultValue = _defaultValue;
    final double? baselineValue = defaultValue?.toDouble() ?? actualValue;
    final double currentValue =
        setValue?.toDouble() ?? actualValue ?? range.min;
    final bool canReset = baselineValue != null && setValue != defaultValue;
    void save(double value) => drafts.release(_assumptionKey, _stored(value));
    return ELabeledControlRow.slider(
      label: label,
      caption: actualValue != null && setValue == null
          ? const Text('last 365 days')
          : null,
      valueControl: _valueControls(
        currentValue,
        onAdjusted: save,
        onReset: canReset
            ? () => drafts.release(_assumptionKey, defaultValue)
            : null,
      ),
      slider: RetirementSlider(
        key: ValueKey(_assumptionKey),
        range: range,
        value: currentValue,
        defaultValue: baselineValue,
        reverseAxis: _reverseAxis,
        onDragged: (value) => drafts.drag(_assumptionKey, _stored(value)),
        onReleased: save,
      ),
      below: _sweepAndBenchmarks(retirement, currentValue, baselineValue),
    );
  }

  Widget _valueControls(
    double currentValue, {
    required ValueChanged<double> onAdjusted,
    required VoidCallback? onReset,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: ELayout.spaceXs,
    children: [
      if (onReset != null) _resetButton(onReset),
      RetirementValueStepper(
        label: label.toLowerCase(),
        range: range,
        value: currentValue,
        formatValue: benchmarks?.formatValue ?? caption,
        onAdjusted: onAdjusted,
      ),
    ],
  );

  Widget _resetButton(VoidCallback onReset) => Tooltip(
    message: actualValue == null
        ? 'Reset ${label.toLowerCase()} to default'
        : 'Use actual spending from the last 365 days',
    child: TextButton(
      onPressed: onReset,
      style: TextButton.styleFrom(
        foregroundColor: EColors.accentGlow,
        textStyle: EText.label.small.copyWith(
          fontSize: ELayout.typeSize(10),
          fontWeight: FontWeight.w400,
          height: 1,
          letterSpacing: 0.15,
        ),
        minimumSize: const Size(28, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 1,
        children: [Icon(Icons.restart_alt, size: 17), Text('reset')],
      ),
    ),
  );

  Widget _sweepAndBenchmarks(
    Retirement retirement,
    double currentValue,
    double? baselineValue,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      AssumptionSweepLine(
        range: range,
        shownValue: currentValue.clamp(range.min, range.max),
        reverseAxis: _reverseAxis,
        plannedRetirementAge: retirement.assumptions.retirementAge.toDouble(),
        valueLabel: caption,
      ),
      if (benchmarks case final AssumptionBenchmarks scenarios)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AssumptionSweepLine.trackInset,
            ELayout.spaceXs,
            AssumptionSweepLine.trackInset,
            ELayout.spaceSm,
          ),
          child: AssumptionBenchmarkCards(
            assumptionLabel: label,
            benchmarks: scenarios,
            range: range,
            defaultValue: baselineValue,
            caption: caption,
          ),
        ),
    ],
  );

  /// What the app assumes before you set it (an unset override reads the
  /// actual figure instead).
  num? get _defaultValue =>
      const RetirementAssumptions().toJson()[_assumptionKey] as num?;

  /// Null only for an unset override.
  num? _setValueIn(Retirement retirement) =>
      retirement.assumptions.toJson()[_assumptionKey] as num?;

  Object _stored(double value) => range.step >= 1 ? value.round() : value;
}
