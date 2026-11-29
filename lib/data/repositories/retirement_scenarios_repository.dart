import 'dart:convert';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_scenario.dart';

/// The synced saved retirement scenarios.
class RetirementScenariosRepository(final PowerSyncDatabase _powerSync) {
  /// Newest first, now and after each change, whether made here or synced
  /// from another device.
  Stream<List<RetirementScenario>> watchScenarios() => _powerSync
      .watch('SELECT * FROM retirement_scenarios ORDER BY saved_on DESC')
      .map(
        (scenarioRows) => [
          for (final scenarioRow in scenarioRows) _scenarioFrom(scenarioRow),
        ],
      );

  /// Replaces the scenario with the same id.
  Future<void> saveScenario(RetirementScenario scenario) async {
    await _powerSync.upsert('retirement_scenarios', {
      'id': scenario.id,
      'note': scenario.note,
      'fire_age': scenario.fireAge,
      'assumptions_json': jsonEncode(scenario.assumptions.toJson()),
      'saved_on': scenario.savedOn.millisecondsSinceEpoch,
    });
  }

  Future<void> deleteScenario(String scenarioId) async {
    await _powerSync.execute('DELETE FROM retirement_scenarios WHERE id = ?', [
      scenarioId,
    ]);
  }

  static RetirementScenario _scenarioFrom(Map<String, Object?> scenarioRow) =>
      RetirementScenario(
        id: scenarioRow['id'] as String,
        note: scenarioRow['note'] as String,
        fireAge: scenarioRow['fire_age'] as int?,
        assumptions: RetirementAssumptions.fromJson(
          jsonDecode(scenarioRow['assumptions_json'] as String)
              as Map<String, dynamic>,
        ),
        savedOn: DateTime.fromMillisecondsSinceEpoch(
          scenarioRow['saved_on'] as int,
        ),
      );
}

final retirementScenariosRepositoryProvider =
    FutureProvider<RetirementScenariosRepository>((ref) async {
      final database = await ref.watch(powerSyncDatabaseProvider.future);
      return RetirementScenariosRepository(database);
    });
