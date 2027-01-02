import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/use_cases/retirement/retirement_assumptions_editor.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/categories/category.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/retirement/planned_retirement_age.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/domain/retirement/life_plan.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_starting_point.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/domain/retirement/roth_conversion_comparison.dart';
import 'package:finances/domain/retirement/year_in_plan.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/categories_repository.dart';
import 'package:finances/data/repositories/life_events_repository.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/data/repositories/retirement_settings_repository.dart';

/// The saved plan, following its synced row.
final retirementSettingsProvider = StreamProvider<RetirementSettings>((
  ref,
) async* {
  final RetirementSettingsRepository repository = await ref.watch(
    retirementSettingsRepositoryProvider.future,
  );
  yield* repository.watch();
});

/// The saved assumptions: a save here or on another device re-runs the
/// retirement once, and nothing else reloads. Marking another scenario as in
/// use does not re-run it.
final retirementAssumptionsProvider = FutureProvider<RetirementAssumptions>(
  (ref) => ref.watch(
    retirementSettingsProvider.selectAsync((settings) => settings.assumptions),
  ),
);

/// Live balances, homes, and last year's flows, as of today. Scans every
/// transaction, so it is kept apart from the assumptions: saving one does
/// not rebuild it.
final retirementStartingPointProvider = FutureProvider<RetirementStartingPoint>(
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
    return RetirementStartingPoint.from(
      today: clock.now(),
      accounts: accounts.values.toList(),
      ownedAssets: ownedAssets,
      transactions: transactions,
      categories: categories,
    );
  },
);

/// [assumptions] with the retirement age fitted to the others, for the
/// saved assumptions: they change rarely, so each solve is cached by value.
final fittedAssumptionsProvider = FutureProvider.autoDispose
    .family<RetirementAssumptions, RetirementAssumptions>((
      ref,
      assumptions,
    ) async {
      final RetirementStartingPoint start = await ref.watch(
        retirementStartingPointProvider.future,
      );
      final LifePlan lifePlan = LifePlan(
        await ref.watch(lifeEventsProvider.future),
      );
      return _fitOffMainIsolate(start, lifePlan, assumptions);
    });

/// Each solve re-runs the retirement several times, so it runs on another
/// isolate to keep frames smooth.
Future<RetirementAssumptions> _fitOffMainIsolate(
  RetirementStartingPoint start,
  LifePlan lifePlan,
  RetirementAssumptions assumptions, {
  int? ageToTryFirst,
}) => Isolate.run(
  () => PlannedRetirementAge(
    start: start,
    lifePlan: lifePlan,
    assumptions: assumptions,
    ageToTryFirst: ageToTryFirst,
  ).fittedAssumptions,
);

/// The retirement from the live starting point, life events, and the saved
/// assumptions, with the retirement age fitted to the others.
final retirementProvider = FutureProvider<Retirement>((ref) async {
  final RetirementAssumptions saved = await ref.watch(
    retirementAssumptionsProvider.future,
  );
  final RetirementAssumptions assumptions = await ref.watch(
    fittedAssumptionsProvider(saved).future,
  );
  final RetirementStartingPoint start = await ref.watch(
    retirementStartingPointProvider.future,
  );
  final List<LifeEvent> lifeEvents = await ref.watch(lifeEventsProvider.future);
  return Retirement(
    start: start,
    lifePlan: LifePlan(lifeEvents),
    assumptions: assumptions,
  );
});

/// Assumption changes being dragged but not yet saved (JSON-shaped keys).
final retirementAssumptionDraftsProvider =
    NotifierProvider<RetirementAssumptionDrafts, Map<String, Object?>>(
      RetirementAssumptionDrafts.new,
    );

class RetirementAssumptionDrafts() extends Notifier<Map<String, Object?>> {
  final _latestChanges = <String, Object>{};

  @override
  Map<String, Object?> build() => const {};

  void drag(String assumptionKey, Object? value) {
    _latestChanges[assumptionKey] = Object();
    state = {...state, assumptionKey: value};
  }

  /// Drops every drag, for when the whole plan is about to be replaced.
  void discardAll() {
    _latestChanges.clear();
    state = const {};
  }

  /// Saves the released value, then drops the draft once the saved
  /// retirement carries it, so the slider never snaps back.
  Future<void> release(String assumptionKey, Object? value) async {
    drag(assumptionKey, value);
    final Object change = _latestChanges[assumptionKey]!;
    try {
      final RetirementAssumptions saved = await ref
          .read(retirementAssumptionsEditorProvider)
          .apply({assumptionKey: value});
      if (!ref.mounted || _latestChanges[assumptionKey] != change) return;
      await _untilSavedRetirementUses(assumptionKey, saved, change);
    } finally {
      if (ref.mounted && _latestChanges[assumptionKey] == change) {
        state = {...state}..remove(assumptionKey);
      }
    }
  }

  /// The saved retirement follows the settings row a moment after a save.
  Future<void> _untilSavedRetirementUses(
    String assumptionKey,
    RetirementAssumptions saved,
    Object change,
  ) {
    final String savedValue = jsonEncode(saved.toJson()[assumptionKey]);
    final completer = Completer<void>();
    final subscription = ref.listen(retirementProvider, (previous, next) {
      if (completer.isCompleted) return;
      final RetirementAssumptions? shown = next.value?.assumptions;
      if (_latestChanges[assumptionKey] != change ||
          (shown != null &&
              jsonEncode(shown.toJson()[assumptionKey]) == savedValue)) {
        completer.complete();
      }
    }, fireImmediately: true);
    return completer.future.whenComplete(subscription.close);
  }
}

/// The saved assumptions with the drafts applied; null while nothing is
/// being dragged or before the saved assumptions load.
final _draftedAssumptionsProvider = Provider<RetirementAssumptions?>((ref) {
  final Map<String, Object?> drafts = ref.watch(
    retirementAssumptionDraftsProvider,
  );
  if (drafts.isEmpty) return null;
  return ref.watch(retirementAssumptionsProvider).value?.merged(drafts);
});

/// The retirement age fitted to the assumptions being dragged, kept current
/// while a slider moves.
///
/// Solving takes longer than a frame, so this follows the drag the way a
/// latest-wins loop does: one solve at a time, each started from the newest
/// dragged values, and a result is published even if the drag has moved on
/// (it is only a little behind). The state never goes back to an older
/// value, and nothing waits in a queue: values dragged past mid-solve are
/// skipped. Null when nothing is being dragged.
final draftedFittedAssumptionsProvider =
    NotifierProvider<DraftedFittedAssumptions, RetirementAssumptions?>(
      DraftedFittedAssumptions.new,
    );

class DraftedFittedAssumptions() extends Notifier<RetirementAssumptions?> {
  RetirementAssumptions? _newestDragged;
  var _isSolving = false;

  @override
  RetirementAssumptions? build() {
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
      RetirementAssumptions? fittedFor;
      while (_newestDragged != null && _newestDragged != fittedFor) {
        fittedFor = _newestDragged;
        final RetirementAssumptions responded = await _fitOffMainIsolate(
          await ref.read(retirementStartingPointProvider.future),
          LifePlan(await ref.read(lifeEventsProvider.future)),
          fittedFor!,
          ageToTryFirst: state?.retirementAge,
        );
        if (!ref.mounted || _newestDragged == null) return;
        state = responded;
      }
    } finally {
      _isSolving = false;
    }
  }
}

/// The saved retirement re-run with any assumption being dragged, so every
/// card follows the slider. Once loaded it never goes back to loading: a
/// reload after a save keeps showing the last retirement until the new
/// one is ready.
final draftedRetirementProvider = Provider<AsyncValue<Retirement>>((ref) {
  final Map<String, Object?> drafts = ref.watch(
    retirementAssumptionDraftsProvider,
  );
  final AsyncValue<Retirement> savedAsync = ref.watch(retirementProvider);
  final Retirement? saved = savedAsync.value;
  if (saved == null) return savedAsync;
  if (drafts.isEmpty) return AsyncData(saved);
  // The dragged values apply at once; the retirement age keeps the latest
  // value fitted to them, or its saved place before the first lands.
  final RetirementAssumptions drafted =
      (ref.watch(draftedFittedAssumptionsProvider) ?? saved.assumptions).merged(
        drafts,
      );
  return AsyncData(
    Retirement(
      start: saved.start,
      lifePlan: saved.lifePlan,
      assumptions: drafted,
    ),
  );
});

/// A slider's landscape around the saved assumptions. It stays put while
/// that slider is dragged, since the other assumptions hold still. Each
/// sweep re-runs dozens of retirement, so it runs on another isolate to
/// keep frames smooth.
final assumptionSweepProvider =
    FutureProvider.family<List<SweepPoint>, AssumptionSweepRange>((
      ref,
      range,
    ) async {
      final Retirement saved = await ref.watch(retirementProvider.future);
      // Only the inputs cross to the isolate, not the simulated years the
      // saved retirement has already filled in.
      final RetirementStartingPoint start = saved.start;
      final LifePlan lifePlan = saved.lifePlan;
      final RetirementAssumptions assumptions = saved.assumptions;
      return Isolate.run(
        () => AssumptionSweep(
          retirement: Retirement(
            start: start,
            lifePlan: lifePlan,
            assumptions: assumptions,
          ),
          range: range,
        ).points,
      );
    });

/// Moving traditional money to Roth against leaving it, on the saved
/// retirement. It re-runs the plan for every bracket, so it runs on another isolate and follows saves, not
/// drags: while a slider moves the chart keeps the last saved comparison.
final rothTradeoffProvider = FutureProvider<RothTradeoff>((ref) async {
  final Retirement saved = await ref.watch(retirementProvider.future);
  // Only the inputs cross to the isolate, not the simulated years the
  // saved retirement has already filled in.
  final RetirementStartingPoint start = saved.start;
  final LifePlan lifePlan = saved.lifePlan;
  final RetirementAssumptions assumptions = saved.assumptions;
  return Isolate.run(
    () => RothConversionComparison(
      Retirement(start: start, lifePlan: lifePlan, assumptions: assumptions),
    ).tradeoff,
  );
});

/// The saved scenarios, newest first, following their synced table.
final retirementScenariosProvider = StreamProvider<List<RetirementScenario>>((
  ref,
) async* {
  final RetirementScenariosRepository repository = await ref.watch(
    retirementScenariosRepositoryProvider.future,
  );
  yield* repository.watchScenarios();
});

/// Null until a retirement age can be solved. Follows saves, not drags.
final yearInPlanProvider = FutureProvider<YearInPlan?>((ref) async {
  final Retirement saved = await ref.watch(retirementProvider.future);
  final List<BankTransaction> transactions = await ref.watch(
    transactionsListProvider.future,
  );
  final List<SpendCategory> categories = await ref.watch(
    categoriesListProvider.future,
  );
  final Map<String, Account> accounts = await ref.watch(
    accountsMapProvider.future,
  );
  // Only the inputs cross to the isolate, not the simulated years the
  // saved retirement has already filled in.
  final RetirementStartingPoint start = saved.start;
  final LifePlan lifePlan = saved.lifePlan;
  final RetirementAssumptions assumptions = saved.assumptions;
  return Isolate.run(
    () => YearInPlan.of(
      Retirement(start: start, lifePlan: lifePlan, assumptions: assumptions),
      transactions: transactions,
      categories: categories,
      accounts: accounts.values.toList(),
    ),
  );
});
