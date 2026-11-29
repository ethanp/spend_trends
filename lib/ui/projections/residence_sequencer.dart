import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/projection/life_event.dart';
import 'package:spend_trends/domain/projection/planned_residence.dart';
import 'package:spend_trends/domain/projection/retirement_projection.dart';
import 'package:spend_trends/use_cases/projection/projection_assumptions_editor.dart';

/// Where you plan to live, as a timeline: today's residence from the life
/// events, then each planned rental or home in order, every one moving out
/// of the one before. Edits save as you commit a field.
class const ResidenceSequencer({required final RetirementProjection projection})
    extends ConsumerWidget {
  static const _yearsBetweenResidences = 3;
  static const _readableWidth = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<PlannedResidence> residences = projection.assumptions.residences;
    return EReadableMeasure(
      maxWidth: _readableWidth * ELayout.typeScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ELayout.spaceSm,
        children: [
          Text(
            'RESIDENCES',
            style: EText.label.small.copyWith(
              color: EColors.textMuted,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          _todayNode(),
          for (var position = 0; position < residences.length; position++)
            _plannedNode(ref, residences, position),
          _addResidenceNode(ref, residences),
        ],
      ),
    );
  }

  Widget _todayNode() {
    final LifeEvent? residence = projection.lifePlan.residenceOn(
      projection.start.today,
    );
    return _TimelineNode(
      dot: _TimelineDot.today,
      isFirst: true,
      header: Row(
        spacing: ELayout.spaceSm,
        children: [
          Text(
            'Today',
            style: EText.label.small.copyWith(
              color: EColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Expanded(
            child: Text(
              residence?.title ?? 'No residence in life events',
              style: EText.caption.copyWith(color: EColors.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            'from life events',
            style: EText.label.small.copyWith(color: EColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _plannedNode(
    WidgetRef ref,
    List<PlannedResidence> residences,
    int position,
  ) {
    return _PlannedResidenceNode(
      key: ObjectKey(residences[position]),
      residence: residences[position],
      onChanged: (changed) => _save(ref, [...residences]..[position] = changed),
      onRemoved: () => _save(ref, [...residences]..removeAt(position)),
    );
  }

  Widget _addResidenceNode(WidgetRef ref, List<PlannedResidence> residences) {
    return _TimelineNode(
      dot: _TimelineDot.next,
      isLast: true,
      header: Align(
        alignment: Alignment.centerLeft,
        child: EFilterChip(
          label: 'Add residence',
          icon: Icons.add,
          color: EColors.textMuted,
          selected: false,
          compact: true,
          textStyle: EText.label.small,
          onActivated: () => _save(ref, [...residences, _nextResidence()]),
        ),
      ),
    );
  }

  /// A home a few years after the last residence.
  PlannedResidence _nextResidence() => PlannedHome(
    moveInYear:
        (projection.assumptions.residences.lastOrNull?.moveInYear ??
            projection.start.today.year) +
        _yearsBetweenResidences,
    price: PlannedResidence.defaultPrice,
    downPayment: PlannedResidence.defaultDownPayment,
    mortgageRatePercent: PlannedResidence.defaultMortgageRatePercent,
  );

  Future<void> _save(WidgetRef ref, List<PlannedResidence> residences) =>
      ref.read(projectionAssumptionsEditorProvider).apply({
        'residences': [for (final residence in residences) residence.toJson()],
      });
}

enum _TimelineDot() {
  today,
  planned,
  next,
}

/// One stop on the timeline. The dot sits in the same row as the [header],
/// so it centers on it at any text size; a line joins it to the stops above
/// and below, and runs beside the optional [body].
class const _TimelineNode({
  required final _TimelineDot dot,
  required final Widget header,
  final Widget? body,
  final bool isFirst = false,
  final bool isLast = false,
}) extends StatelessWidget {
  static const _railWidth = 22.0;
  static const _dotSize = 12.0;
  static const _gapBelow = ELayout.spaceSm;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(rail: _headerRail(), content: header, isHeader: true),
        if (body != null)
          _row(
            rail: _line(visible: !isLast),
            content: body!,
          ),
        if (!isLast)
          _row(
            rail: _line(visible: true),
            content: const SizedBox(height: _gapBelow),
          ),
      ],
    );
  }

  Widget _row({
    required Widget rail,
    required Widget content,
    bool isHeader = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: isHeader
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        spacing: ELayout.spaceSm,
        children: [
          SizedBox(width: _railWidth, child: rail),
          Expanded(child: content),
        ],
      ),
    );
  }

  /// The dot at the header's middle, with line above it (unless first) and
  /// below it (unless last and without a body).
  Widget _headerRail() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          children: [
            Expanded(child: _line(visible: !isFirst)),
            Expanded(child: _line(visible: !isLast)),
          ],
        ),
        _dotShape(),
      ],
    );
  }

  Widget _line({required bool visible}) => Center(
    child: SizedBox(
      width: 2,
      child: ColoredBox(
        color: visible
            ? EColors.textMuted.withValues(alpha: 0.35)
            : Colors.transparent,
      ),
    ),
  );

  Widget _dotShape() {
    final Color color = dot == _TimelineDot.next
        ? EColors.textMuted
        : EColors.accentGlow;
    return Container(
      width: _dotSize,
      height: _dotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (dot) {
          _TimelineDot.today => color,
          _TimelineDot.planned => color.withValues(alpha: 0.35),
          _TimelineDot.next => EColors.background,
        },
        border: Border.all(color: color, width: 2),
      ),
    );
  }
}

class const _PanelSurface({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ELayout.spaceSm + 2),
      decoration: BoxDecoration(
        color: EColors.surfaceRaised,
        borderRadius: ELayout.borderRadiusSm,
        border: Border.all(color: EColors.border),
      ),
      child: child,
    );
  }
}

/// One planned residence on the timeline: its kind, the year it starts,
/// and the year's figures in a card beneath.
class const _PlannedResidenceNode({
  super.key,
  required final PlannedResidence residence,
  required final ValueChanged<PlannedResidence> onChanged,
  required final VoidCallback onRemoved,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _TimelineNode(
      dot: _TimelineDot.planned,
      header: _kindYearAndRemoveRow(),
      body: Padding(
        padding: const EdgeInsets.only(top: ELayout.spaceXs),
        child: _PanelSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceSm,
            children: [_figuresGrid(), _costSummary()],
          ),
        ),
      ),
    );
  }

  Widget _kindYearAndRemoveRow() {
    return Row(
      spacing: ELayout.spaceSm,
      children: [
        _KindSwitch(
          isRental: residence is PlannedRental,
          onRentalSelected: () => onChanged(
            PlannedRental(
              moveInYear: residence.moveInYear,
              monthlyRent: PlannedResidence.defaultMonthlyRent,
            ),
          ),
          onOwnedSelected: () => onChanged(
            PlannedHome(
              moveInYear: residence.moveInYear,
              price: PlannedResidence.defaultPrice,
              downPayment: PlannedResidence.defaultDownPayment,
              mortgageRatePercent: PlannedResidence.defaultMortgageRatePercent,
            ),
          ),
        ),
        const Spacer(),
        Text(
          'From',
          style: EText.label.small.copyWith(color: EColors.textMuted),
        ),
        _NumberField(
          value: residence.moveInYear,
          widestText: '0000',
          groupsDigits: false,
          onCommitted: (year) => onChanged(_withMoveInYear(year.round())),
        ),
        GestureDetector(
          onTap: onRemoved,
          behavior: HitTestBehavior.opaque,
          child: const Tooltip(
            message: 'Remove residence',
            child: Padding(
              padding: EdgeInsets.all(ELayout.spaceXs),
              child: Icon(Icons.close, size: 16, color: EColors.textMuted),
            ),
          ),
        ),
      ],
    );
  }

  /// Fields in equal columns, so figures line up from panel to panel;
  /// fewer columns where three would not fit the widest figure.
  Widget _figuresGrid() => switch (residence) {
    final PlannedRental rental => _FieldGrid(
      children: [
        _LabeledNumberField(
          label: 'Rent / month',
          value: rental.monthlyRent,
          prefix: '\$',
          onCommitted: (rent) => onChanged(
            PlannedRental(
              moveInYear: rental.moveInYear,
              monthlyRent: rent.round(),
            ),
          ),
        ),
      ],
    ),
    final PlannedHome home => _FieldGrid(
      children: [
        _LabeledNumberField(
          label: 'Price',
          value: home.price,
          prefix: '\$',
          onCommitted: (price) => onChanged(_homeWith(home, price: price)),
        ),
        _LabeledNumberField(
          label: 'Down payment',
          value: home.downPayment,
          prefix: '\$',
          onCommitted: (down) => onChanged(_homeWith(home, downPayment: down)),
        ),
        _LabeledNumberField(
          label: 'Mortgage rate',
          value: home.mortgageRatePercent,
          suffix: '%',
          groupsDigits: false,
          onCommitted: (rate) =>
              onChanged(_homeWith(home, mortgageRatePercent: rate)),
        ),
      ],
    ),
  };

  /// What the figures come to, so a panel reads as a cost, not just inputs.
  Widget _costSummary() {
    final String summary = switch (residence) {
      final PlannedRental rental =>
        '${_dollars(rental.monthlyRent * 12)} a year in rent',
      final PlannedHome home => _homeSummary(home),
    };
    return Text(
      summary,
      style: EText.label.small.copyWith(color: EColors.textMuted),
    );
  }

  String _homeSummary(PlannedHome home) {
    final int loan = home.price - home.downPayment;
    if (loan <= 0) return 'Bought with cash';
    final double monthlyPayment =
        Mortgage(
          ratePercent: home.mortgageRatePercent,
          years: 30,
          hasEscrow: false,
        ).principalAndInterestAnnual(loan.toDouble()) /
        12;
    return '${_dollars(loan)} loan · about ${_dollars(monthlyPayment.round())}'
        ' a month, principal and interest';
  }

  static String _dollars(int dollars) => formatCentsWholeDollars(dollars * 100);

  PlannedResidence _withMoveInYear(int year) => switch (residence) {
    final PlannedRental rental => PlannedRental(
      moveInYear: year,
      monthlyRent: rental.monthlyRent,
    ),
    final PlannedHome home => _homeWith(home, moveInYear: year),
  };

  PlannedHome _homeWith(
    PlannedHome home, {
    int? moveInYear,
    num? price,
    num? downPayment,
    double? mortgageRatePercent,
  }) => PlannedHome(
    moveInYear: moveInYear ?? home.moveInYear,
    price: price?.round() ?? home.price,
    downPayment: downPayment?.round() ?? home.downPayment,
    mortgageRatePercent: mortgageRatePercent ?? home.mortgageRatePercent,
  );
}

/// Rent or Own, as one pill with the chosen side lit.
class const _KindSwitch({
  required final bool isRental,
  required final VoidCallback onRentalSelected,
  required final VoidCallback onOwnedSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        color: EColors.surface,
        borderRadius: ELayout.borderRadiusSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _side('Rent', isChosen: isRental, onActivated: onRentalSelected),
          _side('Own', isChosen: !isRental, onActivated: onOwnedSelected),
        ],
      ),
    );
  }

  Widget _side(
    String label, {
    required bool isChosen,
    required VoidCallback onActivated,
  }) {
    return GestureDetector(
      onTap: isChosen ? null : onActivated,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: ELayout.spaceMd,
          vertical: ELayout.spaceXs + 1,
        ),
        decoration: BoxDecoration(
          color: isChosen
              ? EColors.accentGlow.withValues(alpha: 0.22)
              : Colors.transparent,
          borderRadius: ELayout.borderRadiusSm,
        ),
        child: Text(
          label,
          style: EText.label.small.copyWith(
            color: isChosen ? EColors.accentGlow : EColors.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A caption over a number field, sharing its row's width equally.
class const _LabeledNumberField({
  required final String label,
  required final num value,
  required final ValueChanged<double> onCommitted,
  final String? prefix,
  final String? suffix,
  final bool groupsDigits = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Text(
          label,
          style: EText.label.small.copyWith(color: EColors.textMuted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        _NumberField(
          value: value,
          prefix: prefix,
          suffix: suffix,
          groupsDigits: groupsDigits,
          onCommitted: onCommitted,
        ),
      ],
    );
  }
}

/// Lays its fields out in equal-width columns that wrap: as many per row
/// as fit, each wide enough for the widest figure. A [Wrap] rather than a
/// width-measuring builder, so it still measures inside the timeline's
/// intrinsic-height rows.
class const _FieldGrid({required final List<Widget> children})
    extends StatelessWidget {
  static const _widestFigure = '\$1,000,000';

  /// Room in a field beyond its widest figure: padding, border, and some
  /// air.
  static const _extraWidth = 36.0;

  @override
  Widget build(BuildContext context) {
    final double fieldWidth =
        _widestFigure.laidOutWidthIn(context, EText.caption) + _extraWidth;
    return Wrap(
      spacing: ELayout.spaceSm,
      runSpacing: ELayout.spaceSm,
      children: [
        for (final child in children) SizedBox(width: fieldWidth, child: child),
      ],
    );
  }
}

/// A small number field that saves when focus leaves it or Return is
/// pressed, and only if the text is a number that changed. At rest it shows
/// thousands separators and its prefix or suffix; while edited, the bare
/// number.
class const _NumberField({
  required final num value,
  required final ValueChanged<double> onCommitted,
  final String? widestText,
  final String? prefix,
  final String? suffix,
  final bool groupsDigits = true,
}) extends StatefulWidget {
  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState() extends State<_NumberField> {
  /// Room beyond the text for the field's border and caret.
  static const _fieldSlack = 10.0;

  late final TextEditingController _controller = TextEditingController(
    text: _shown(),
  );
  late final FocusNode _focus = FocusNode()..addListener(_onFocusChanged);

  String _shown() {
    final String digits = widget.groupsDigits
        ? NumberFormat.decimalPattern().format(widget.value)
        : '${widget.value}';
    return '${widget.prefix ?? ''}$digits${widget.suffix ?? ''}';
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focus.hasFocus) {
      _controller.text = '${widget.value}';
      return;
    }
    _commit();
  }

  void _commit() {
    final double? entered = double.tryParse(
      _controller.text.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (entered != null && entered != widget.value) {
      widget.onCommitted(entered);
      return;
    }
    _controller.text = _shown();
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: _controller,
      focusNode: _focus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: EText.caption.copyWith(color: EColors.textPrimary),
      decoration: EInput.filled(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: ELayout.spaceSm,
          vertical: ELayout.spaceXs + 2,
        ),
      ),
      onSubmitted: (_) => _commit(),
    );
    final String? widest = widget.widestText;
    if (widest == null) return field;
    return SizedBox(
      width:
          widest.laidOutWidthIn(context, EText.caption) +
          2 * ELayout.spaceSm +
          _fieldSlack,
      child: field,
    );
  }
}
