import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'explore_comparison_selection.dart';
import 'spending_comparison_provider.dart';

class const ComparisonDates({required final ComparisonPeriods periods})
    extends StatelessWidget {
  static String caption(SpendingPeriod period) {
    final formatter = DateFormat.yMMMd();
    final String first = formatter.format(period.firstDay.localMidnight);
    final String last = formatter.format(period.lastDay.localMidnight);
    return first == last ? first : '$first – $last';
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: ELayout.spaceLg,
    runSpacing: ELayout.spaceXs,
    children: [
      _period('Earlier', periods.earlier),
      _period('Later', periods.later),
    ],
  );

  Widget _period(String label, SpendingPeriod period) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        period.title == null ? label : '$label · ${period.title}',
        style: EText.label.medium,
      ),
      Text('${caption(period)} · ${period.days} days', style: EText.caption),
    ],
  );
}

/// Says how old the newest data is, when it stops short of today.
class const StaleHistoryCaption({required final CalendarDay staleSince})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(
    'Bank history runs through '
    '${DateFormat.yMMMd().format(staleSince.localMidnight)}.',
    style: EText.caption,
  );
}

class const ComparisonDateControls({required final ComparisonPeriods periods})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<LifeEvent> events =
        ref.watch(lifeEventsProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: ELayout.spaceSm,
          runSpacing: ELayout.spaceXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _periodButton(context, ref, 'Earlier', periods.earlier),
            Text('vs', style: EText.caption),
            _periodButton(context, ref, 'Later', periods.later),
          ],
        ),
        if (periods.overlapDays > 0)
          Text(
            '${periods.overlapDays} overlapping days count in both periods.',
            style: EText.caption,
          ),
        ELayout.vSpace.sm,
        Wrap(
          spacing: ELayout.spaceSm,
          runSpacing: ELayout.spaceXs,
          children: [
            if (events.isNotEmpty) ...[
              OutlinedButton(
                onPressed: () => _showEventComparison(context, ref, events),
                child: const Text('Before & after'),
              ),
              OutlinedButton(
                onPressed: () => _showChapters(context, ref, events),
                child: const Text('Chapters'),
              ),
            ],
            TextButton(
              onPressed: ref.read(comparisonPeriodsProvider.notifier).reset,
              child: const Text('Last 365 days'),
            ),
          ],
        ),
      ],
    );
  }

  /// One side of the comparison; choosing it edits the dates.
  Widget _periodButton(
    BuildContext context,
    WidgetRef ref,
    String label,
    SpendingPeriod period,
  ) => OutlinedButton(
    onPressed: () => _showCustomDates(context, ref),
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(
        horizontal: ELayout.spaceMd,
        vertical: ELayout.spaceSm,
      ),
      shape: const RoundedRectangleBorder(borderRadius: ELayout.borderRadiusMd),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          period.title == null ? label : '$label · ${period.title}',
          style: EText.label.small,
        ),
        Text(ComparisonDates.caption(period), style: EText.label.medium),
      ],
    ),
  );

  Future<void> _showCustomDates(BuildContext context, WidgetRef ref) async {
    final void Function(ComparisonPeriods) select = ref
        .read(comparisonPeriodsProvider.notifier)
        .select;
    final ComparisonPeriods? selected = await showDialog<ComparisonPeriods>(
      context: context,
      builder: (_) => _CustomDatesDialog(
        periods: periods,
        today: ref.read(comparisonThroughProvider),
      ),
    );
    if (selected != null) select(selected);
  }

  Future<void> _showEventComparison(
    BuildContext context,
    WidgetRef ref,
    List<LifeEvent> events,
  ) async {
    final ExploreComparisonSelection selection = ref.read(
      exploreComparisonSelectionProvider.notifier,
    );
    final CalendarDay today = ref.read(comparisonThroughProvider);
    final _EventComparison? selected = await showDialog<_EventComparison>(
      context: context,
      builder: (_) => _EventComparisonDialog(events: events, today: today),
    );
    if (selected != null) {
      selection.selectEvent(selected.event, days: selected.days);
    }
  }

  Future<void> _showChapters(
    BuildContext context,
    WidgetRef ref,
    List<LifeEvent> events,
  ) async {
    final void Function(ComparisonPeriods) select = ref
        .read(comparisonPeriodsProvider.notifier)
        .select;
    final CalendarDay today = ref.read(comparisonThroughProvider);
    final ComparisonPeriods? selected = await showDialog<ComparisonPeriods>(
      context: context,
      builder: (_) => _ChaptersDialog(events: events, today: today),
    );
    if (selected != null) select(selected);
  }
}

class const _CustomDatesDialog({
  required final ComparisonPeriods periods,
  required final CalendarDay today,
}) extends StatefulWidget {
  @override
  State<_CustomDatesDialog> createState() => _CustomDatesDialogState();
}

class _CustomDatesDialogState() extends State<_CustomDatesDialog> {
  late SpendingPeriod _earlier = widget.periods.earlier;
  late SpendingPeriod _later = widget.periods.later;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Custom comparison'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: () => _pickDates(earlier: true),
          child: Text('Earlier · ${ComparisonDates.caption(_earlier)}'),
        ),
        TextButton(
          onPressed: () => _pickDates(earlier: false),
          child: Text('Later · ${ComparisonDates.caption(_later)}'),
        ),
        TextButton(
          onPressed: _setLastTwoCalendarYears,
          child: Text('${widget.today.year - 2} vs ${widget.today.year - 1}'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: Navigator.of(context).pop,
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () =>
            Navigator.of(context)
                .pop(ComparisonPeriods(earlier: _earlier, later: _later)),
        child: const Text('Compare'),
      ),
    ],
  );

  void _setLastTwoCalendarYears() {
    SpendingPeriod calendarYear(int year) => SpendingPeriod(
      firstDay: DateTime(year).calendarDay,
      lastDay: DateTime(year, 12, 31).calendarDay,
    );
    setState(() {
      _earlier = calendarYear(widget.today.year - 2);
      _later = calendarYear(widget.today.year - 1);
    });
  }

  Future<void> _pickDates({required bool earlier}) async {
    final SpendingPeriod period = earlier ? _earlier : _later;
    final DateTimeRange? selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(
        start: period.firstDay.localMidnight,
        end: period.lastDay.localMidnight,
      ),
    );
    if (!mounted || selected == null) return;
    final nextPeriod = SpendingPeriod(
      firstDay: selected.start.calendarDay,
      lastDay: selected.end.calendarDay,
    );
    setState(() {
      if (earlier) {
        _earlier = nextPeriod;
      } else {
        _later = nextPeriod;
      }
    });
  }
}

class const _EventComparison(final LifeEvent event, final int days);

class const _EventComparisonDialog({
  required final List<LifeEvent> events,
  required final CalendarDay today,
}) extends StatefulWidget {
  @override
  State<_EventComparisonDialog> createState() => _EventComparisonDialogState();
}

class _EventComparisonDialogState() extends State<_EventComparisonDialog> {
  LifeEvent? _event;
  int _days = 365;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Before & after a life event'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ChapterField(
          label: 'Life event',
          events: widget.events,
          onEventSelected: (event) => setState(() => _event = event),
        ),
        ELayout.vSpace.md,
        DropdownMenu<int>(
          initialSelection: _days,
          label: const Text('Days on each side'),
          dropdownMenuEntries: [
            for (final int days in [30, 90, 180, 365])
              DropdownMenuEntry(value: days, label: '$days days'),
          ],
          onSelected: (days) {
            if (days != null) setState(() => _days = days);
          },
        ),
        if (_event case final LifeEvent event) ...[
          ELayout.vSpace.md,
          ComparisonDates(
            periods: ComparisonPeriods.around(
              event,
              days: _days,
              today: widget.today,
            ),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: Navigator.of(context).pop,
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _event == null
            ? null
            : () => Navigator.of(context).pop(_EventComparison(_event!, _days)),
        child: const Text('Compare'),
      ),
    ],
  );
}

class const _ChaptersDialog({
  required final List<LifeEvent> events,
  required final CalendarDay today,
}) extends StatefulWidget {
  @override
  State<_ChaptersDialog> createState() => _ChaptersDialogState();
}

class _ChaptersDialogState() extends State<_ChaptersDialog> {
  SpendingPeriod? _earlier;
  SpendingPeriod? _later;

  @override
  Widget build(BuildContext context) {
    final CalendarDay today = widget.today;
    final List<LifeEvent> chapters = widget.events
        .where((event) => !event.startedOn.calendarDay.isAfter(today))
        .toList();
    return AlertDialog(
      title: const Text('Compare named chapters'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ChapterField(
            label: 'Earlier chapter',
            events: chapters,
            onEventSelected: (event) => setState(() {
              _earlier = SpendingPeriod.chapter(event, today);
            }),
          ),
          if (_earlier case final SpendingPeriod period)
            Text(ComparisonDates.caption(period), style: EText.caption),
          ELayout.vSpace.md,
          _ChapterField(
            label: 'Later chapter',
            events: chapters,
            onEventSelected: (event) => setState(() {
              _later = SpendingPeriod.chapter(event, today);
            }),
          ),
          if (_later case final SpendingPeriod period)
            Text(ComparisonDates.caption(period), style: EText.caption),
        ],
      ),
      actions: [
        TextButton(
          onPressed: Navigator.of(context).pop,
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _earlier == null || _later == null
              ? null
              : () => Navigator.of(context)
                    .pop(ComparisonPeriods(earlier: _earlier!, later: _later!)),
          child: const Text('Compare'),
        ),
      ],
    );
  }
}

class const _ChapterField({
  required final String label,
  required final List<LifeEvent> events,
  required final ValueChanged<LifeEvent> onEventSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<LifeEvent>(
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final LifeEvent event in events)
        DropdownMenuItem(
          value: event,
          child: Text(
            '${event.title} · ${event.dateCaption}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: (event) {
      if (event != null) onEventSelected(event);
    },
  );
}
