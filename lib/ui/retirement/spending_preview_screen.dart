import 'dart:isolate';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/spending_preview.dart';
import 'package:finances/domain/trends/spending_comparison.dart';
import 'package:finances/ui/trends/comparison_date_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'retirement_providers.dart';
import 'spending_options_table.dart';

final extraWorkingYearsProvider = FutureProvider.autoDispose
    .family<TwoMoreWorkingYears?, Retirement>(
      (ref, baseline) =>
          Isolate.run(() => TwoMoreWorkingYears.estimate(baseline)),
    );

/// A pushed route keeps the original Explore selection and scroll position.
/// The preview reads the saved retirement, never the live slider drafts.
class const SpendingPreviewScreen({
  required final String label,
  final CategoryChange? category,
}) extends ConsumerWidget {
  static Future<void> show(
    BuildContext context, {
    required String label,
    CategoryChange? category,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SpendingPreviewScreen(label: label, category: category),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: EColors.background,
    appBar: EAppHeader(
      eyebrow: 'PLAN',
      title: 'Spending preview',
      automaticallyImplyLeading: false,
      actions: [
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: const Text('Cancel'),
        ),
      ],
    ),
    body: SafeArea(
      child: ref
          .watch(retirementProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => ELoadErrorView(
              screenName: 'Plan',
              error: error,
              stackTrace: stackTrace,
            ),
            data: _preview,
          ),
    ),
  );

  Widget _preview(Retirement baseline) {
    if (baseline.start.treatmentByAccountId.isEmpty &&
        baseline.start.balanceByTreatment.values.every(
          (balance) => balance == 0,
        )) {
      return Center(
        child: Text(
          'Add an account in Banks to preview a plan.',
          style: EText.body.medium,
        ),
      );
    }
    if (baseline.years.isEmpty) {
      return Center(
        child: Padding(
          padding: ELayout.pagePadding,
          child: Text(
            baseline.currentAge == null
                ? 'Set your birth date in Plan to preview retirement.'
                : 'Extend the end age in Plan to include a future year.',
            style: EText.body.medium,
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: SingleChildScrollView(
          padding: ELayout.pagePadding,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: _BudgetChoices(
            baseline: baseline,
            label: label,
            category: category,
          ),
        ),
      ),
    );
  }
}

class const _BudgetChoices({
  required final Retirement baseline,
  required final String label,
  required final CategoryChange? category,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<_BudgetChoices> createState() => _BudgetChoicesState();
}

class _BudgetChoicesState() extends ConsumerState<_BudgetChoices> {
  static const _maxMonthlyCents = 999999999;

  final _monthlyAmount = TextEditingController(text: '500');
  bool _custom = false;

  @override
  void dispose() {
    _monthlyAmount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CategoryChange? category = widget.category;
    final String? reason = category == null
        ? null
        : SpendingPreview.unavailableReason(category);
    final SpendingPreview? preview =
        !_custom && category != null && reason == null
        ? SpendingPreview.category(
            baseline: widget.baseline,
            category: category,
          )
        : _extraSpending();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ELayout.spaceMd,
      children: [
        if (category != null) ...[
          if (!_custom || reason != null) _categoryRates(category, reason),
          if (reason == null)
            Wrap(
              spacing: ELayout.spaceSm,
              children: [
                ChoiceChip(
                  label: Text(
                    _custom ? category.name : 'Compare rates',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: !_custom,
                  onSelected: (_) => setState(() => _custom = false),
                ),
                ChoiceChip(
                  label: const Text('Extra travel'),
                  selected: _custom,
                  onSelected: (_) => setState(() => _custom = true),
                ),
              ],
            ),
        ],
        if (_custom || category == null || reason != null) _extraExpense(),
        if (preview != null) ...[
          _timing(preview),
          SpendingOptionsTable(preview: preview),
        ],
        const Divider(height: 1),
        _workingLonger(),
        const Divider(height: 1),
        _assumptions(),
      ],
    );
  }

  SpendingPreview? _extraSpending() {
    final int? monthlyCents = centsFromDollarText(_monthlyAmount.text);
    if (monthlyCents == null ||
        monthlyCents < 0 ||
        monthlyCents > _maxMonthlyCents) {
      return null;
    }
    return SpendingPreview.extra(
      baseline: widget.baseline,
      label: widget.category == null ? widget.label : 'Travel',
      annualChangeCents: monthlyCents * 12,
    );
  }

  Widget _categoryRates(CategoryChange category, String? reason) {
    String periodRate(String label, CategorySpending costs) =>
        '$label · ${ComparisonDates.caption(costs.period)} · '
        '${formatCents(costs.annualLifestyleCents)}/yr';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ELayout.spaceXs,
      children: [
        Text(category.name, style: EText.section),
        if (reason == null) ...[
          Text(periodRate('Earlier', category.earlier), style: EText.caption),
          Text(periodRate('Later', category.later), style: EText.caption),
          Text(
            'Both options use the last 365 days of non-housing costs, replacing '
            '${formatCents(widget.baseline.start.nonHousingCentsByCategoryId[category.categoryId] ?? 0)} '
            'of ${category.name} with the chosen annual rate.',
            style: EText.body.small,
          ),
        ] else
          Text(
            '$reason Try an independent expense below.',
            style: EText.body.small,
          ),
      ],
    );
  }

  Widget _extraExpense() => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: ELayout.spaceMd,
    runSpacing: ELayout.spaceSm,
    children: [
      Text(
        'Extra ${widget.category == null ? widget.label.toLowerCase() : 'travel'} each month',
        style: EText.section,
      ),
      SizedBox(
        width: 142,
        child: TextField(
          controller: _monthlyAmount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: EText.body.medium,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixText: r'$ ',
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
      ),
      if (_extraSpending() == null)
        Text(
          'Enter 0 to ${formatCents(_maxMonthlyCents)}.',
          style: EText.caption,
        ),
    ],
  );

  Widget _timing(SpendingPreview preview) {
    final int first = widget.baseline.years.first.year;
    final int last = widget.baseline.years.last.year;
    final String monthly = formatCents(
      (preview.annualChangeCents / 12).round(),
    );
    final String annual = formatCents(preview.annualChangeCents);
    return Text(
      preview.category == null
          ? 'Recurring adds $annual a year from $first through $last. Once adds $annual in $first only.'
          : 'The difference is $annual a year, or $monthly a month, in every year from $first to $last.',
      style: EText.body.small,
    );
  }

  Widget _workingLonger() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ELayout.spaceSm,
    children: [
      Text('What if I work two more years?', style: EText.section),
      ref
          .watch(extraWorkingYearsProvider(widget.baseline))
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text('Could not estimate spending. $error'),
            data: (estimate) {
              if (estimate == null) {
                return Text(
                  'No feasible pair of retirement ages two years apart before the plan ends.',
                  style: EText.body.small,
                );
              }
              return _monthlyLimits(estimate);
            },
          ),
    ],
  );

  Widget _monthlyLimits(TwoMoreWorkingYears estimate) {
    final String difference = formatCents(
      (estimate.extraMonthlyLater - estimate.extraMonthlyNow) * 100,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'From ${widget.baseline.years.first.year}, the saved plan can support an extra '
          '${formatCents(estimate.extraMonthlyNow * 100)}/month if you work through age '
          '${estimate.retirementAge}, or ${formatCents(estimate.extraMonthlyLater * 100)}/month '
          'through ${estimate.retirementAge + 2}. The difference is $difference/month.',
          style: EText.body.small,
        ),
        TextButton(
          onPressed: () {
            setState(() {
              _custom = true;
              _monthlyAmount.text = estimate.extraMonthlyLater.toString();
            });
            Scrollable.ensureVisible(context);
          },
          child: const Text('Try the higher budget'),
        ),
      ],
    );
  }

  Widget _assumptions() {
    final Retirement plan = widget.baseline;
    final String live = formatCents(
      (plan.start.nonHousingSpendingAnnual * 100).round(),
    );
    final num? override = plan.assumptions.spendingOverrideAnnualDollars;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ELayout.spaceSm,
      children: [
        Text('What Plan includes', style: EText.section),
        Text(
          'Non-housing costs over 365 days total $live, including unclassified spending, '
          'net of refunds. Left-out costs, transfers and investments stay out. '
          '${override == null ? 'This is the annual base.' : 'The saved override replaces this entire amount with ${formatCents((override * 100).round())} a year.'}',
          style: EText.body.small,
        ),
        for (final change in plan.assumptions.spendingChanges)
          Text(change.schedule, style: EText.body.small),
        Text(
          'Moves scale the base before fixed dollar changes. '
          'Housing, child costs and modeled health premiums are separate. '
          'Calculations use today’s dollars, balances, income assumptions and life events. '
          'Past balances and past plan settings cannot be reconstructed here.',
          style: EText.caption,
        ),
      ],
    );
  }
}

/// Plan's main action: try a change to spending before saving anything.
class const PreviewSpendingChangeButton() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: () => SpendingPreviewScreen.show(context, label: 'Travel'),
    child: const Text('Preview a spending change'),
  );
}
