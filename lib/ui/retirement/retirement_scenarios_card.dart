import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/use_cases/retirement/retirement_assumptions_editor.dart';
import 'package:uuid/uuid.dart';

import 'retirement_providers.dart';
import 'retirement_scenario_tile.dart';
import 'spending_options_table.dart';
import 'spending_preview_screen.dart';

/// Saves the assumptions on screen under a note, lists the saved scenarios,
/// and puts one back into the retirement.
class const RetirementScenariosCard({required final Retirement retirement})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<RetirementScenariosCard> createState() =>
      _RetirementScenariosCardState();
}

class _RetirementScenariosCardState()
    extends ConsumerState<RetirementScenariosCard> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<RetirementScenario> scenarios =
        ref.watch(retirementScenariosProvider).value ?? const [];
    return ECard(
      kind: ESurfaceKind.row,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceSm,
        children: [
          const ECardHeader(
            title: 'Scenarios',
            bullets: [
              'Save assumptions under a note. Tap a scenario to restore '
                  'its assumptions with today’s balances.',
            ],
          ),
          if (widget.retirement.years.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () =>
                    SpendingPreviewScreen.show(context, label: 'Travel'),
                child: const Text('Preview a spending change'),
              ),
            ),
          for (final change in widget.retirement.assumptions.spendingChanges)
            Text(change.schedule, style: EText.body.small),
          if (widget.retirement.assumptions.spendingChanges.isNotEmpty)
            TextButton(
              onPressed: () => ref
                  .read(retirementAssumptionsEditorProvider)
                  .apply({'spendingChanges': []}),
              child: const Text('Clear spending changes from Plan'),
            ),
          _noteRow(),
          for (final scenario in scenarios)
            RetirementScenarioTile(
              key: ValueKey(scenario.id),
              scenario: scenario,
              onRecalled: () => ref
                  .read(retirementAssumptionsEditorProvider)
                  .apply(scenario.assumptionsToRestore),
              onDeleted: () async {
                final RetirementScenariosRepository repository = await ref.read(
                  retirementScenariosRepositoryProvider.future,
                );
                await repository.deleteScenario(scenario.id);
              },
            ),
        ],
      ),
    );
  }

  Widget _noteRow() {
    return Row(
      spacing: ELayout.spaceSm,
      children: [
        Expanded(
          child: TextField(
            controller: _noteController,
            style: EText.body.small,
            decoration: EInput.filled(
              hintText: 'Note, e.g. sell house in 2030',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: ELayout.spaceSm,
                vertical: ELayout.spaceXs + 2,
              ),
            ),
            onSubmitted: (_) => _saveScenario(),
          ),
        ),
        TextButton(
          onPressed: _saveScenario,
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          child: const Text('Save'),
        ),
      ],
    );
  }

  Future<void> _saveScenario() async {
    if (_noteController.text.trim().isEmpty) return;
    final RetirementScenario scenario = RetirementScenario.fromRetirement(
      id: const Uuid().v4(),
      note: _noteController.text,
      retirement: widget.retirement,
      savedOn: DateTime.now(),
    );
    final RetirementScenariosRepository repository = await ref.read(
      retirementScenariosRepositoryProvider.future,
    );
    await repository.saveScenario(scenario);
    if (mounted) _noteController.clear();
  }
}
