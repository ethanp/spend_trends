import 'package:clock/clock.dart';
import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:finances/data/repositories/retirement_scenarios_repository.dart';
import 'package:finances/domain/retirement/retirement.dart';
import 'package:finances/domain/retirement/retirement_assumptions.dart';
import 'package:finances/domain/retirement/retirement_scenario.dart';
import 'package:finances/domain/retirement/retirement_settings.dart';
import 'package:finances/use_cases/retirement/retirement_assumptions_editor.dart';
import 'package:uuid/uuid.dart';

import 'retirement_providers.dart';

/// The saved scenarios, which one the plan started from, and what changed
/// since. Switches, undoes, saves, renames and deletes.
class const ScenarioBar({
  required final Retirement retirement,

  /// Space left and right of the controls, inside the bar's background.
  required final double sidePadding,
}) extends ConsumerStatefulWidget {
  @override
  ConsumerState<ScenarioBar> createState() => _ScenarioBarState();
}

enum _SaveChoice() {
  update,
  saveAsNew,
}

enum _ScenarioAction() {
  rename,
  delete,
}

/// Unsaved changes that a switch or an undo replaced.
class const _DroppedChanges({
  required final RetirementSettings replaced,
  required final String caption,
});

class _ScenarioBarState() extends ConsumerState<ScenarioBar> {
  /// Two rows and the menu's own padding, so a menu opens above its button
  /// instead of over the tab bar.
  static const _menuRise = Offset(
    0,
    -(2 * kMinInteractiveDimension + 2 * ELayout.spaceSm + ELayout.spaceXs),
  );

  /// Offered back until the plan changes again.
  _DroppedChanges? _dropped;

  @override
  Widget build(BuildContext context) {
    final RetirementSettings? saved = ref
        .watch(retirementSettingsProvider)
        .value;
    final List<RetirementScenario>? scenarios = ref
        .watch(retirementScenariosProvider)
        .value;
    if (saved == null || scenarios == null) return const SizedBox.shrink();
    final RetirementAssumptions planned = saved.assumptions.merged(
      ref.watch(retirementAssumptionDraftsProvider),
    );
    final RetirementScenario? inUse = _scenarioInUse(saved, scenarios);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: EColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ELayout.radiusLg),
        ),
        border: Border(top: BorderSide(color: EColors.accentGlow)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: widget.sidePadding,
          vertical: ELayout.spaceSm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ELayout.spaceXs,
          children: [
            if (scenarios.isNotEmpty) _scenarioChips(scenarios, inUse),
            _planAgainstScenario(planned, inUse),
          ],
        ),
      ),
    );
  }

  /// The one last switched to or saved. Without one, a scenario that holds
  /// exactly this plan.
  RetirementScenario? _scenarioInUse(
    RetirementSettings saved,
    List<RetirementScenario> scenarios,
  ) =>
      scenarios
          .where((scenario) => scenario.id == saved.scenarioInUseId)
          .firstOrNull ??
      scenarios
          .where(
            (scenario) =>
                saved.assumptions.changesFrom(scenario.assumptions) == 0,
          )
          .firstOrNull;

  Widget _scenarioChips(
    List<RetirementScenario> scenarios,
    RetirementScenario? inUse,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: ELayout.spaceSm,
      children: [
        for (final scenario in scenarios)
          EFilterChip(
            key: ValueKey(scenario.id),
            label: '${scenario.fireAge ?? '--'}  ${scenario.note}',
            color: scenario.id == inUse?.id
                ? EColors.accentGlow
                : EColors.textTertiary,
            selected: scenario.id == inUse?.id,
            compact: true,
            onActivated: () => _switchTo(scenario, from: inUse),
          ),
      ],
    ),
  );

  Widget _planAgainstScenario(
    RetirementAssumptions planned,
    RetirementScenario? inUse,
  ) {
    final int changes = inUse == null
        ? 0
        : planned.changesFrom(inUse.assumptions);
    final bool hasUnsavedPlan = inUse == null || changes > 0;
    final _DroppedChanges? dropped = hasUnsavedPlan ? null : _dropped;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _planTitle(inUse, changes),
              Text(
                dropped?.caption ?? _retirementAge(inUse),
                style: EText.label.small.copyWith(color: EColors.textMuted),
              ),
            ],
          ),
        ),
        if (dropped != null)
          _textAction('Bring back', () => _bringBack(dropped)),
        if (inUse != null && changes > 0)
          _textAction('Undo', () => _switchTo(inUse, from: inUse)),
        if (hasUnsavedPlan) _saveButton(planned, inUse),
        if (inUse != null) _scenarioMenu(inUse),
      ],
    );
  }

  /// A long name gives way, never the count of changes.
  Widget _planTitle(RetirementScenario? inUse, int changes) {
    final TextStyle titleStyle = EText.body.small.copyWith(
      color: EColors.textPrimary,
      fontWeight: FontWeight.w600,
    );
    return Row(
      children: [
        Flexible(
          child: Text(
            inUse?.note ?? 'Not saved as a scenario',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
        ),
        if (changes > 0)
          Text(
            changes == 1 ? ', 1 change' : ', $changes changes',
            style: titleStyle,
          ),
      ],
    );
  }

  /// The plan's age now, after the scenario's own when that differs.
  String _retirementAge(RetirementScenario? inUse) {
    final int? ageNow = widget.retirement.earliestRetirementAge;
    if (inUse == null || inUse.fireAge == ageNow) {
      return ageNow == null ? 'No retirement age lasts' : 'Retire at $ageNow';
    }
    return '${inUse.fireAge == null ? 'No age lasted' : 'Retire at ${inUse.fireAge}'}, '
        'now ${ageNow ?? 'none lasts'}';
  }

  Widget _textAction(String label, VoidCallback onActivated) => TextButton(
    onPressed: onActivated,
    style: TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceSm),
      textStyle: EText.caption.semibold,
    ),
    child: Text(label),
  );

  /// Off for the moment the retirement takes to follow a change, so that a
  /// scenario is never saved with the plan from before it.
  Widget _saveButton(RetirementAssumptions planned, RetirementScenario? inUse) {
    final bool retirementFollowsPlan =
        planned.changesFrom(widget.retirement.assumptions) == 0;
    return Builder(
      builder: (buttonContext) => FilledButton(
        onPressed: retirementFollowsPlan
            ? () => inUse == null
                  ? _saveAsNew()
                  : _chooseHowToSave(buttonContext, inUse)
            : null,
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceMd),
          textStyle: EText.caption.semibold,
        ),
        child: const Text('Save…'),
      ),
    );
  }

  Widget _scenarioMenu(RetirementScenario scenario) =>
      PopupMenuButton<_ScenarioAction>(
        tooltip: 'Rename or delete scenario',
        icon: const Icon(Icons.more_vert, size: 18, color: EColors.textMuted),
        padding: EdgeInsets.zero,
        color: EColors.surfaceRaised,
        offset: _menuRise,
        style: IconButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(28, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onSelected: (action) => switch (action) {
          _ScenarioAction.rename => _rename(scenario),
          _ScenarioAction.delete => _delete(scenario),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: _ScenarioAction.rename, child: Text('Rename')),
          PopupMenuItem(value: _ScenarioAction.delete, child: Text('Delete')),
        ],
      );

  Future<void> _chooseHowToSave(
    BuildContext buttonContext,
    RetirementScenario inUse,
  ) async {
    final button = buttonContext.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(buttonContext).overlay!.context.findRenderObject()!
            as RenderBox;
    final _SaveChoice? choice = await showMenu<_SaveChoice>(
      context: buttonContext,
      color: EColors.surfaceRaised,
      position: RelativeRect.fromRect(
        button.localToGlobal(_menuRise, ancestor: overlay) & button.size,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: _SaveChoice.update,
          child: Text(
            'Update ${inUse.note}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const PopupMenuItem(
          value: _SaveChoice.saveAsNew,
          child: Text('Save as new'),
        ),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _SaveChoice.update:
        await _save(inUse.updatedFrom(widget.retirement));
      case _SaveChoice.saveAsNew:
        await _saveAsNew();
      case null:
    }
  }

  Future<void> _saveAsNew() async {
    // Taken before the name is typed: this is the plan that was on screen.
    final Retirement retirement = widget.retirement;
    final String? note = await _askForName(title: 'Save as a scenario');
    if (note == null || !mounted) return;
    await _save(
      RetirementScenario.fromRetirement(
        id: const Uuid().v4(),
        note: note,
        retirement: retirement,
        savedOn: clock.now(),
      ),
    );
  }

  Future<void> _save(RetirementScenario scenario) async {
    final RetirementAssumptionsEditor editor = ref.read(
      retirementAssumptionsEditorProvider,
    );
    final RetirementScenariosRepository repository = await ref.read(
      retirementScenariosRepositoryProvider.future,
    );
    await repository.saveScenario(scenario);
    await editor.markInUse(scenario.id);
    if (mounted) setState(() => _dropped = null);
  }

  Future<void> _rename(RetirementScenario scenario) async {
    final String? note = await _askForName(
      title: 'Rename scenario',
      currentName: scenario.note,
    );
    if (note == null || !mounted) return;
    final RetirementScenariosRepository repository = await ref.read(
      retirementScenariosRepositoryProvider.future,
    );
    await repository.saveScenario(
      RetirementScenario(
        id: scenario.id,
        note: note,
        fireAge: scenario.fireAge,
        assumptions: scenario.assumptions,
        savedOn: scenario.savedOn,
      ),
    );
  }

  Future<void> _delete(RetirementScenario scenario) async {
    final bool isConfirmed = await context.confirm(
      title: 'Delete ${scenario.note}?',
      message: 'Your plan keeps its assumptions.',
      actionLabel: 'Delete',
      isDestructive: true,
    );
    if (!isConfirmed || !mounted) return;
    final RetirementScenariosRepository repository = await ref.read(
      retirementScenariosRepositoryProvider.future,
    );
    await repository.deleteScenario(scenario.id);
  }

  /// Puts [scenario] in the plan, and offers back what was not saved in
  /// [from], the scenario in use until now.
  Future<void> _switchTo(
    RetirementScenario scenario, {
    required RetirementScenario? from,
  }) async {
    final RetirementAssumptionsEditor editor = ref.read(
      retirementAssumptionsEditorProvider,
    );
    ref.read(retirementAssumptionDraftsProvider.notifier).discardAll();
    final RetirementSettings replaced = await editor.switchTo(scenario);
    if (!mounted) return;
    final int lostChanges = replaced.assumptions.changesFrom(
      (from ?? scenario).assumptions,
    );
    setState(() {
      _dropped = lostChanges == 0
          ? null
          : _DroppedChanges(
              replaced: replaced,
              caption: from == null
                  ? 'Dropped the unsaved plan'
                  : 'Dropped $lostChanges '
                        '${lostChanges == 1 ? 'change' : 'changes'}',
            );
    });
  }

  Future<void> _bringBack(_DroppedChanges dropped) async {
    setState(() => _dropped = null);
    await ref
        .read(retirementAssumptionsEditorProvider)
        .bringBack(dropped.replaced);
  }

  /// Null when cancelled; never blank.
  Future<String?> _askForName({
    required String title,
    String currentName = '',
  }) => context.showDraftDialog<String>(
    builder: (_) => _ScenarioNameDialog(title: title, currentName: currentName),
  );
}

class const _ScenarioNameDialog({
  required final String title,
  required final String currentName,
}) extends StatefulWidget {
  @override
  State<_ScenarioNameDialog> createState() => _ScenarioNameDialogState();
}

class _ScenarioNameDialogState() extends State<_ScenarioNameDialog> {
  late final _nameController = TextEditingController(text: widget.currentName);

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _nameController,
      autofocus: true,
      style: EText.body.small,
      decoration: EInput.filled(hintText: 'e.g. sell house in 2030'),
      onSubmitted: (_) => _submitName(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submitName, child: const Text('Save')),
    ],
  );

  void _submitName() {
    final String name = _nameController.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }
}
