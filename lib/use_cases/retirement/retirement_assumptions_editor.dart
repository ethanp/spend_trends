import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/data/repositories/retirement_settings_repository.dart';

/// Saves changes to the synced settings row, which
/// [retirementSettingsProvider] follows. Saves run one after another, each on
/// top of the one before.
class RetirementAssumptionsEditor(final Ref _ref) {
  Future<void> _saveTail = Future.value();

  /// Merges [changes] (JSON-shaped keys, see [RetirementAssumptions.merged]).
  /// The scenario in use stays the same.
  Future<RetirementAssumptions> apply(Map<String, dynamic> changes) async {
    late RetirementAssumptions updated;
    await _replace((saved) {
      updated = saved.assumptions.merged(changes);
      return RetirementSettings(
        assumptions: updated,
        scenarioInUseId: saved.scenarioInUseId,
      );
    });
    return updated;
  }

  /// Puts every assumption of [scenario] in the plan and marks it in use.
  /// Returns the settings it replaced.
  Future<RetirementSettings> switchTo(RetirementScenario scenario) => _replace(
    (saved) => RetirementSettings(
      assumptions: saved.assumptions.merged(scenario.assumptionsToRestore),
      scenarioInUseId: scenario.id,
    ),
  );

  /// Marks the scenario the plan was just saved as. The plan keeps its
  /// assumptions.
  Future<void> markInUse(String scenarioId) => _replace(
    (saved) => RetirementSettings(
      assumptions: saved.assumptions,
      scenarioInUseId: scenarioId,
    ),
  );

  Future<void> bringBack(RetirementSettings replaced) =>
      _replace((_) => replaced);

  /// Returns the settings that were saved before [change].
  Future<RetirementSettings> _replace(
    RetirementSettings Function(RetirementSettings saved) change,
  ) {
    final Future<RetirementSettingsRepository> pendingRepository = _ref.read(
      retirementSettingsRepositoryProvider.future,
    );
    final Future<RetirementSettings> save = _saveTail.then((_) async {
      final RetirementSettingsRepository repository = await pendingRepository;
      final RetirementSettings replaced = await repository.load();
      await repository.save(change(replaced));
      return replaced;
    });
    // The returned future surfaces each failure. The next edit can still save.
    _saveTail = save.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return save;
  }
}

final retirementAssumptionsEditorProvider =
    Provider<RetirementAssumptionsEditor>(RetirementAssumptionsEditor.new);
