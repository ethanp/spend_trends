import 'package:finances/ui/trends/explore_comparison_selection.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/app_identity.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/ui/life_events/life_event_form_sheet.dart';
import 'package:finances/ui/theme/life_event_lane_color.dart';
import 'package:finances/ui/widgets/app_primary_button.dart';

import 'package:finances/data/repositories/life_events_repository.dart';

const _logger = ELogger('LifeEventsScreen');

class const LifeEventsScreen({required final VoidCallback onExploreSelected})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lifeEventsAsync = ref.watch(lifeEventsProvider);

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
        child: lifeEventsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) {
            _logger.log('LifeEventsProvider error: $error\n$stackTrace');
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(ELayout.spaceLg),
                child: SelectableText(
                  '$error',
                  style: EText.body.medium.copyWith(color: EColors.danger),
                ),
              ),
            );
          },
          data: (lifeEvents) => _LifeEventsBody(
            lifeEvents: lifeEvents,
            onExploreSelected: onExploreSelected,
          ),
        ),
      ),
    );
  }
}

class const _LifeEventsBody({
  required final VoidCallback onExploreSelected,
  required final List<LifeEvent> lifeEvents,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: ELayout.pagePadding.plusBottomInset(context),
      children: [
        if (lifeEvents.isEmpty)
          _noLifeEventsCard(context, ref)
        else
          for (final lifeEventLane in LifeEventLane.values)
            ..._laneSection(context, ref, lifeEventLane),
      ],
    );
  }

  Widget _noLifeEventsCard(BuildContext context, WidgetRef ref) {
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'No life events yet',
            style: EText.section.copyWith(fontWeight: FontWeight.w600),
          ),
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
    );
  }

  /// The lane's title in its Trends color, then its events newest first.
  List<Widget> _laneSection(
    BuildContext context,
    WidgetRef ref,
    LifeEventLane lifeEventLane,
  ) {
    final laneLifeEvents = lifeEvents.whereL(
      (lifeEvent) => lifeEvent.kind.lane == lifeEventLane,
    );
    if (laneLifeEvents.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(
          top: ELayout.spaceMd,
          bottom: ELayout.spaceSm,
        ),
        child: Text(
          lifeEventLane.title,
          style: EText.body.medium.copyWith(
            color: lifeEventLane.color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      for (var index = 0; index < laneLifeEvents.length; index++) ...[
        if (index > 0) ELayout.vSpace.sm,
        _LifeEventListTile(
          lifeEvent: laneLifeEvents[index],
          onCompared: () {
            ref
                .read(exploreComparisonSelectionProvider.notifier)
                .selectEvent(laneLifeEvents[index]);
            onExploreSelected();
          },
          onActivated: () => LifeEventFormSheet.show(
            context,
            ref: ref,
            lifeEvent: laneLifeEvents[index],
          ),
        ),
      ],
    ];
  }
}

class const _LifeEventListTile({
  required final LifeEvent lifeEvent,
  required final VoidCallback onActivated,
  required final VoidCallback onCompared,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ECard(
      onActivated: onActivated,
      kind: ESurfaceKind.row,
      padding: const EdgeInsets.all(ELayout.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lifeEvent.title,
                  style: EText.section.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (lifeEvent.startedOn.isBefore(DateTime.now()))
                TextButton(onPressed: onCompared, child: const Text('Compare')),
            ],
          ),
          ELayout.vSpace.xs,
          Text(
            lifeEvent.kind.lane.holdsOneKind
                ? lifeEvent.dateCaption
                : '${lifeEvent.kind.label} · ${lifeEvent.dateCaption}',
            style: EText.caption,
          ),
          if (lifeEvent.note != null) ...[
            ELayout.vSpace.xs,
            Text(lifeEvent.note!, style: EText.caption),
          ],
        ],
      ),
    );
  }
}
