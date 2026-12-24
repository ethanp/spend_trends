import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_timeline.dart';
import 'package:finances/ui/theme/life_event_lane_color.dart';
import 'package:material_ui/material_ui.dart';

import 'life_event_figures.dart';
import 'life_timeline_bar.dart';

/// The timeline for phones: years run bottom to top, newest first, with a
/// column per lane. Years after this one hold only plans, so they are drawn
/// shorter.
class const LifeTimelineDown({
  required final LifeTimeline timeline,
  required final ValueChanged<LifeEvent> onEventSelected,
}) extends StatelessWidget {
  static const _yearLabelWidth = 40.0;
  static const _pastYearHeight = 76.0;
  static const _plannedYearHeight = 30.0;
  static const _minBarHeight = 6.0;
  static const _nameHeight = 21.1;
  static const _figureHeight = 44.0;
  static const _pointHeight = 28.0;

  double _yearsFromStart(DateTime day) =>
      day.year -
      timeline.start.year +
      day.difference(DateTime(day.year)).inDays / 365;

  double _heightAboveStart(DateTime day) {
    final double years = _yearsFromStart(day);
    final double pastYears = _yearsFromStart(DateTime(timeline.today.year + 1));
    if (years <= pastYears) return years * _pastYearHeight;
    return pastYears * _pastYearHeight +
        (years - pastYears) * _plannedYearHeight;
  }

  double _y(DateTime day) =>
      _heightAboveStart(timeline.end) - _heightAboveStart(day);

  double get _height => _heightAboveStart(timeline.end);

  /// A lane of bars gets more width than a lane of points.
  int _flex(LifeTimelineLane lane) =>
      lane.rows.every((row) => row.every((span) => span.isMarker)) ? 2 : 3;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          const SizedBox(width: _yearLabelWidth),
          for (final LifeTimelineLane lane in timeline.lanes)
            Expanded(
              flex: _flex(lane),
              child: Text(
                lane.lane.title,
                style: EText.label.medium.copyWith(color: lane.lane.color),
              ),
            ),
        ],
      ),
      ELayout.vSpace.sm,
      SizedBox(
        height: _height,
        child: Stack(
          children: [
            // Each year sits above the line where it starts.
            for (
              var year = timeline.start.year;
              year < timeline.end.year;
              year++
            ) ...[
              Positioned(
                top: _y(DateTime(year)) - 1,
                left: _yearLabelWidth,
                right: 0,
                height: 1,
                child: const ColoredBox(color: EColors.border),
              ),
              Positioned(
                bottom: _height - _y(DateTime(year)),
                left: 0,
                child: Text('$year', style: EText.caption),
              ),
            ],
            Positioned.fill(
              left: _yearLabelWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final LifeTimelineLane lane in timeline.lanes)
                    Expanded(flex: _flex(lane), child: _column(lane)),
                ],
              ),
            ),
            Positioned(
              top: _y(timeline.today),
              left: _yearLabelWidth,
              right: 0,
              height: 2,
              child: const ColoredBox(color: EColors.chartMeasureGold),
            ),
          ],
        ),
      ),
    ],
  );

  /// Overlapping events of a lane sit side by side.
  Widget _column(LifeTimelineLane lane) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final List<LifeTimelineSpan> spans in lane.rows)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: ELayout.spaceXs),
            child: Stack(children: [for (final span in spans) ..._span(span)]),
          ),
        ),
    ],
  );

  List<Widget> _span(LifeTimelineSpan span) {
    if (span.isMarker) {
      return [
        Positioned(
          top: _y(span.from) - _pointHeight / 2,
          left: 0,
          right: 0,
          height: _pointHeight,
          child: LifeTimelinePoint(
            lifeEvent: span.event,
            selected: false,
            onSelected: () => onEventSelected(span.event),
          ),
        ),
      ];
    }
    final double height = (_y(span.from) - _y(span.to) - 2).clamp(
      _minBarHeight,
      _height,
    );
    return [
      Positioned(
        top: _y(span.to) + 1,
        left: 0,
        right: 0,
        height: height,
        child: LifeTimelineBar(
          lifeEvent: span.event,
          selected: false,
          onSelected: () => onEventSelected(span.event),
        ),
      ),
      if (height >= _nameHeight)
        Positioned(
          top: _y(span.to) + 1,
          left: 0,
          right: 0,
          height: height,
          child: IgnorePointer(child: _label(span.event, height)),
        ),
    ];
  }

  Widget _label(LifeEvent event, double height) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceXs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: height < _figureHeight
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        Text(
          event.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EText.label.small,
        ),
        if (height >= _figureHeight)
          if (event.headlineFigure case final String figure)
            Text(
              figure,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EText.caption,
            ),
      ],
    ),
  );
}
