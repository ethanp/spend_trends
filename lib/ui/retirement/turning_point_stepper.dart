import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/retirement_turning_point.dart';
import 'package:material_ui/material_ui.dart';

/// What happens at the selected turning point, between arrows to the ones
/// before and after it. With none selected the first arrow press goes to the
/// next one after today, where the legend already is.
class const TurningPointStepper({
  /// Oldest first, starting today.
  required final List<RetirementTurningPoint> turningPoints,
  required final RetirementTurningPoint? selected,
  required final void Function(RetirementTurningPoint turningPoint)
  onTurningPointSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final RetirementTurningPoint? selectedPoint = selected;
    final int position = selectedPoint == null
        ? 0
        : turningPoints.indexOf(selectedPoint);
    return Row(
      spacing: ELayout.spaceMd,
      children: [
        _arrow(Icons.chevron_left, 'Earlier turning point', position - 1),
        // Every caption is laid out, so the tallest sets the height and the
        // chart below stays put as the selection moves.
        Expanded(
          child: IndexedStack(
            index: selectedPoint == null ? 0 : position + 1,
            alignment: Alignment.centerLeft,
            children: [
              _caption('Turning points', 'Drag across the chart'),
              for (final turningPoint in turningPoints)
                _caption(turningPoint.title, turningPoint.whatPaysNext),
            ],
          ),
        ),
        _arrow(Icons.chevron_right, 'Later turning point', position + 1),
      ],
    );
  }

  Widget _caption(String title, String detail) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: EText.body.small.semibold.copyWith(color: EColors.textPrimary),
      ),
      Text(detail, style: EText.caption),
    ],
  );

  Widget _arrow(IconData icon, String tooltip, int target) => IconButton(
    tooltip: tooltip,
    onPressed: target < 0 || target >= turningPoints.length
        ? null
        : () => onTurningPointSelected(turningPoints[target]),
    icon: Icon(icon),
    iconSize: 20,
    color: EColors.textPrimary,
    disabledColor: EColors.textMuted,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: EColors.surfaceRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: ELayout.borderRadiusSm,
        side: BorderSide(color: EColors.borderStrong),
      ),
    ),
  );
}
