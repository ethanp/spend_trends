import 'dart:convert';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';

/// The single synced row of the saved plan.
class RetirementSettingsRepository(final PowerSyncDatabase _powerSync) {
  static const _settingsQuery =
      'SELECT settings_json FROM retirement_settings WHERE id = ?';

  /// The saved plan, or the defaults before anything is saved.
  Future<RetirementSettings> load() async => _settingsFrom(
    await _powerSync.getOptional(_settingsQuery, [
      RetirementAssumptions.settingsId,
    ]),
  );

  /// [load] now and after each change to the row, whether saved here or
  /// synced from another device; repeats of the same values are skipped.
  Stream<RetirementSettings> watch() => _powerSync
      .watch(_settingsQuery, parameters: [RetirementAssumptions.settingsId])
      .map((rows) => _settingsFrom(rows.firstOrNull))
      .distinct();

  static RetirementSettings _settingsFrom(Map<String, Object?>? row) {
    if (row == null) return const RetirementSettings();
    return RetirementSettings.fromJson(
      jsonDecode(row['settings_json'] as String) as Map<String, dynamic>,
    );
  }

  Future<void> save(RetirementSettings settings) async {
    await _powerSync.upsert('retirement_settings', {
      'id': RetirementAssumptions.settingsId,
      'settings_json': jsonEncode(settings.toJson()),
    });
  }
}

final retirementSettingsRepositoryProvider =
    FutureProvider<RetirementSettingsRepository>((ref) async {
      final database = await ref.watch(powerSyncDatabaseProvider.future);
      return RetirementSettingsRepository(database);
    });
