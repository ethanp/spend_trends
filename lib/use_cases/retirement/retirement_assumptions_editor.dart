import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/data/repositories/retirement_settings_repository.dart';

/// Saves assumption changes (JSON-shaped keys, see
/// [RetirementAssumptions.merged]) to the synced row, which
/// [retirementAssumptionsProvider] follows.
class RetirementAssumptionsEditor(final Ref _ref) {
  Future<void> _saveTail = Future.value();

  Future<RetirementAssumptions> apply(Map<String, dynamic> changes) {
    final Future<RetirementSettingsRepository> pendingRepository = _ref.read(
      retirementSettingsRepositoryProvider.future,
    );
    final Future<RetirementAssumptions> save = _saveTail.then((_) async {
      final RetirementSettingsRepository repository = await pendingRepository;
      final updated = (await repository.loadAssumptions()).merged(changes);
      await repository.saveAssumptions(updated);
      return updated;
    });
    // The returned future surfaces each failure. The next edit can still save.
    _saveTail = save.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return save;
  }
}

final retirementAssumptionsEditorProvider =
    Provider<RetirementAssumptionsEditor>(RetirementAssumptionsEditor.new);
