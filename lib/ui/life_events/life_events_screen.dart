import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/life_timeline.dart';
import 'package:finances/ui/trends/explore_comparison_selection.dart';
import 'package:finances/ui/trends/spending_comparison_provider.dart';
import 'package:finances/ui/widgets/app_primary_button.dart';
import 'package:finances/ui/widgets/app_sheet_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'life_event_comparison_screen.dart';
import 'life_event_detail_panel.dart';
import 'life_event_form_sheet.dart';
import 'life_timeline_across.dart';
import 'life_timeline_down.dart';

class const LifeEventsScreen() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: EAppHeader(
        eyebrow: AppIdentity.displayName,
        title: 'Life Events',
        leading: const ESyncPhaseIcon(),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => LifeEventFormSheet.show(context, ref: ref),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ref
            .watch(lifeEventsProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => ELoadErrorView(
                screenName: 'Life Events',
                error: error,
                stackTrace: stackTrace,
              ),
              data: (lifeEvents) => lifeEvents.isEmpty
                  ? _noLifeEventsCard(context, ref)
                  : _LifeEventTimelinePage(lifeEvents: lifeEvents),
            ),
      ),
    );
  }

  Widget _noLifeEventsCard(BuildContext context, WidgetRef ref) => EPageList(
    children: [
      ECard(
        kind: ESurfaceKind.row,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('No life events yet', style: EText.cardTitle),
            ELayout.vSpace.xs,
            Text(
              'Homes, jobs, and other dates show on your spending history.',
              style: EText.caption,
            ),
            ELayout.vSpace.md,
            AppPrimaryButton(
              onPressed: () => LifeEventFormSheet.show(context, ref: ref),
              child: const Text('Add life event'),
            ),
          ],
        ),
      ),
    ],
  );
}

/// The timeline, with the picked event's details under it on wide windows and
/// in a bottom sheet on phones.
class const _LifeEventTimelinePage({required final List<LifeEvent> lifeEvents})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<_LifeEventTimelinePage> createState() =>
      _LifeEventTimelinePageState();
}

class _LifeEventTimelinePageState()
    extends ConsumerState<_LifeEventTimelinePage> {
  /// Narrower than this, lanes side by side in time leave no room for names.
  static const _acrossMinWidth = 600.0;

  String? _selectedId;

  /// The picked event, else the home lived in now, else the latest to start.
  LifeEvent _selected(DateTime today) =>
      widget.lifeEvents.where((event) => event.id == _selectedId).firstOrNull ??
      widget.lifeEvents
          .where(
            (event) =>
                event.kind.lane == LifeEventLane.housing &&
                event.appliesOn(today),
          )
          .firstOrNull ??
      widget.lifeEvents.first;

  @override
  Widget build(BuildContext context) {
    final DateTime today = ref.watch(comparisonTodayProvider).localMidnight;
    final timeline = LifeTimeline(events: widget.lifeEvents, today: today);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _acrossMinWidth) {
          return EPageList(
            children: [
              _card(
                LifeTimelineDown(
                  timeline: timeline,
                  onEventSelected: (event) => _showDetailSheet(event, today),
                ),
              ),
            ],
          );
        }
        final LifeEvent selected = _selected(today);
        return EPageList(
          children: [
            _card(
              LifeTimelineAcross(
                timeline: timeline,
                selectedId: selected.id,
                onEventSelected: (event) =>
                    setState(() => _selectedId = event.id),
              ),
            ),
            ELayout.vSpace.md,
            _card(
              LifeEventDetailPanel(
                lifeEvent: selected,
                today: today,
                onCompared: () => _showComparison(selected),
                onEditSelected: () => _showEditSheet(selected),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _card(Widget child) => ECard(
    kind: ESurfaceKind.row,
    padding: const EdgeInsets.all(ELayout.spaceMd),
    child: child,
  );

  Future<void> _showDetailSheet(LifeEvent lifeEvent, DateTime today) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => AppSheetPanel.compact(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(ELayout.spaceLg),
            child: LifeEventDetailPanel(
              lifeEvent: lifeEvent,
              today: today,
              onCompared: () {
                Navigator.of(sheetContext).pop();
                _showComparison(lifeEvent);
              },
              onEditSelected: () {
                Navigator.of(sheetContext).pop();
                _showEditSheet(lifeEvent);
              },
            ),
          ),
        ),
      );

  void _showComparison(LifeEvent lifeEvent) {
    ref
        .read(exploreComparisonSelectionProvider.notifier)
        .selectEvent(lifeEvent);
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LifeEventComparisonScreen(lifeEvent: lifeEvent),
      ),
    );
  }

  Future<void> _showEditSheet(LifeEvent lifeEvent) =>
      LifeEventFormSheet.show(context, ref: ref, lifeEvent: lifeEvent);
}
