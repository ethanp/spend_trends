import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';

import 'retirement_providers.dart';

/// Top-bar card with the age and year the retirement says you can FIRE,
/// following assumptions as they are dragged or saved.
class const FireOutlookCard() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Retirement? retirement = ref.watch(draftedRetirementProvider).value;
    if (retirement == null) return const SizedBox.shrink();
    final int? earliest = retirement.earliestRetirementAge;
    if (retirement.currentAge == null) {
      return _outlookPlate(
        labelColor: EColors.textMuted,
        outlook: Text('Set birth date', style: _outlookNoteStyle),
      );
    }
    if (earliest == null) {
      return _savingsRunOutPlate(retirement);
    }
    return _outlookPlate(
      labelColor: EColors.textMuted,
      outlook: _ageAndYear(earliest, retirement.earliestRetirementYear!),
      endNetWorth: _endNetWorth(retirement),
    );
  }

  /// No retirement age lasts, so the useful date is when you run out of
  /// cash: liquid net worth (home equity and the 529 left out) first goes
  /// negative.
  Widget _savingsRunOutPlate(Retirement retirement) {
    final RetirementYear? shortfall = retirement.firstShortfallYear;
    return _outlookPlate(
      label: 'RUN OUT OF CASH',
      labelColor: EColors.warning,
      outlook: shortfall == null
          ? Text(
              'Not before ${retirement.assumptions.endAge}',
              style: _outlookNoteStyle,
            )
          : _ageAndYear(shortfall.age, shortfall.year),
      endNetWorth: _endNetWorth(retirement),
    );
  }

  /// Net worth (liquid savings, 529, and home equity) in the plan's last
  /// year, in today's dollars; null without simulated years.
  Widget? _endNetWorth(Retirement retirement) {
    final RetirementYear? lastYear = retirement.years.lastOrNull;
    if (lastYear == null) return null;
    return Text(
      '${formatCentsWholeDollars((lastYear.netWorth * 100).round())} '
      'net worth at ${lastYear.age}',
      style: EText.label.small.copyWith(color: EColors.textMuted),
    );
  }

  Widget _outlookPlate({
    String label = 'FIRE AT THIS RATE',
    required Color labelColor,
    required Widget outlook,
    Widget? endNetWorth,
  }) {
    return ESurface(
      kind: ESurfaceKind.tinted,
      accent: EColors.textMuted,
      padding: const EdgeInsets.fromLTRB(
        ELayout.spaceMd,
        ELayout.spaceXs + 2,
        ELayout.spaceMd,
        ELayout.spaceXs + 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: EText.label.small.copyWith(
              color: labelColor,
              fontSize: ELayout.typeSize(9.5),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 2),
          outlook,
          ?endNetWorth,
        ],
      ),
    );
  }

  Widget _ageAndYear(int age, int year) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$age',
            style: EText.section.copyWith(
              fontSize: ELayout.typeSize(20),
              fontWeight: FontWeight.w700,
              height: 1.05,
              letterSpacing: -0.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text: 'yo',
            style: EText.caption.copyWith(color: EColors.textMuted),
          ),
          TextSpan(
            text: '  in $year',
            style: EText.body.small.copyWith(
              color: EColors.textSecondary,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  TextStyle get _outlookNoteStyle => EText.body.small.copyWith(
    color: EColors.textSecondary,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
}
