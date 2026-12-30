import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/ui/theme/life_event_lane_color.dart';
import 'package:material_ui/material_ui.dart';

import 'life_event_figures.dart';

/// The recorded facts of the event picked on the timeline, grouped. The note
/// waits behind a button.
class const LifeEventDetailPanel({
  required final LifeEvent lifeEvent,
  required final DateTime today,
  required final VoidCallback onCompared,
  required final VoidCallback onEditSelected,
}) extends StatelessWidget {
  /// Narrower than this, the groups stack.
  static const _sideBySideMinWidth = 520.0;

  /// Groups keep this share of a wide card even when there are fewer, so a
  /// value never drifts far from its label.
  static const _columns = 3;

  static final _actionStyle = TextButton.styleFrom(
    padding: EdgeInsets.zero,
    minimumSize: Size.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    visualDensity: VisualDensity.compact,
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _heading(context),
      if (lifeEvent.figureGroups.isNotEmpty) ...[ELayout.vSpace.md, _groups()],
    ],
  );

  /// The actions drop below the name when the two do not fit side by side.
  Widget _heading(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    children: [_nameAndDates(), _actions(context)],
  );

  Widget _nameAndDates() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 4, height: 20, color: lifeEvent.kind.lane.color),
          ELayout.hSpace.sm,
          Flexible(child: Text(lifeEvent.title, style: EText.cardTitle)),
        ],
      ),
      Text(lifeEvent.summaryOn(today), style: EText.caption),
    ],
  );

  Widget _actions(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: ELayout.spaceLg,
    children: [
      if (lifeEvent.startedOn.isBefore(today))
        FilledButton(onPressed: onCompared, child: const Text('Compare')),
      _action('Edit', onEditSelected),
      if (lifeEvent.note case final String note)
        _action('Notes', () => _showNote(context, note)),
    ],
  );

  Widget _action(String label, VoidCallback onActivated) => TextButton(
    onPressed: onActivated,
    style: _actionStyle,
    child: Text(label),
  );

  Widget _groups() => LayoutBuilder(
    builder: (context, constraints) {
      final List<LifeEventFigureGroup> groups = lifeEvent.figureGroups;
      if (constraints.maxWidth < _sideBySideMinWidth) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ELayout.spaceMd,
          children: [for (final group in groups) _group(group)],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ELayout.spaceLg,
        children: [
          for (var column = 0; column < _columns; column++)
            Expanded(
              child: column < groups.length
                  ? _group(groups[column])
                  : const SizedBox.shrink(),
            ),
        ],
      );
    },
  );

  Widget _group(LifeEventFigureGroup group) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (group.title case final String title)
        Padding(
          padding: const EdgeInsets.only(bottom: ELayout.spaceXs),
          child: Text(title, style: EText.label.medium),
        ),
      for (final LifeEventFigure figure in group.figures) _figureRow(figure),
    ],
  );

  Widget _figureRow(LifeEventFigure figure) => Container(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: EColors.border)),
    ),
    padding: const EdgeInsets.symmetric(vertical: ELayout.spaceXs),
    child: Row(
      children: [
        Expanded(child: Text(figure.label, style: EText.caption)),
        Text(
          figure.value,
          style: EText.label.large.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );

  Future<void> _showNote(BuildContext context, String note) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(lifeEvent.title),
      content: SingleChildScrollView(child: SelectableText(note)),
      actions: [
        TextButton(
          onPressed: Navigator.of(dialogContext).pop,
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
