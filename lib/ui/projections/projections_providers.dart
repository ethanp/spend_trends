import 'dart:async';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/use_cases/projection/projection_assumptions_editor.dart';
import 'package:spend_trends/domain/accounts/account.dart';
import 'package:spend_trends/domain/categories/category.dart';
import 'package:spend_trends/domain/projection/life_event.dart';
import 'package:spend_trends/domain/accounts/owned_asset.dart';
import 'package:spend_trends/domain/projection/assumption_responder.dart';
import 'package:spend_trends/domain/projection/assumption_sweep.dart';
import 'package:spend_trends/domain/projection/life_plan.dart';
import 'package:spend_trends/domain/projection/projection_assumptions.dart';
import 'package:spend_trends/domain/projection/projection_starting_point.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/domain/transactions/transaction.dart';
import 'package:spend_trends/data/repositories/transactions_repository.dart';
import 'package:spend_trends/data/repositories/accounts_repository.dart';
import 'package:spend_trends/data/repositories/categories_repository.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/data/repositories/owned_assets_repository.dart';
import 'package:spend_trends/data/repositories/projection_settings_repository.dart';

/// The saved assumptions, following their synced row: a save here or on
/// another device re-runs the projection once, and nothing else reloads.
final projectionAssumptionsProvider = StreamProvider<ProjectionAssumptions>((
  ref,
) async* {
  final ProjectionSettingsRepository repository = await ref.watch(
    projectionSettingsRepositoryProvider.future,
  );
  yield* repository.watchAssumptions();
});

/// Live balances, homes, and last year's flows, as of today. Scans every
/// transaction, so it is kept apart from the assumptions: saving one does
/// not rebuild it.
final projectionStartingPointProvider = FutureProvider<ProjectionStartingPoint>(
  (ref) async {
    final Map<String, Account> accounts = await ref.watch(
      accountsMapProvider.future,
    );
    final List<OwnedAssetWithValuations> ownedAssets = await ref.watch(
      ownedAssetsListProvider.future,
    );
    final List<BankTransaction> transactions = await ref.watch(
      transactionsListProvider.future,
    );
    final List<SpendCategory> categories = await ref.watch(
      categoriesListProvider.future,
    );
    return ProjectionStartingPoint.from(
      today: DateTime.now(),
      accounts: accounts.values.toList(),
      ownedAssets: ownedAssets,
      transactions: transactions,
      categories: categories,
    );
  },
);

/// [assumptions] with the responder moved to the edge of solvency, for the
/// saved assumptions: they change rarely, so each solve is cached by value.
final respondedAssumptionsProvider = FutureProvider.autoDispose
    .family<ProjectionAssumptions, ProjectionAssumptions>((
      ref,
      assumptions,
    ) async {
      final ProjectionStartingPoint start = await ref.watch(
        projectionStartingPointProvider.future,
      );
      final LifePlan lifePlan = LifePlan(
        await ref.watch(lifeEventsProvider.future),
      );
      return _solveResponderOffMainIsolate(start, lifePlan, assumptions);
    });

/// Each solve re-runs the projection several times, so it runs on another
/// isolate to keep frames smooth.
Future<ProjectionAssumptions> _solveResponderOffMainIsolate(
  ProjectionStartingPoint start,
  LifePlan lifePlan,
  ProjectionAssumptions assumptions,
) => Isolate.run(
  () => AssumptionResponder(
    start: start,
    lifePlan: lifePlan,
    assumptions: assumptions,
  ).solved,
);

/// The projection from the live starting point, life events, and the saved
/// assumptions, with the responder moved to fit the others.
final retirementProjectionProvider = FutureProvider<RetirementProjection>((
  ref,
) async {
  final ProjectionAssumptions saved = await ref.watch(
    projectionAssumptionsProvider.future,
  );
  final ProjectionAssumptions assumptions = await ref.watch(
    respondedAssumptionsProvider(saved).future,
  );
  final ProjectionStartingPoint start = await ref.watch(
    projectionStartingPointProvider.future,
  );
  final List<LifeEvent> lifeEvents = await ref.watch(lifeEventsProvider.future);
  return RetirementProjection(
    start: start,
    lifePlan: LifePlan(lifeEvents),
    assumptions: assumptions,
  );
});

/// Assumption changes being dragged but not yet saved (JSON-shaped keys).
final projectionAssumptionDraftsProvider =
    NotifierProvider<ProjectionAssumptionDrafts, Map<String, Object?>>(
      ProjectionAssumptionDrafts.new,
    );

class ProjectionAssumptionDrafts() extends Notifier<Map<String, Object?>> {
  @override
  Map<String, Object?> build() => const {};

  void drag(String assumptionKey, Object? value) =>
      state = {...state, assumptionKey: value};

  /// Saves the released value, then drops the draft once the saved
  /// projection carries it, so the slider never snaps back.
  Future<void> release(String assumptionKey, Object? value) async {
    final ProjectionAssumptions saved = await ref
        .read(projectionAssumptionsEditorProvider)
        .apply({assumptionKey: value});
    await _untilSavedProjectionUses(saved);
    state = {...state}..remove(assumptionKey);
  }

  /// The saved projection follows the settings row a moment after a save.
  Future<void> _untilSavedProjectionUses(ProjectionAssumptions saved) {
    final completer = Completer<void>();
    final subscription = ref.listen(retirementProjectionProvider, (
      previous,
      next,
    ) {
      final ProjectionAssumptions? shown = next.value?.assumptions;
      if (shown != null &&
          saved.matchesApartFromResponderValue(shown) &&
          !completer.isCompleted) {
        completer.complete();
      }
    }, fireImmediately: true);
    return completer.future.whenComplete(subscription.close);
  }
}

/// The saved assumptions with the drafts applied; null while nothing is
/// being dragged or before the saved assumptions load.
final _draftedAssumptionsProvider = Provider<ProjectionAssumptions?>((ref) {
  final Map<String, Object?> drafts = ref.watch(
    projectionAssumptionDraftsProvider,
  );
  if (drafts.isEmpty) return null;
  return ref.watch(projectionAssumptionsProvider).value?.merged(drafts);
});

/// The responder's value for the assumptions being dragged, kept current
/// while a slider moves.
///
/// Solving takes longer than a frame, so this follows the drag the way a
/// latest-wins loop does: one solve at a time, each started from the newest
/// dragged values, and a result is published even if the drag has moved on
/// (it is only a little behind). The state never goes back to an older
/// value, and nothing waits in a queue: values dragged past mid-solve are
/// skipped. Null when nothing is being dragged.
final draftedRespondedAssumptionsProvider =
    NotifierProvider<DraftedRespondedAssumptions, ProjectionAssumptions?>(
      DraftedRespondedAssumptions.new,
    );

class DraftedRespondedAssumptions() extends Notifier<ProjectionAssumptions?> {
  ProjectionAssumptions? _newestDragged;
  var _isSolving = false;

  @override
  ProjectionAssumptions? build() {
    ref.listen(_draftedAssumptionsProvider, (_, dragged) {
      _newestDragged = dragged;
      if (dragged == null) {
        state = null;
        return;
      }
      if (!_isSolving) unawaited(_solveUntilCaughtUp());
    }, fireImmediately: true);
    return null;
  }

  Future<void> _solveUntilCaughtUp() async {
    _isSolving = true;
    try {
      ProjectionAssumptions? solvedFor;
      while (_newestDragged != null && _newestDragged != solvedFor) {
        solvedFor = _newestDragged;
        final ProjectionAssumptions responded =
            await _solveResponderOffMainIsolate(
              await ref.read(projectionStartingPointProvider.future),
              LifePlan(await ref.read(lifeEventsProvider.future)),
              solvedFor!,
            );
        if (!ref.mounted || _newestDragged == null) return;
        state = responded;
      }
    } finally {
      _isSolving = false;
    }
  }
}

/// The saved projection re-run with any assumption being dragged, so every
/// card follows the slider. Once loaded it never goes back to loading: a
/// reload after a save keeps showing the last projection until the new
/// one is ready.
final draftedRetirementProjectionProvider =
    Provider<AsyncValue<RetirementProjection>>((ref) {
      final Map<String, Object?> drafts = ref.watch(
        projectionAssumptionDraftsProvider,
      );
      final AsyncValue<RetirementProjection> savedAsync = ref.watch(
        retirementProjectionProvider,
      );
      final RetirementProjection? saved = savedAsync.value;
      if (saved == null) return savedAsync;
      if (drafts.isEmpty) return AsyncData(saved);
      // The dragged values apply at once; the responder keeps the latest
      // value solved for them, or its saved place before the first lands.
      final ProjectionAssumptions drafted =
          (ref.watch(draftedRespondedAssumptionsProvider) ?? saved.assumptions)
              .merged(drafts);
      return AsyncData(
        RetirementProjection(
          start: saved.start,
          lifePlan: saved.lifePlan,
          assumptions: drafted,
        ),
      );
    });

/// A slider's landscape around the saved assumptions. It stays put while
/// that slider is dragged, since the other assumptions hold still. Each
/// sweep re-runs dozens of projections, so it runs on another isolate to
/// keep frames smooth.
final assumptionSweepProvider =
    FutureProvider.family<List<SweepPoint>, AssumptionSweepRange>((
      ref,
      range,
    ) async {
      final RetirementProjection saved = await ref.watch(
        retirementProjectionProvider.future,
      );
      return Isolate.run(
        () => AssumptionSweep(
          projection: saved,
          assumptionKey: range.assumptionKey,
          min: range.min,
          max: range.max,
          step: range.step,
        ).points,
      );
    });
