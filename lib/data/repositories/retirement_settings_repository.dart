import 'dart:convert';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';

/// The single synced row of retirement assumptions.
class RetirementSettingsRepository(final PowerSyncDatabase _powerSync) {
  static const _settingsQuery =
      'SELECT settings_json FROM retirement_settings WHERE id = ?';

  /// Saved assumptions, or the defaults before anything is saved.
  Future<RetirementAssumptions> loadAssumptions() async => _assumptionsFrom(
    await _powerSync.getOptional(_settingsQuery, [
      RetirementAssumptions.settingsId,
    ]),
  );

  /// [loadAssumptions] now and after each change to the row, whether saved
  /// here or synced from another device; repeats of the same values are
  /// skipped.
  Stream<RetirementAssumptions> watchAssumptions() => _powerSync
      .watch(_settingsQuery, parameters: [RetirementAssumptions.settingsId])
      .map((rows) => _assumptionsFrom(rows.firstOrNull))
      .distinct();

  static RetirementAssumptions _assumptionsFrom(Map<String, Object?>? row) {
    if (row == null) return const RetirementAssumptions();
    return RetirementAssumptions.fromJson(
      jsonDecode(row['settings_json'] as String) as Map<String, dynamic>,
    );
  }

  Future<void> saveAssumptions(RetirementAssumptions assumptions) async {
    await _powerSync.upsert('retirement_settings', {
      'id': RetirementAssumptions.settingsId,
      'settings_json': jsonEncode(assumptions.toJson()),
    });
  }
}

final retirementSettingsRepositoryProvider =
    FutureProvider<RetirementSettingsRepository>((ref) async {
      final database = await ref.watch(powerSyncDatabaseProvider.future);
      return RetirementSettingsRepository(database);
    });
