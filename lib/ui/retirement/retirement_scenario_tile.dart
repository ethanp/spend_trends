import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/retirement_scenario.dart';

/// One saved scenario: its FIRE age in bold beside its note. Activating the
/// tile recalls the scenario; the trailing button deletes it.
class const RetirementScenarioTile({
  super.key,
  required final RetirementScenario scenario,
  required final VoidCallback onRecalled,
  required final VoidCallback onDeleted,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onRecalled,
      borderRadius: ELayout.borderRadiusSm,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ELayout.spaceSm,
          vertical: ELayout.spaceXs,
        ),
        child: Row(
          spacing: ELayout.spaceMd,
          children: [
            SizedBox(
              width: 44,
              child: Text(
                scenario.fireAge?.toString() ?? '--',
                style: EText.section.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              child: Text(
                scenario.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: EText.body.small.copyWith(color: EColors.textSecondary),
              ),
            ),
            IconButton(
              tooltip: 'Delete scenario',
              visualDensity: VisualDensity.compact,
              iconSize: 14,
              onPressed: onDeleted,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}
