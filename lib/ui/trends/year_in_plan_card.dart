import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/year_in_plan.dart';
import 'package:finances/ui/retirement/retirement_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'comparison_category_breakdown.dart';

/// Ties the year columns to the plan: was this year enough, and what would
/// change the FIRE age.
class const YearInPlanCard() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final YearInPlan? year = ref.watch(yearInPlanProvider).value;
    if (year == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: ELayout.spaceXl),
      child: ECard(
        kind: ESurfaceKind.row,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ELayout.spaceXs,
          children: [
            const ECardHeader(title: 'What this year means for the plan'),
            for (final String sentence in _sentences(year))
              Text(sentence, style: EText.body.medium),
          ],
        ),
      ),
    );
  }

  List<String> _sentences(YearInPlan year) {
    final int? age = year.fireAge;
    if (age == null) {
      return const [
        'At this year’s rate the money runs out, whatever the retirement age.',
      ];
    }
    return [
      'At this year’s rate work can become optional at $age.',
      if (year.fireAgeOnYearBefore case final int before)
        _againstYearBefore(age, before),
      if (year.spendingRoomDollars case final int room)
        '${ComparisonCategoryBreakdown.wholeDollars(room * 100)} more spending a year would still allow $age.',
      if (year.cutForAYearSoonerDollars case final int cut)
        '${ComparisonCategoryBreakdown.wholeDollars(cut * 100)} less a year would make it ${age - 1}.',
    ];
  }

  String _againstYearBefore(int age, int before) {
    if (age == before) {
      return 'The year before’s pay and spending would give the same age.';
    }
    final int years = (before - age).abs();
    return 'That is $years ${years == 1 ? 'year' : 'years'} '
        '${age < before ? 'sooner' : 'later'} than on the year before’s pay '
        'and spending.';
  }
}
