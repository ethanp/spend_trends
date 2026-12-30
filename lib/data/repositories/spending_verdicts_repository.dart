import 'package:ethan_sync/ethan_sync.dart';
import 'package:finances/domain/categories/spending_verdict.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// The synced "was it worth it?" answers.
class SpendingVerdictsRepository(final PowerSyncDatabase _powerSync) {
  /// Newest first, now and after each change.
  Stream<List<SpendingVerdict>> watchVerdicts() => _powerSync
      .watch('SELECT * FROM spending_verdicts ORDER BY answered_on DESC')
      .map(
        (verdictRows) => [
          for (final verdictRow in verdictRows) _verdictFrom(verdictRow),
        ],
      );

  /// Replaces an answer for the same category given the same day.
  Future<void> saveVerdict(SpendingVerdict verdict) async {
    await _powerSync.upsert('spending_verdicts', {
      'id': verdict.id,
      'category_id': verdict.categoryId,
      'worth': verdict.worth.name,
      'note': verdict.note,
      'yearly_cents': verdict.yearlyCents,
      'answered_on': verdict.answeredOn.millisecondsSinceEpoch,
    });
  }

  static SpendingVerdict _verdictFrom(Map<String, Object?> verdictRow) =>
      SpendingVerdict(
        categoryId: verdictRow['category_id'] as String,
        worth: SpendingWorth.values.byName(verdictRow['worth'] as String),
        note: verdictRow['note'] as String?,
        yearlyCents: verdictRow['yearly_cents'] as int,
        answeredOn: DateTime.fromMillisecondsSinceEpoch(
          verdictRow['answered_on'] as int,
        ),
      );
}

final spendingVerdictsRepositoryProvider =
    FutureProvider<SpendingVerdictsRepository>((ref) async {
      final database = await ref.watch(powerSyncDatabaseProvider.future);
      return SpendingVerdictsRepository(database);
    });

final spendingVerdictsProvider = StreamProvider<List<SpendingVerdict>>((
  ref,
) async* {
  final SpendingVerdictsRepository repository = await ref.watch(
    spendingVerdictsRepositoryProvider.future,
  );
  yield* repository.watchVerdicts();
});
