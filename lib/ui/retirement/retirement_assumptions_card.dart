import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/domain/taxes/filing_status.dart';
import 'package:spend_trends/use_cases/retirement/retirement_assumptions_editor.dart';
import 'package:spend_trends/ui/widgets/app_date_picker.dart';

import 'assumption_slider.dart';
import 'residence_sequencer.dart';

/// Retirement assumptions as sliders and switches, in groups. Dragging
/// re-runs the retirement on every frame; under each slider, a line shows
/// the result across its range.
class const RetirementAssumptionsCard({required final Retirement retirement})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Map<String, AssumptionSlider> sliderByKey = {
      for (final slider in _sliders()) slider.range.assumptionKey: slider,
    };
    ELabeledControlRow sliderRow(String assumptionKey) =>
        sliderByKey[assumptionKey]!.rowFor(retirement);
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceMd,
        children: [
          const ECardHeader(
            title: 'Assumptions',
            bullets: [
              'Today’s dollars.',
              'Retirement age is worked out: the earliest age your money '
                  'lasts, whatever you set below.',
              'The line under each slider is the retirement age across its '
                  'range.',
              'Jobs, homes, and children come from Life events; Residences '
                  'try rentals and homes without adding them there.',
              'Taxes are 2026 federal brackets. Before 65 you buy a '
                  'marketplace plan and get its premium credit.',
            ],
          ),
          ELabeledControlTable(
            sections: [
              ELabeledControlSection(
                title: 'You',
                rows: [
                  _birthDateRow(context, ref),
                  _filingJointlyRow(ref),
                  sliderRow('retirementAge'),
                  sliderRow('endAge'),
                ],
              ),
              ELabeledControlSection(
                title: 'Money',
                rows: [
                  sliderRow('spendingOverrideAnnualDollars'),
                  sliderRow('socialSecurityMonthlyDollars'),
                  sliderRow('marketplacePremiumMonthlyDollars'),
                ],
              ),
              ELabeledControlSection(
                title: 'Markets',
                rows: [
                  sliderRow('realReturnPercent'),
                  sliderRow('inflationPercent'),
                ],
              ),
            ],
          ),
          ResidenceSequencer(retirement: retirement),
        ],
      ),
    );
  }

  /// Opens a calendar (starting on the year grid); saves the pick.
  ELabeledControlRow _birthDateRow(BuildContext context, WidgetRef ref) {
    final DateTime? birthDate = retirement.assumptions.birthDate;
    return ELabeledControlRow.trailing(
      label: 'Birth date',
      child: TextButton.icon(
        onPressed: () => _pickBirthDate(context, ref, birthDate),
        icon: const Icon(Icons.calendar_today, size: 14),
        label: Text(
          birthDate == null ? 'Set' : DateFormat.yMMMd().format(birthDate),
          style: EText.caption.copyWith(color: EColors.textPrimary),
        ),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceSm),
        ),
      ),
    );
  }

  Future<void> _pickBirthDate(
    BuildContext context,
    WidgetRef ref,
    DateTime? birthDate,
  ) async {
    final RetirementAssumptionsEditor editor = ref.read(
      retirementAssumptionsEditorProvider,
    );
    final DateTime? picked = await pickAppDate(
      context,
      initialDate: birthDate ?? DateTime(DateTime.now().year - 35),
      minimumDate: DateTime(1920),
      maximumDate: DateTime.now(),
      initialMode: DatePickerMode.year,
    );
    if (picked == null || picked == birthDate) return;
    await editor.apply({'birthDate': picked.dayKey});
  }

  /// Files single, or jointly with the jointly brackets and deduction.
  ELabeledControlRow _filingJointlyRow(WidgetRef ref) {
    return ELabeledControlRow.toggle(
      label: FilingStatus.marriedFilingJointly.label,
      value:
          retirement.assumptions.filingStatus ==
          FilingStatus.marriedFilingJointly,
      onChanged: (filesJointly) =>
          ref.read(retirementAssumptionsEditorProvider).apply({
            'filingStatus':
                (filesJointly
                        ? FilingStatus.marriedFilingJointly
                        : FilingStatus.single)
                    .name,
          }),
    );
  }

  List<AssumptionSlider> _sliders() => [
    AssumptionSlider(
      label: 'Planned retirement age',
      range: AssumptionSweepRange.retirementAge,
      caption: (value) => '${value.round()}',
    ),
    AssumptionSlider(
      label: 'Non-housing spending',
      range: AssumptionSweepRange.nonHousingSpending,
      actualValue: retirement.start.nonHousingSpendingAnnual,
      caption: (value) =>
          '${formatCentsWholeDollars((value * 100).round())}/yr',
    ),
    AssumptionSlider(
      label: 'Real return',
      range: AssumptionSweepRange.realReturn,
      caption: (value) => '${value.toStringAsFixed(1)}%',
    ),
    AssumptionSlider(
      label: 'Inflation',
      range: AssumptionSweepRange.inflation,
      caption: (value) => '${value.toStringAsFixed(1)}%',
    ),
    AssumptionSlider(
      label: 'Marketplace plan, one adult today',
      range: AssumptionSweepRange.marketplacePremium,
      caption: (value) =>
          '${formatCentsWholeDollars((value * 100).round())}/mo',
    ),
    AssumptionSlider(
      label: 'Social Security from 62',
      range: AssumptionSweepRange.socialSecurity,
      caption: (value) =>
          '${formatCentsWholeDollars((value * 100).round())}/mo',
    ),
    AssumptionSlider(
      label: 'Plan through age',
      range: AssumptionSweepRange.planThroughAge,
      caption: (value) => '${value.round()}',
    ),
  ];
}
