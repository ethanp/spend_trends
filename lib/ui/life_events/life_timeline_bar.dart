import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/ui/theme/life_event_lane_color.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// One ranged event on the timeline: solid outline for what is owned or held,
/// dashed for a rental.
class const LifeTimelineBar({
  required final LifeEvent lifeEvent,
  required final bool selected,
  required final VoidCallback onSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final Color color = lifeEvent.kind.lane.color;
    final bool rented = lifeEvent is Rental;
    return Tooltip(
      message: '${lifeEvent.title} · ${lifeEvent.dateCaption}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelected,
        child: CustomPaint(
          foregroundPainter: _BarOutline(
            color: selected
                ? EColors.textPrimary
                : color.withValues(alpha: 0.6),
            dashed: rented,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: selected ? 0.4 : (rented ? 0.1 : 0.22),
              ),
              borderRadius: ELayout.borderRadiusSm,
            ),
          ),
        ),
      ),
    );
  }
}

class const _BarOutline({
  required final Color color,
  required final bool dashed,
}) extends CustomPainter {
  static const _dash = 4.0;
  static const _gap = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = color;
    final outline = Path()
      ..addRRect(ELayout.borderRadiusSm.toRRect(Offset.zero & size));
    if (!dashed) {
      canvas.drawPath(outline, paint);
      return;
    }
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _gap) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BarOutline old) =>
      old.color != color || old.dashed != dashed;
}

/// A marker event: a diamond with its name, or with its month for a birth,
/// whose title says no more than the Children lane does.
class const LifeTimelinePoint({
  required final LifeEvent lifeEvent,
  required final bool selected,
  required final VoidCallback onSelected,
}) extends StatelessWidget {
  static const diamondSize = 10.0;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: '${lifeEvent.title} · ${lifeEvent.dateCaption}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelected,
      child: Row(
        children: [
          Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: diamondSize - 2,
              height: diamondSize - 2,
              decoration: BoxDecoration(
                color: selected ? lifeEvent.kind.lane.color : null,
                border: Border.all(color: lifeEvent.kind.lane.color, width: 2),
              ),
            ),
          ),
          ELayout.hSpace.xs,
          Flexible(
            child: Text(
              lifeEvent is ChildBirth
                  ? DateFormat.yMMM().format(lifeEvent.startedOn)
                  : lifeEvent.title,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: EText.label.small.copyWith(
                color: lifeEvent.kind.lane.color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
