import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_timeline.dart';
import 'package:finances/ui/theme/life_event_lane_color.dart';
import 'package:material_ui/material_ui.dart';

import 'life_timeline_bar.dart';

/// The timeline for wide windows: years run left to right, a lane per row.
class const LifeTimelineAcross({
  required final LifeTimeline timeline,
  required final String? selectedId,
  required final ValueChanged<LifeEvent> onEventSelected,
}) extends StatelessWidget {
  static const _laneLabelWidth = 76.0;
  static const _axisHeight = 28.0;
  static const _rowHeight = 36.0;
  static const _barHeight = 28.0;
  static const _minBarWidth = 6.0;
  static const _minLabelledWidth = 40.0;
  static const _minYearLabelSpacing = 38.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final double trackWidth = constraints.maxWidth - _laneLabelWidth;
      double x(DateTime day) =>
          trackWidth *
          day.difference(timeline.start).inDays /
          timeline.end.difference(timeline.start).inDays;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _yearAxis(x, trackWidth),
          for (final LifeTimelineLane lane in timeline.lanes)
            _lane(lane, x, trackWidth),
        ],
      );
    },
  );

  Widget _yearAxis(double Function(DateTime) x, double trackWidth) {
    final int years = timeline.end.year - timeline.start.year;
    final int step = (_minYearLabelSpacing * years / trackWidth).ceil();
    return SizedBox(
      height: _axisHeight,
      child: Stack(
        children: [
          for (
            var year = timeline.start.year;
            year < timeline.end.year;
            year += step
          )
            Positioned(
              left: _laneLabelWidth + x(DateTime(year)),
              child: Text('$year', style: EText.caption),
            ),
        ],
      ),
    );
  }

  Widget _lane(
    LifeTimelineLane lane,
    double Function(DateTime) x,
    double trackWidth,
  ) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: EColors.border)),
    ),
    child: Row(
      children: [
        SizedBox(
          width: _laneLabelWidth,
          child: Text(
            lane.lane.title,
            style: EText.label.medium.copyWith(color: lane.lane.color),
          ),
        ),
        SizedBox(
          width: trackWidth,
          height: _rowHeight * lane.rows.length + ELayout.spaceSm,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: x(timeline.today),
                top: 0,
                bottom: 0,
                width: 2,
                child: const ColoredBox(color: EColors.chartMeasureGold),
              ),
              for (final (int row, List<LifeTimelineSpan> spans)
                  in lane.rows.indexed)
                for (final (int index, LifeTimelineSpan span) in spans.indexed)
                  ..._span(
                    span,
                    next: spans.elementAtOrNull(index + 1),
                    top: ELayout.spaceXs + row * _rowHeight,
                    x: x,
                    trackWidth: trackWidth,
                  ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _span(
    LifeTimelineSpan span, {
    required LifeTimelineSpan? next,
    required double top,
    required double Function(DateTime) x,
    required double trackWidth,
  }) {
    final double left = x(span.from);
    final double freeUntil = next == null ? trackWidth : x(next.from);
    final bool selected = span.event.id == selectedId;
    if (span.isMarker) {
      const double inset = LifeTimelinePoint.diamondSize / 2;
      return [
        Positioned(
          left: left - inset,
          top: top,
          height: _barHeight,
          width: freeUntil - left + inset,
          child: LifeTimelinePoint(
            lifeEvent: span.event,
            selected: selected,
            onSelected: () => onEventSelected(span.event),
          ),
        ),
      ];
    }
    final double width = (x(span.to) - left - 2).clamp(
      _minBarWidth,
      trackWidth,
    );
    // A bar still running has nothing after it, so its name may run past today.
    final double labelWidth = span.event.isOpenEnded ? freeUntil - left : width;
    return [
      Positioned(
        left: left,
        top: top,
        width: width,
        height: _barHeight,
        child: LifeTimelineBar(
          lifeEvent: span.event,
          selected: selected,
          onSelected: () => onEventSelected(span.event),
        ),
      ),
      if (labelWidth >= _minLabelledWidth)
        Positioned(
          left: left,
          top: top,
          width: labelWidth,
          height: _barHeight,
          child: IgnorePointer(
            child: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceXs),
              child: Text(
                '${span.startsBeforeAxis ? '← ' : ''}${span.event.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EText.label.small,
              ),
            ),
          ),
        ),
    ];
  }
}
