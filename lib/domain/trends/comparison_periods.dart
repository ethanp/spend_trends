part of 'spending_comparison.dart';

/// Both calendar days are included. A day is the bank posting day in local time.
class SpendingPeriod({
  required final CalendarDay firstDay,
  required final CalendarDay lastDay,
  final String? title,
}) {
  this {
    if (lastDay.isBefore(firstDay)) {
      throw ArgumentError('A spending period cannot end before it starts.');
    }
  }

  /// An ongoing chapter runs through today. A point event lasts one day.
  factory chapter(LifeEvent event, CalendarDay today) {
    final CalendarDay end = event.endedOn?.calendarDay ?? today;
    return SpendingPeriod(
      firstDay: event.startedOn.calendarDay,
      lastDay: end.isAfter(today) ? today : end,
      title: event.title,
    );
  }

  int get days => lastDay.daysSince(firstDay) + 1;

  bool contains(CalendarDay day) =>
      !day.isBefore(firstDay) && !day.isAfter(lastDay);

  /// Express observed costs at the same 365-day rate, without smoothing.
  int annualCents(int cents) => (cents * 365 / days).round();
}

/// The order selected also determines the sign (later minus earlier).
class const ComparisonPeriods({
  required final SpendingPeriod earlier,
  required final SpendingPeriod later,
}) {
  factory endingOn(CalendarDay today) => ComparisonPeriods(
    earlier: SpendingPeriod(
      firstDay: today.plusDays(-729),
      lastDay: today.plusDays(-365),
    ),
    later: SpendingPeriod(firstDay: today.plusDays(-364), lastDay: today),
  );

  /// The start of the event belongs to the second interval. For an event
  /// already underway, [today] shortens both periods to the elapsed days.
  factory around(LifeEvent event, {int days = 365, CalendarDay? today}) {
    final CalendarDay start = event.startedOn.calendarDay;
    if (today != null && !today.isBefore(start)) {
      final int elapsed = today.daysSince(start) + 1;
      if (elapsed < days) days = elapsed;
    }
    return ComparisonPeriods(
      earlier: SpendingPeriod(
        firstDay: start.plusDays(-days),
        lastDay: start.plusDays(-1),
        title: 'Before ${event.title}',
      ),
      later: SpendingPeriod(
        firstDay: start,
        lastDay: start.plusDays(days - 1),
        title: 'From ${event.title}',
      ),
    );
  }

  int get overlapDays {
    final CalendarDay first = earlier.firstDay.isAfter(later.firstDay)
        ? earlier.firstDay
        : later.firstDay;
    final CalendarDay last = earlier.lastDay.isBefore(later.lastDay)
        ? earlier.lastDay
        : later.lastDay;
    return last.isBefore(first) ? 0 : last.daysSince(first) + 1;
  }

  /// Two 365-day periods, the later starting the day after the earlier ends.
  bool get areBackToBackYears =>
      earlier.days == 365 &&
      later.days == 365 &&
      later.firstDay.daysSince(earlier.lastDay) == 1;

  bool get usesAnnualRate => earlier.days != later.days;

  int _change(int earlierCents, int laterCents) => usesAnnualRate
      ? later.annualCents(laterCents) - earlier.annualCents(earlierCents)
      : laterCents - earlierCents;
}
