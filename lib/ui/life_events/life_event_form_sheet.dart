import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spend_trends/domain/projection/life_event.dart';
import 'package:spend_trends/ui/life_events/life_event_details_form.dart';
import 'package:spend_trends/data/sync/spend_data_changed.dart';
import 'package:spend_trends/data/repositories/life_events_repository.dart';
import 'package:spend_trends/ui/widgets/app_date_field.dart';
import 'package:spend_trends/ui/widgets/app_date_picker.dart';
import 'package:spend_trends/ui/widgets/app_primary_button.dart';
import 'package:spend_trends/ui/widgets/app_sheet_panel.dart';

enum _LifeEventDateMode() {
  day,
  range,
  ongoing,
}

class const LifeEventFormSheet({final LifeEvent? lifeEvent})
    extends ConsumerStatefulWidget {
  static Future<void> show(
    BuildContext context, {
    required WidgetRef ref,
    LifeEvent? lifeEvent,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LifeEventFormSheet(lifeEvent: lifeEvent),
    );
  }

  @override
  ConsumerState<LifeEventFormSheet> createState() => _LifeEventFormSheetState();
}

class _LifeEventFormSheetState() extends ConsumerState<LifeEventFormSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late DateTime _startedOn;
  late DateTime _endedOn;
  late _LifeEventDateMode _dateMode;
  late LifeEventKind _kind = widget.lifeEvent?.kind ?? LifeEventKind.milestone;
  late LifeEventDetailsForm _detailsForm = LifeEventDetailsForm.forKind(
    _kind,
    lifeEvent: widget.lifeEvent,
  );
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.lifeEvent != null;

  @override
  void initState() {
    super.initState();
    final existingLifeEvent = widget.lifeEvent;
    _titleController = TextEditingController(text: existingLifeEvent?.title ?? '');
    _noteController = TextEditingController(text: existingLifeEvent?.note ?? '');
    _startedOn = (existingLifeEvent?.startedOn ?? DateTime.now()).startOfDay;
    _endedOn = (existingLifeEvent?.endedOn ?? _startedOn).startOfDay;
    if (existingLifeEvent == null) {
      _dateMode = _LifeEventDateMode.day;
    } else if (existingLifeEvent.isOpenEnded) {
      _dateMode = _LifeEventDateMode.ongoing;
    } else if (existingLifeEvent.isClosedRange) {
      _dateMode = _LifeEventDateMode.range;
    } else {
      _dateMode = _LifeEventDateMode.day;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _detailsForm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetPanel(
      child: Padding(
        padding: const EdgeInsets.all(ELayout.spaceLg),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHeader(),
              const SizedBox(height: ELayout.spaceMd),
              _kindControl(),
              const SizedBox(height: ELayout.spaceMd),
              _titleField(),
              const SizedBox(height: ELayout.spaceMd),
              _dateModeControl(),
              const SizedBox(height: ELayout.spaceMd),
              AppDateField(
                label: _dateMode == _LifeEventDateMode.day ? 'Date' : 'Start',
                date: _startedOn,
                onActivated: () => _pickDate(isStart: true),
              ),
              if (_dateMode == _LifeEventDateMode.range) ...[
                const SizedBox(height: ELayout.spaceSm),
                AppDateField(
                  label: 'End',
                  date: _endedOn,
                  onActivated: () => _pickDate(isStart: false),
                ),
              ],
              _detailFields(),
              const SizedBox(height: ELayout.spaceMd),
              _noteField(),
              if (_error != null) ...[
                const SizedBox(height: ELayout.spaceSm),
                Text(
                  _error!,
                  style: EText.caption.copyWith(color: EColors.danger),
                ),
              ],
              const SizedBox(height: ELayout.spaceMd),
              _saveButton(),
              if (_isEditing) ...[
                const SizedBox(height: ELayout.spaceSm),
                _deleteButton(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetHeader() {
    return Text(
      _isEditing ? 'Edit life event' : 'New life event',
      style: EText.sectionTitle,
    );
  }

  Widget _titleField() {
    return TextField(
      controller: _titleController,
      autofocus: !_isEditing,
      style: EText.body.medium.copyWith(color: EColors.textPrimary),
      decoration: EInput.filled(hintText: 'Title'),
    );
  }

  Widget _kindControl() {
    return Wrap(
      spacing: ELayout.spaceXs,
      runSpacing: ELayout.spaceXs,
      children: LifeEventKind.values.mapL(
        (kind) => ChoiceChip(
          label: Text(kind.label),
          selected: kind == _kind,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          onSelected: (_) => _selectKind(kind),
        ),
      ),
    );
  }

  void _selectKind(LifeEventKind kind) {
    _detailsForm.dispose();
    setState(() {
      _kind = kind;
      _detailsForm = LifeEventDetailsForm.forKind(
        _kind,
        lifeEvent: widget.lifeEvent,
      );
    });
  }

  Widget _dateModeControl() {
    return SegmentedButton<_LifeEventDateMode>(
      segments: const [
        ButtonSegment(value: _LifeEventDateMode.day, label: Text('Day')),
        ButtonSegment(value: _LifeEventDateMode.range, label: Text('Range')),
        ButtonSegment(
          value: _LifeEventDateMode.ongoing,
          label: Text('Ongoing'),
        ),
      ],
      selected: {_dateMode},
      onSelectionChanged: (selection) {
        final mode = selection.first;
        setState(() {
          _dateMode = mode;
          if (mode == _LifeEventDateMode.range &&
              _endedOn.isBefore(_startedOn)) {
            _endedOn = _startedOn;
          }
        });
      },
    );
  }

  /// The kind's own fields, as one labeled-control table.
  Widget _detailFields() {
    final List<ELabeledControlRow> detailRows = _detailsForm.fields(
      () => setState(() {}),
    );
    if (detailRows.isEmpty) return const SizedBox.shrink();
    return ELabeledControlTable(
      sections: [ELabeledControlSection(rows: detailRows)],
    );
  }

  Widget _noteField() {
    return TextField(
      controller: _noteController,
      maxLines: 3,
      minLines: 2,
      style: EText.body.medium.copyWith(color: EColors.textPrimary),
      decoration: EInput.filled(hintText: 'Note (optional)'),
    );
  }

  Widget _saveButton() {
    return AppPrimaryButton(
      busy: _busy,
      onPressed: _save,
      child: Text(_isEditing ? 'Save' : 'Add'),
    );
  }

  Widget _deleteButton() {
    return TextButton(
      onPressed: _busy ? null : _confirmDelete,
      style: TextButton.styleFrom(foregroundColor: EColors.danger),
      child: const Text('Delete'),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await pickAppDate(
      context,
      initialDate: isStart ? _startedOn : _endedOn,
      minimumDate: isStart ? null : _startedOn,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startedOn = picked;
        if (_endedOn.isBefore(_startedOn)) {
          _endedOn = _startedOn;
        }
      } else {
        _endedOn = picked;
      }
    });
  }

  DateTime? get _endedOnForSave {
    switch (_dateMode) {
      case _LifeEventDateMode.day:
        return _startedOn;
      case _LifeEventDateMode.range:
        return _endedOn.isBefore(_startedOn) ? _startedOn : _endedOn;
      case _LifeEventDateMode.ongoing:
        return null;
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Title is required.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final LifeEventsRepository repository = await ref.read(
        lifeEventsRepositoryProvider.future,
      );
      await repository.upsert(
        _detailsForm.eventWith(
          LifeEventBasics(
            id: widget.lifeEvent?.id ?? repository.newId(),
            title: title,
            startedOn: _startedOn,
            endedOn: _endedOnForSave,
            note: _noteController.text,
          ),
        ),
      );
      ref.read(spendDataChangedProvider.notifier).notify();
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete life event?'),
        content: Text('“${widget.lifeEvent!.title}” will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: EColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = await ref.read(lifeEventsRepositoryProvider.future);
      await repository.delete(widget.lifeEvent!.id);
      ref.read(spendDataChangedProvider.notifier).notify();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
