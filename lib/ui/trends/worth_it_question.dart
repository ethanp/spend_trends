import 'package:clock/clock.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/spending_verdicts_repository.dart';
import 'package:finances/domain/categories/spending_verdict.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'comparison_category_breakdown.dart';

/// Asks "was it worth it?" about a category, keeps the answer, and shows what
/// I said before.
class const WorthItQuestion({
  required final String categoryId,
  required final int yearlyCents,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<WorthItQuestion> createState() => _WorthItQuestionState();
}

class _WorthItQuestionState() extends ConsumerState<WorthItQuestion> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<SpendingVerdict> answers = [
      for (final verdict
          in ref.watch(spendingVerdictsProvider).value ??
              const <SpendingVerdict>[])
        if (verdict.categoryId == widget.categoryId) verdict,
    ];
    final CalendarDay today = clock.now().calendarDay;
    final SpendingVerdict? todays = answers
        .where((verdict) => verdict.answeredOn.calendarDay == today)
        .firstOrNull;
    final SpendingVerdict? before = answers
        .where((verdict) => verdict.answeredOn.calendarDay != today)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: ELayout.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceXs,
        children: [
          Text('Was it worth it?', style: EText.cardTitle),
          if (before != null) Text(_recollection(before), style: EText.caption),
          _choices(todays),
          if (todays != null) _noteField(todays),
        ],
      ),
    );
  }

  String _recollection(SpendingVerdict verdict) {
    final String said =
        'On ${verdict.answeredOn.monthDayCaption} you said '
        '${verdict.worth.label.toLowerCase()}, at '
        '${ComparisonCategoryBreakdown.wholeDollars(verdict.yearlyCents)} '
        'a year.';
    return verdict.note == null ? said : '$said “${verdict.note}”';
  }

  Widget _choices(SpendingVerdict? todays) => Wrap(
    spacing: ELayout.spaceSm,
    children: [
      for (final worth in SpendingWorth.values)
        ChoiceChip(
          label: Text(worth.label),
          selected: todays?.worth == worth,
          onSelected: (_) => _saveAnswer(worth, todays?.note),
        ),
    ],
  );

  Widget _noteField(SpendingVerdict todays) {
    if (_note.text.isEmpty && todays.note != null) _note.text = todays.note!;
    return TextField(
      controller: _note,
      decoration: const InputDecoration(
        isDense: true,
        hintText: 'Why? Press return to keep it',
      ),
      onSubmitted: (text) =>
          _saveAnswer(todays.worth, text.trim().isEmpty ? null : text.trim()),
    );
  }

  Future<void> _saveAnswer(SpendingWorth worth, String? note) async {
    final verdict = SpendingVerdict(
      categoryId: widget.categoryId,
      worth: worth,
      note: note,
      yearlyCents: widget.yearlyCents,
      answeredOn: clock.now(),
    );
    final SpendingVerdictsRepository repository = await ref.read(
      spendingVerdictsRepositoryProvider.future,
    );
    await repository.saveVerdict(verdict);
  }
}
