import 'package:ethan_utils/ethan_utils.dart';

import 'life_event.dart';

/// [LifeEvent]s placed on a shared time axis, one lane per [LifeEventLane].
/// Events of a lane that overlap in time go on separate rows, so none hides
/// another.
class LifeTimeline({
  required List<LifeEvent> events,
  required final DateTime today,
}) {
  /// How much of the axis a point event takes, leaving room for its date.
  static const pointFootprintDays = 365;

  /// How far back the axis reaches by default. Older history is cut off at the
  /// axis start, unless that would drop an event entirely.
  static const _yearsOfHistory = 5;

  /// January 1 of the first year on the axis.
  late final DateTime start;

  /// January 1 after the last year on the axis, late enough that the last
  /// point event's date still fits.
  late final DateTime end;

  late final List<LifeTimelineLane> lanes;

  this {
    var earliestStart = today.year;
    var earliestEnd = today.year - _yearsOfHistory;
    var latest = today.year;
    for (final LifeEvent event in events) {
      final int lastYear = (event.endedOn ?? today).year;
      earliestStart = event.startedOn.year < earliestStart
          ? event.startedOn.year
          : earliestStart;
      earliestEnd = lastYear < earliestEnd ? lastYear : earliestEnd;
      final int labelledThrough = event.isPoint
          ? event.startedOn.add(const Duration(days: pointFootprintDays)).year
          : lastYear;
      latest = [
        latest,
        event.startedOn.year,
        labelledThrough,
      ].reduce((a, b) => a > b ? a : b);
    }
    start = DateTime(earliestEnd > earliestStart ? earliestEnd : earliestStart);
    end = DateTime(latest + 1);
    lanes = [
      for (final LifeEventLane lane in LifeEventLane.values)
        if (events.any((event) => event.kind.lane == lane))
          LifeTimelineLane(
            lane,
            _rows(events.where((event) => event.kind.lane == lane)),
          ),
    ];
  }

  List<List<LifeTimelineSpan>> _rows(Iterable<LifeEvent> laneEvents) {
    final rows = <List<LifeTimelineSpan>>[];
    for (final LifeEvent event
        in laneEvents.toList()
          ..sort((a, b) => a.startedOn.compareTo(b.startedOn))) {
      final LifeTimelineSpan span = _span(event);
      final List<LifeTimelineSpan>? freeRow = rows
          .where((row) => !row.last.occupiedUntil.isAfter(span.from))
          .firstOrNull;
      if (freeRow == null) {
        rows.add([span]);
      } else {
        freeRow.add(span);
      }
    }
    return rows;
  }

  LifeTimelineSpan _span(LifeEvent event) {
    final DateTime from = event.startedOn.startOfDay.isBefore(start)
        ? start
        : event.startedOn.startOfDay;
    final DateTime to;
    if (event.isPoint) {
      to = from;
    } else if (event.endedOn case final DateTime endedOn) {
      to = DateTime(endedOn.year, endedOn.month, endedOn.day + 1);
    } else {
      // Ongoing runs to today; planned and open-ended runs off the axis.
      to = event.startedOn.isAfter(today) ? end : today;
    }
    return LifeTimelineSpan(
      event,
      from: from,
      to: to,
      startsBeforeAxis: event.startedOn.startOfDay.isBefore(start),
    );
  }
}

class const LifeTimelineLane(
  final LifeEventLane lane,
  final List<List<LifeTimelineSpan>> rows,
);

/// Where one event sits on the axis.
class const LifeTimelineSpan(
  final LifeEvent event, {
  required final DateTime from,
  required final DateTime to,
  required final bool startsBeforeAxis,
}) {
  /// A milestone shorter than this would be a sliver too thin to name.
  static const _shortestMilestoneBar = Duration(days: 60);

  /// Drawn as a dated diamond rather than a bar.
  bool get isMarker =>
      event.isPoint ||
      event is Milestone &&
          event.isClosedRange &&
          event.endedOn!.difference(event.startedOn) < _shortestMilestoneBar;

  DateTime get occupiedUntil => isMarker
      ? from.add(const Duration(days: LifeTimeline.pointFootprintDays))
      : to;
}
