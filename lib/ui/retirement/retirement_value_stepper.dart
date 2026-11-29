import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';

class const RetirementValueStepper({
  required final String label,
  required final AssumptionSweepRange range,
  required final double value,
  required final String Function(double) formatValue,
  required final ValueChanged<double> onAdjusted,
}) extends StatefulWidget {
  @override
  State<RetirementValueStepper> createState() => _RetirementValueStepperState();
}

class _RetirementValueStepperState() extends State<RetirementValueStepper> {
  double? _lastTapValue;

  @override
  void didUpdateWidget(RetirementValueStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value || oldWidget.range != widget.range) {
      _lastTapValue = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ESurface(
      kind: ESurfaceKind.inset,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepButton(increase: false),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceXs),
            child: Text(
              widget.formatValue(_lastTapValue ?? widget.value),
              style: EText.label.medium.primary.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          _stepButton(increase: true),
        ],
      ),
    );
  }

  Widget _stepButton({required bool increase}) {
    final bool canAdjust =
        widget.range.adjacentValue(
          _lastTapValue ?? widget.value,
          increase: increase,
        ) !=
        null;
    return IconButton(
      icon: Icon(increase ? Icons.add : Icons.remove, size: 16),
      tooltip: '${increase ? 'Increase' : 'Decrease'} ${widget.label}',
      style: IconButton.styleFrom(
        fixedSize: const Size(36, 32),
        minimumSize: const Size(36, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: EColors.textSecondary,
        disabledForegroundColor: EColors.textMuted.withValues(alpha: 0.4),
      ),
      onPressed: canAdjust ? () => _adjust(increase: increase) : null,
    );
  }

  void _adjust({required bool increase}) {
    final double? next = widget.range.adjacentValue(
      _lastTapValue ?? widget.value,
      increase: increase,
    );
    if (next == null) return;
    setState(() => _lastTapValue = next);
    widget.onAdjusted(next);
  }
}
