import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/agent_api/categorization_snapshot.dart';
import 'package:spend_trends/domain/retirement/planned_retirement_age.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/data/repositories/owned_assets_repository.dart';
import 'package:spend_trends/data/repositories/retirement_settings_repository.dart';

/// The retirement read straight from the repositories. Screen
/// providers pause while their tab is hidden, so the API never reads them.
class const LiveRetirement({required final ProviderContainer container}) {
  Future<Retirement> load() async {
    final snapshot = await CategorizationSnapshot.load(container);
    final OwnedAssetsRepository ownedAssetsRepository = await container.read(
      ownedAssetsRepositoryProvider.future,
    );
    final RetirementSettingsRepository settingsRepository = await container
        .read(retirementSettingsRepositoryProvider.future);
    final LifeEventsRepository lifeEventsRepository = await container.read(
      lifeEventsRepositoryProvider.future,
    );
    final Retirement saved = Retirement.fromLiveData(
      today: DateTime.now(),
      assumptions: await settingsRepository.loadAssumptions(),
      accounts: snapshot.accounts,
      ownedAssets: await ownedAssetsRepository.listWithValuations(),
      transactions: snapshot.transactions,
      categories: snapshot.categories,
      lifeEvents: await lifeEventsRepository.listNewestFirst(),
    );
    return Retirement(
      start: saved.start,
      lifePlan: saved.lifePlan,
      assumptions: PlannedRetirementAge(
        start: saved.start,
        lifePlan: saved.lifePlan,
        assumptions: saved.assumptions,
      ).fittedAssumptions,
    );
  }
}
