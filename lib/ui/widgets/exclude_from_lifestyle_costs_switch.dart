import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Whether a rule excludes what it categorizes from lifestyle costs; those
/// rows keep their category.
class const ExcludeFromLifestyleCostsSwitch({
  required final bool excludes,

  /// Null disables the switch (e.g. while a change is saving).
  required final ValueChanged<bool>? onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Switch(value: excludes, onChanged: onChanged),
        ELayout.hSpace.sm,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Leave out of plan', style: EText.body.medium),
              ELayout.vSpace.xs,
              Text(
                'For costs that are not part of normal life, like a home '
                'overlap or a closing. Rows keep their category but leave '
                'lifestyle cost, Fixed costs, Discretionary and the FIRE '
                'baseline.',
                style: EText.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
