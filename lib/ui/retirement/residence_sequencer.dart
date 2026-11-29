import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
import 'package:spend_trends/domain/retirement/residence_lifestyle.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';
import 'package:spend_trends/use_cases/retirement/retirement_assumptions_editor.dart';

import 'residence_lifestyle_details_button.dart';
import 'retirement_slider.dart';
import 'retirement_value_stepper.dart';

/// Where you plan to live, as a timeline: today's residence from the life
/// events, then each planned rental or home in order, every one moving out
/// of the one before. Each figure is a slider: dragging previews the
/// retirement and letting go saves.
class const ResidenceSequencer({required final Retirement retirement})
    extends ConsumerWidget {
  static const _yearsBetweenResidences = 3;
  static const _yearsAhead = 40;
  static const _readableWidth = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<PlannedResidence> residences = retirement.assumptions.residences;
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
    final LifeEvent? residence = retirement.lifePlan.residenceOn(
      retirement.start.today,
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
    final RetirementAssumptionDrafts drafts = ref.read(
      retirementAssumptionDraftsProvider.notifier,
    );
    Object residencesWith(PlannedResidence Function(PlannedResidence) adjust) {
      final List<PlannedResidence> latest =
          ref.read(draftedRetirementProvider).value?.assumptions.residences ??
          residences;
      return [
        for (var other = 0; other < latest.length; other++)
          (other == position ? adjust(latest[other]) : latest[other]).toJson(),
      ];
    }

    return _PlannedResidenceNode(
      key: ValueKey(position),
      residence: residences[position],
      // Between its neighbors, so dragging never reorders the sequence.
      position: position,
      baseNonHousingSpendingAnnual: retirement.baseNonHousingSpendingAnnual,
      plannedRetirementAge: retirement.assumptions.retirementAge.toDouble(),
      earliestMoveInYear: position == 0
          ? retirement.start.today.year
          : residences[position - 1].moveInYear,
      latestMoveInYear: position == residences.length - 1
          ? retirement.start.today.year + _yearsAhead
          : residences[position + 1].moveInYear,
      onDragged: (changed) =>
          drafts.drag('residences', residencesWith(changed)),
      onReleased: (changed) =>
          drafts.release('residences', residencesWith(changed)),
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
        (retirement.assumptions.residences.lastOrNull?.moveInYear ??
            retirement.start.today.year) +
        _yearsBetweenResidences,
    price: PlannedResidence.defaultPrice,
    downPayment: PlannedResidence.defaultDownPayment,
    mortgageRatePercent: PlannedResidence.defaultMortgageRatePercent,
  );

  Future<void> _save(WidgetRef ref, List<PlannedResidence> residences) =>
      ref.read(retirementAssumptionsEditorProvider).apply({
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
        _row(rail: _headerRail(), content: header),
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

  /// The rail runs the full height of [content]. A stack rather than an
  /// intrinsic-height row, since sweep lines under the sliders size
  /// themselves from their width.
  Widget _row({required Widget rail, required Widget content}) {
    return Stack(
      children: [
        Positioned(left: 0, top: 0, bottom: 0, width: _railWidth, child: rail),
        Padding(
          padding: const EdgeInsets.only(left: _railWidth + ELayout.spaceSm),
          child: content,
        ),
      ],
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

/// One planned residence on the timeline: its kind and where it starts in
/// the header, and a slider for each figure in a card beneath. Dragging
/// previews the retirement; letting go saves.
class const _PlannedResidenceNode({
  super.key,
  required final PlannedResidence residence,
  required final int position,
  required final double baseNonHousingSpendingAnnual,
  required final double plannedRetirementAge,
  required final int earliestMoveInYear,
  required final int latestMoveInYear,
  required final void Function(PlannedResidence Function(PlannedResidence))
  onDragged,
  required final void Function(PlannedResidence Function(PlannedResidence))
  onReleased,
  required final VoidCallback onRemoved,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _TimelineNode(
      dot: _TimelineDot.planned,
      header: _kindAndRemoveRow(),
      body: Padding(
        padding: const EdgeInsets.only(top: ELayout.spaceXs),
        child: _PanelSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ELayout.spaceXs,
            children: [..._sliders(), _costSummary(), ..._lifestyleControls()],
          ),
        ),
      ),
    );
  }

  Widget _kindAndRemoveRow() {
    return Row(
      spacing: ELayout.spaceSm,
      children: [
        _KindSwitch(
          isRental: residence is PlannedRental,
          onRentalSelected: () => onReleased(
            (current) => PlannedRental(
              moveInYear: current.moveInYear,
              lifestyle: current.lifestyle,
              monthlyRent: PlannedResidence.defaultMonthlyRent,
            ),
          ),
          onOwnedSelected: () => onReleased(
            (current) => PlannedHome(
              moveInYear: current.moveInYear,
              lifestyle: current.lifestyle,
              price: PlannedResidence.defaultPrice,
              downPayment: PlannedResidence.defaultDownPayment,
              mortgageRatePercent: PlannedResidence.defaultMortgageRatePercent,
            ),
          ),
        ),
        const Spacer(),
        Text(
          'From ${residence.moveInYear}',
          style: EText.label.small.copyWith(color: EColors.textMuted),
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

  AssumptionSweepRange _rangeFor(
    PlannedResidenceFigure figure, {
    required double min,
    required double max,
    required double step,
  }) => AssumptionSweepRange.residence(
    position: position,
    figure: figure,
    min: min,
    max: max,
    step: step,
  );

  List<Widget> _sliders() => [
    _ResidenceSliderRow(
      label: 'Move-in year',
      range: _rangeFor(
        PlannedResidenceFigure.moveInYear,
        min: earliestMoveInYear.toDouble(),
        max: latestMoveInYear.toDouble(),
        step: 1,
      ),
      plannedRetirementAge: plannedRetirementAge,
      valueLabel: (year) => '${year.round()}',
      value: residence.moveInYear.toDouble(),
      onDragged: (year) =>
          onDragged((current) => _withMoveInYear(current, year.round())),
      onReleased: (year) =>
          onReleased((current) => _withMoveInYear(current, year.round())),
    ),
    ...switch (residence) {
      final PlannedRental rental => [
        _ResidenceSliderRow(
          label: 'Rent / month',
          range: _rangeFor(
            PlannedResidenceFigure.monthlyRent,
            min: 800,
            max: 8000,
            step: 50,
          ),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: _wholeDollars.format,
          value: rental.monthlyRent.toDouble(),
          onDragged: (rent) =>
              onDragged((current) => _rentalWith(current, rent)),
          onReleased: (rent) =>
              onReleased((current) => _rentalWith(current, rent)),
        ),
      ],
      final PlannedHome home => [
        _ResidenceSliderRow(
          label: 'Price',
          range: AssumptionSweepRange.homePrice(position: position),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: (price) => _dollars(price.round()),
          formatValue: _wholeDollars.format,
          value: home.price.toDouble(),
          onDragged: (price) =>
              onDragged((current) => _homeWith(current, price: price)),
          onReleased: (price) =>
              onReleased((current) => _homeWith(current, price: price)),
        ),
        _ResidenceSliderRow(
          label: 'Down payment',
          range: _rangeFor(
            PlannedResidenceFigure.downPayment,
            min: 0,
            max: home.price.toDouble(),
            step: 5000,
          ),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: (down) => _dollars(down.round()),
          formatValue: _wholeDollars.format,
          value: home.downPayment.toDouble(),
          onDragged: (down) =>
              onDragged((current) => _homeWith(current, downPayment: down)),
          onReleased: (down) =>
              onReleased((current) => _homeWith(current, downPayment: down)),
        ),
        _ResidenceSliderRow(
          label: 'Mortgage rate',
          range: _rangeFor(
            PlannedResidenceFigure.mortgageRatePercent,
            min: 3,
            max: 9,
            step: 0.05,
          ),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: (rate) => '${double.parse(rate.toStringAsFixed(2))}%',
          value: home.mortgageRatePercent,
          onDragged: (rate) => onDragged(
            (current) => _homeWith(current, mortgageRatePercent: rate),
          ),
          onReleased: (rate) => onReleased(
            (current) => _homeWith(current, mortgageRatePercent: rate),
          ),
        ),
      ],
    },
  ];

  List<Widget> _lifestyleControls() => [
    const SizedBox(height: ELayout.spaceXs),
    _ResidenceSliderRow(
      label: 'Lifestyle spending',
      range: _rangeFor(
        PlannedResidenceFigure.lifestyleSpendingPercent,
        min: ResidenceLifestyle.minPercent.toDouble(),
        max: ResidenceLifestyle.maxPercent.toDouble(),
        step: 1,
      ),
      plannedRetirementAge: plannedRetirementAge,
      valueLabel: (value) => '${value.round()}%',
      value: residence.lifestyle.percent.toDouble(),
      detailsButton: ResidenceLifestyleDetailsButton(
        lifestyle: residence.lifestyle,
      ),
      labeledValues: [
        for (final preset in ResidenceLifestylePreset.values)
          LabeledSweepValue(
            label: preset.label,
            value: preset.percent.toDouble(),
          ),
      ],
      onLabeledValueSelected: (labeled) => onReleased(
        (current) => current.withLifestyle(
          ResidenceLifestyle.fromPreset(
            ResidenceLifestylePreset.values.singleWhere(
              (preset) => preset.percent == labeled.value.round(),
            ),
          ),
        ),
      ),
      onDragged: (value) =>
          onDragged((current) => _withLifestylePercent(current, value.round())),
      onReleased: (value) => onReleased(
        (current) => _withLifestylePercent(current, value.round()),
      ),
    ),
    Text(
      '${_wholeDollars.format(residence.lifestyle.spendingFrom(baseNonHousingSpendingAnnual))}/yr in non-housing spending',
      style: EText.label.small.muted,
    ),
  ];

  PlannedResidence _withLifestylePercent(
    PlannedResidence current,
    int percent,
  ) => current.lifestyle.percent == percent
      ? current
      : current.withLifestyle(ResidenceLifestyle(percent: percent));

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

  static final _wholeDollars = NumberFormat.currency(
    symbol: r'$',
    decimalDigits: 0,
  );

  static String _dollars(int dollars) => formatCentsWholeDollars(dollars * 100);

  PlannedResidence _withMoveInYear(PlannedResidence current, int year) =>
      switch (current) {
        final PlannedRental rental => PlannedRental(
          moveInYear: year,
          monthlyRent: rental.monthlyRent,
          lifestyle: rental.lifestyle,
        ),
        final PlannedHome home => _homeWith(home, moveInYear: year),
      };

  PlannedResidence _rentalWith(PlannedResidence current, double monthlyRent) =>
      current is PlannedRental
      ? PlannedRental(
          moveInYear: current.moveInYear,
          monthlyRent: monthlyRent.round(),
          lifestyle: current.lifestyle,
        )
      : current;

  /// A down payment never exceeds the price: lowering the price takes it
  /// along.
  PlannedResidence _homeWith(
    PlannedResidence home, {
    int? moveInYear,
    double? price,
    double? downPayment,
    double? mortgageRatePercent,
  }) {
    if (home is! PlannedHome) return home;
    final int newPrice = price?.round() ?? home.price;
    return PlannedHome(
      moveInYear: moveInYear ?? home.moveInYear,
      lifestyle: home.lifestyle,
      price: newPrice,
      downPayment: math.min(downPayment?.round() ?? home.downPayment, newPrice),
      mortgageRatePercent: mortgageRatePercent ?? home.mortgageRatePercent,
    );
  }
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

/// A label and its value on one line over a slider, like the sliders above
/// it in the card. Dragging reports each value; letting go reports the last.
class const _ResidenceSliderRow({
  required final String label,
  required final AssumptionSweepRange range,
  required final double plannedRetirementAge,

  /// How a value reads at a tick under the sweep line.
  required final String Function(double value) valueLabel,
  final String Function(double value)? formatValue,
  required final double value,

  /// Beside the stepper, for a slider that needs explaining.
  final Widget? detailsButton,

  /// Values the sweep line names, selectable by tapping their label.
  final List<LabeledSweepValue> labeledValues = const [],
  final ValueChanged<LabeledSweepValue>? onLabeledValueSelected,
  required final ValueChanged<double> onDragged,
  required final ValueChanged<double> onReleased,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ELabeledControlRow.slider(
    label: label,
    valueControl: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?detailsButton,
        RetirementValueStepper(
          label: label.toLowerCase(),
          range: range,
          value: value,
          formatValue: formatValue ?? valueLabel,
          onAdjusted: onReleased,
        ),
      ],
    ),
    slider: RetirementSlider(
      range: range,
      value: value,
      onDragged: onDragged,
      onReleased: onReleased,
    ),
    below: AssumptionSweepLine(
      range: range,
      shownValue: value.clamp(range.min, range.max),
      plannedRetirementAge: plannedRetirementAge,
      valueLabel: valueLabel,
      labeledValues: labeledValues,
      onLabeledValueSelected: onLabeledValueSelected,
    ),
  );
}
