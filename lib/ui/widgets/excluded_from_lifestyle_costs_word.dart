import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Muted “left out” beside a rule or transaction left out of lifestyle costs.
class const ExcludedFromLifestyleCostsWord() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Left out of plan and lifestyle cost',
      child: Padding(
        padding: const EdgeInsets.only(left: ELayout.spaceXs),
        child: Text(
          'left out',
          style: EText.caption.copyWith(color: EColors.textMuted),
        ),
      ),
    );
  }
}
