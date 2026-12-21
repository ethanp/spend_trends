import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'spending_comparison_provider.dart';

final exploreComparisonSelectionProvider =
    NotifierProvider<ExploreComparisonSelection, SelectedSpendingCategory?>(
      ExploreComparisonSelection.new,
    );

/// A null ID denotes Uncategorized. A null selection denotes all categories.
class const SelectedSpendingCategory(final String? id);

class ExploreComparisonSelection() extends Notifier<SelectedSpendingCategory?> {
  @override
  SelectedSpendingCategory? build() => null;

  void clearCategory() => state = null;

  void selectCategory(String? id) => state = SelectedSpendingCategory(id);

  void selectEvent(LifeEvent event, {int days = 365}) {
    ref
        .read(comparisonPeriodsProvider.notifier)
        .select(
          ComparisonPeriods.around(
            event,
            days: days,
            today: ref.read(comparisonThroughProvider),
          ),
        );
  }
}
