import 'package:clock/clock.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/domain/retirement/assumption_sweep.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/spending_preview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

extension SpendingSchedule on PlannedSpending {
  String get schedule => recurring
      ? '$label · ${formatCents(annualCents)}/year from $firstYear'
      : '$label · ${formatCents(annualCents)} in $firstYear only';
}

class const SpendingOptionsTable({required final SpendingPreview preview})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<SpendingOptionsTable> createState() =>
      _SpendingOptionsTableState();
}

class _SpendingOptionsTableState() extends ConsumerState<SpendingOptionsTable> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final Retirement recurring = widget.preview.recurring;
    final Retirement once = widget.preview.once;
    final List<Retirement> plans = [widget.preview.baseline, recurring, once];
    final (String recurringName, String onceName) = _choiceNames;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ELayout.spaceSm,
      children: [
        LayoutBuilder(
          builder: (_, constraints) => _comparison(
            plans,
            columns: ['Baseline', recurringName, onceName],
            narrow: constraints.maxWidth < 480 * ELayout.typeScale,
          ),
        ),
        Text(
          plans.every((plan) => plan.canRetire)
              ? 'Retirement age is the last year of work. Liquid savings exclude home equity and college funds.'
              : 'When no age works, the shortfall shows the first negative liquid balance even after planning to work through age ${AssumptionSweepRange.retirementAge.max.round()}.',
          style: EText.caption,
        ),
        Wrap(
          spacing: ELayout.spaceSm,
          children: [
            _saveButton(recurringName, recurring),
            _saveButton(onceName, once),
          ],
        ),
        Text(
          'Saving adds a scenario to Plan. Restore it there to change the baseline.',
          style: EText.caption,
        ),
      ],
    );
  }

  /// A category preview swaps one yearly rate for another, so nothing in it
  /// happens "once".
  (String, String) get _choiceNames => widget.preview.category == null
      ? ('Recurring', 'Once')
      : ('Later rate', 'Earlier rate');

  Widget _comparison(
    List<Retirement> plans, {
    required List<String> columns,
    required bool narrow,
  }) {
    final int firstYear = widget.preview.baseline.years.first.year;
    final int endAge = widget.preview.baseline.assumptions.endAge;
    Widget figures(String label, String Function(Retirement) amount) =>
        _figures(label, plans.mapL(amount), narrow: narrow);
    String lifestyle(Retirement plan, int year) =>
        formatCents((plan.lifestyleIn(year) * 100).round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ELayout.spaceSm,
      children: [
        _figures('', columns, narrow: narrow),
        const Divider(height: 1),
        _figures(
          'Retirement age',
          plans.mapL(
            (plan) => plan.earliestRetirementAge?.toString() ?? 'No age works',
          ),
          narrow: narrow,
          prominent: true,
        ),
        figures('First shortfall', _firstShortfall),
        figures(
          'Non-housing · $firstYear',
          (plan) => lifestyle(plan, firstYear),
        ),
        if (widget.preview.baseline.years.length > 1)
          figures(
            'Non-housing · ${firstYear + 1}',
            (plan) => lifestyle(plan, firstYear + 1),
          ),
        figures(
          'Housing · $firstYear',
          (plan) => formatCents((plan.years.first.housing * 100).round()),
        ),
        figures('Liquid at $endAge', (plan) {
          if (!plan.canRetire) return '—';
          final RetirementYear last = plan
              .yearsRetiringAt(plan.earliestRetirementAge!)
              .last;
          return formatCentsWholeDollars((last.liquid * 100).round());
        }),
        const Divider(height: 1),
      ],
    );
  }

  String _firstShortfall(Retirement plan) {
    if (plan.canRetire) return 'None';
    final RetirementYear? shortfall = plan.firstShortfallYear;
    if (shortfall == null) return '—';
    return '${shortfall.year}\n${formatCents((-shortfall.liquid * 100).round())} short';
  }

  Widget _figures(
    String label,
    List<String> amounts, {
    required bool narrow,
    bool prominent = false,
  }) {
    final TextStyle style =
        (prominent ? EText.headline.small : EText.body.small).copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    final heading = Text(label, style: EText.caption);
    final figures = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!narrow) Expanded(flex: 4, child: heading),
        for (final amount in amounts)
          Expanded(
            flex: 3,
            child: Text(
              amount,
              style: style,
              textAlign: narrow ? TextAlign.center : TextAlign.right,
            ),
          ),
      ],
    );
    if (!narrow || label.isEmpty) return figures;
    return Column(children: [heading, figures]);
  }

  Widget _saveButton(String name, Retirement option) => OutlinedButton(
    onPressed: _saving ? null : () => _saveScenario(name, option),
    child: Text('Save ${name.toLowerCase()}'),
  );

  Future<void> _saveScenario(String name, Retirement option) async {
    setState(() => _saving = true);
    try {
      final RetirementScenario scenario = RetirementScenario.fromRetirement(
        id: const Uuid().v4(),
        note: widget.preview.category != null
            ? '$name · ${widget.preview.label} · ${formatCents((option.baseNonHousingSpendingAnnual * 100).round())}/yr non-housing'
            : '$name · ${widget.preview.label} · ${formatCents(widget.preview.annualChangeCents)} in ${option.years.first.year}',
        retirement: option,
        savedOn: clock.now(),
      );
      final RetirementScenariosRepository repository = await ref.read(
        retirementScenariosRepositoryProvider.future,
      );
      await repository.saveScenario(scenario);
      if (mounted) context.textSnackBar('Saved to Plan scenarios.');
    } catch (error) {
      if (mounted) context.textSnackBar('Could not save scenario. $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
