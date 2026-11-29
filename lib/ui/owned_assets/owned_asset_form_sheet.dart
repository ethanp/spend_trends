import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spend_trends/domain/accounts/owned_asset.dart';
import 'package:spend_trends/domain/accounts/owned_asset_kind.dart';
import 'package:spend_trends/data/sync/spend_data_changed.dart';
import 'package:spend_trends/data/repositories/owned_assets_repository.dart';
import 'package:spend_trends/ui/widgets/app_date_field.dart';
import 'package:spend_trends/ui/widgets/app_date_picker.dart';
import 'package:spend_trends/ui/widgets/app_primary_button.dart';
import 'package:spend_trends/ui/widgets/app_sheet_panel.dart';

class const OwnedAssetFormSheet({
  final OwnedAssetWithValuations? ownedAsset,
  final bool updateValueOnly = false,
}) extends ConsumerStatefulWidget {
  static Future<void> show(
    BuildContext context, {
    OwnedAssetWithValuations? ownedAsset,
    bool updateValueOnly = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OwnedAssetFormSheet(
        ownedAsset: ownedAsset,
        updateValueOnly: updateValueOnly,
      ),
    );
  }

  @override
  ConsumerState<OwnedAssetFormSheet> createState() =>
      _OwnedAssetFormSheetState();
}

class _OwnedAssetFormSheetState() extends ConsumerState<OwnedAssetFormSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _valueController;
  late final TextEditingController _noteController;
  late OwnedAssetKind _kind;
  late DateTime _valuedOn;
  DateTime? _soldOn;
  bool _busy = false;
  String? _error;

  bool get _isEditing => widget.ownedAsset != null;

  @override
  void initState() {
    super.initState();
    final existingOwnedAsset = widget.ownedAsset;
    _nameController = TextEditingController(text: existingOwnedAsset?.asset.name ?? '');
    _noteController = TextEditingController(text: existingOwnedAsset?.asset.note ?? '');
    _kind = existingOwnedAsset?.asset.kind ?? OwnedAssetKind.home;
    _soldOn = existingOwnedAsset?.asset.soldOn?.localMidnight;
    _valuedOn =
        existingOwnedAsset?.latestValuedOn?.localMidnight ?? DateTime.now().startOfDay;
    _valueController = TextEditingController(
      text: existingOwnedAsset == null
          ? ''
          : (existingOwnedAsset.latestValueCents / 100).toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _valueController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetPanel.compact(
      child: Padding(
        padding: const EdgeInsets.all(ELayout.spaceLg),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetHeader(),
              if (!widget.updateValueOnly) ...[
                const SizedBox(height: ELayout.spaceMd),
                _nameField(),
                const SizedBox(height: ELayout.spaceMd),
                _kindControl(),
              ],
              const SizedBox(height: ELayout.spaceMd),
              _valueField(),
              const SizedBox(height: ELayout.spaceMd),
              AppDateField(
                label: 'Valued on',
                date: _valuedOn,
                onActivated: _pickValuedOn,
              ),
              if (!widget.updateValueOnly) ...[
                const SizedBox(height: ELayout.spaceMd),
                _noteField(),
                const SizedBox(height: ELayout.spaceMd),
                _soldOnField(),
              ],
              if (_error != null) ...[
                const SizedBox(height: ELayout.spaceSm),
                Text(
                  _error!,
                  style: EText.caption.copyWith(color: EColors.danger),
                ),
              ],
              const SizedBox(height: ELayout.spaceMd),
              _saveButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetHeader() {
    if (widget.updateValueOnly) {
      return Text('Update value', style: EText.sectionTitle);
    }
    return Text(
      _isEditing ? 'Edit owned asset' : 'Add owned asset',
      style: EText.sectionTitle,
    );
  }

  Widget _nameField() {
    return TextField(
      controller: _nameController,
      autofocus: !_isEditing,
      style: EText.body.medium.copyWith(color: EColors.textPrimary),
      decoration: EInput.filled(hintText: 'Name (e.g. Home, Car)'),
    );
  }

  Widget _kindControl() {
    return SegmentedButton<OwnedAssetKind>(
      segments: OwnedAssetKind.values.mapL(
        (kind) => ButtonSegment(value: kind, label: Text(kind.legendLabel)),
      ),
      selected: {_kind},
      onSelectionChanged: (selection) {
        setState(() => _kind = selection.first);
      },
    );
  }

  Widget _valueField() {
    return TextField(
      controller: _valueController,
      autofocus: widget.updateValueOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: EText.body.medium.copyWith(color: EColors.textPrimary),
      decoration: EInput.filled(hintText: 'Value (dollars)'),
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

  Widget _soldOnField() {
    final soldOn = _soldOn;
    return Container(
      padding: const EdgeInsets.only(left: ELayout.spaceMd),
      decoration: BoxDecoration(
        color: EColors.surface,
        borderRadius: ELayout.borderRadiusSm,
        border: Border.all(color: EColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _pickSoldOn,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: ELayout.spaceMd),
                child: Row(
                  children: [
                    Text('Sold on', style: EText.body.medium),
                    const Spacer(),
                    Text(
                      soldOn == null
                          ? 'Still owned'
                          : DateFormat.yMMMd().format(soldOn),
                      style: EText.body.medium.copyWith(
                        fontWeight: soldOn == null ? null : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: ELayout.spaceSm),
                    if (soldOn == null)
                      const Icon(
                        Icons.calendar_today,
                        size: 18,
                        color: EColors.textMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (soldOn != null)
            IconButton(
              tooltip: 'Clear sold date',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _soldOn = null),
              icon: const Icon(Icons.close, size: 18),
            )
          else
            const SizedBox(width: ELayout.spaceMd),
        ],
      ),
    );
  }

  Widget _saveButton() {
    return AppPrimaryButton(
      busy: _busy,
      onPressed: _save,
      child: Text(_isEditing ? 'Save' : 'Add'),
    );
  }

  Future<void> _pickValuedOn() async {
    final picked = await pickAppDate(context, initialDate: _valuedOn);
    if (picked == null || !mounted) return;
    setState(() => _valuedOn = picked);
  }

  Future<void> _pickSoldOn() async {
    final picked = await pickAppDate(
      context,
      initialDate: _soldOn ?? DateTime.now(),
    );
    if (picked == null || !mounted) return;
    setState(() => _soldOn = picked.startOfDay);
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (!widget.updateValueOnly && name.isEmpty) {
      setState(() => _error = 'Name is required.');
      return;
    }

    final int valueCents;
    try {
      valueCents = _valueController.text.asCents;
    } on FormatException {
      setState(() => _error = 'Enter a dollar amount.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final repository = await ref.read(ownedAssetsRepositoryProvider.future);
      if (!_isEditing) {
        await repository.create(
          name: name,
          kind: _kind,
          valueCents: valueCents,
          valuedOn: _valuedOn.calendarDay,
          note: _noteController.text,
          soldOn: _soldOn?.calendarDay,
        );
      } else {
        await _saveExisting(
          repository: repository,
          name: name,
          valueCents: valueCents,
        );
      }
      ref.read(spendDataChangedProvider.notifier).notify();
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveExisting({
    required OwnedAssetsRepository repository,
    required String name,
    required int valueCents,
  }) async {
    final existingOwnedAsset = widget.ownedAsset!;
    if (!widget.updateValueOnly) {
      await repository.updateAsset(
        existingOwnedAsset.asset.copyWith(
          name: name,
          kind: _kind,
          note: _noteController.text,
          clearNote: _noteController.text.trim().isEmpty,
          soldOn: _soldOn?.calendarDay,
          clearSoldOn: _soldOn == null,
        ),
      );
    }
    final valueChanged = valueCents != existingOwnedAsset.latestValueCents;
    final dateChanged = _valuedOn.calendarDay != existingOwnedAsset.latestValuedOn;
    if (valueChanged || dateChanged) {
      await repository.appendValuation(
        ownedAssetId: existingOwnedAsset.asset.id,
        valueCents: valueCents,
        valuedOn: _valuedOn.calendarDay,
      );
    }
  }
}
