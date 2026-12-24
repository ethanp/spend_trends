import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_timeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 23);

  Milestone event(String id, DateTime from, [DateTime? to]) =>
      Milestone(id: id, title: id, startedOn: from, endedOn: to);

  List<List<String>> rowIds(LifeTimeline timeline) => [
    for (final row in timeline.lanes.single.rows)
      [for (final span in row) span.event.id],
  ];

  test('back-to-back events share a row and overlapping ones do not', () {
    final timeline = LifeTimeline(
      today: today,
      events: [
        event('first', DateTime(2023, 1, 1), DateTime(2023, 12, 31)),
        event('next', DateTime(2024, 1, 1), DateTime(2025, 1, 1)),
        event('during next', DateTime(2024, 6, 1)),
      ],
    );
    expect(rowIds(timeline), [
      ['first', 'next'],
      ['during next'],
    ]);
  });

  test('old history is cut at the axis start without dropping an event', () {
    final timeline = LifeTimeline(
      today: today,
      events: [
        event('long', DateTime(2012, 3, 1), DateTime(2023, 4, 1)),
        event('planned', DateTime(2030, 7, 1), DateTime(2030, 7, 1)),
      ],
    );
    expect(timeline.start, DateTime(2021));
    expect(timeline.end, DateTime(2032));
    expect(timeline.lanes.single.rows.first.first.startsBeforeAxis, isTrue);

    final older = LifeTimeline(
      today: today,
      events: [event('over', DateTime(2012, 3, 1), DateTime(2015, 4, 1))],
    );
    expect(older.start, DateTime(2015));
  });

  test('duration counts whole months and says how far off a plan is', () {
    expect(
      event('running', DateTime(2026, 1, 7)).durationCaption(today),
      '11 mo',
    );
    expect(
      event(
        'closed',
        DateTime(2023, 5, 5),
        DateTime(2026, 1, 6),
      ).durationCaption(today),
      '2 yr 8 mo',
    );
    expect(
      event(
        'planned',
        DateTime(2027, 5, 15),
        DateTime(2027, 5, 15),
      ).durationCaption(today),
      'in 4 mo',
    );
  });
}
