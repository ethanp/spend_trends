import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/domain/retirement/life_event.dart';
import 'package:spend_trends/domain/retirement/planned_residence.dart';
import 'package:spend_trends/domain/retirement/retirement.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';
import 'package:spend_trends/use_cases/retirement/retirement_assumptions_editor.dart';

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
    Object residencesWith(PlannedResidence changed) => [
      for (var other = 0; other < residences.length; other++)
        (other == position ? changed : residences[other]).toJson(),
    ];
    return _PlannedResidenceNode(
      key: ValueKey(position),
      residence: residences[position],
      // Between its neighbors, so dragging never reorders the sequence.
      position: position,
      plannedRetirementAge: retirement.assumptions.retirementAge.toDouble(),
      earliestMoveInYear: position == 0
          ? retirement.start.today.year
          : residences[position - 1].moveInYear,
      latestMoveInYear: position == residences.length - 1
          ? retirement.start.today.year + _yearsAhead
          : residences[position + 1].moveInYear,
      onChanged: (changed) => _save(ref, [...residences]..[position] = changed),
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

/// One planned residence on the timeline: its kind and where it starts in
/// the header, and a slider for each figure in a card beneath. Dragging
/// previews the retirement; letting go saves.
class const _PlannedResidenceNode({
  super.key,
  required final PlannedResidence residence,
  required final int position,
  required final double plannedRetirementAge,
  required final int earliestMoveInYear,
  required final int latestMoveInYear,
  required final ValueChanged<PlannedResidence> onChanged,
  required final ValueChanged<PlannedResidence> onDragged,
  required final ValueChanged<PlannedResidence> onReleased,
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
            children: [..._sliders(), _costSummary()],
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
      label: 'Move in',
      range: _rangeFor(
        PlannedResidenceFigure.moveInYear,
        min: earliestMoveInYear.toDouble(),
        max: latestMoveInYear.toDouble(),
        step: 1,
      ),
      plannedRetirementAge: plannedRetirementAge,
      valueLabel: (year) => '${year.round()}',
      valueText: '${residence.moveInYear}',
      value: residence.moveInYear.toDouble(),
      min: earliestMoveInYear.toDouble(),
      max: latestMoveInYear.toDouble(),
      step: 1,
      onDragged: (year) => onDragged(_withMoveInYear(year.round())),
      onReleased: (year) => onReleased(_withMoveInYear(year.round())),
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
          valueLabel: (rent) => NumberFormat.currency(
            symbol: '\$',
            decimalDigits: 0,
          ).format(rent.round()),
          valueText: NumberFormat.currency(
            symbol: '\$',
            decimalDigits: 0,
          ).format(rental.monthlyRent),
          value: rental.monthlyRent.toDouble(),
          min: 800,
          max: 8000,
          step: 50,
          onDragged: (rent) => onDragged(_rentalWith(rental, rent)),
          onReleased: (rent) => onReleased(_rentalWith(rental, rent)),
        ),
      ],
      final PlannedHome home => [
        _ResidenceSliderRow(
          label: 'Price',
          range: _rangeFor(
            PlannedResidenceFigure.price,
            min: 150000,
            max: 2000000,
            step: 10000,
          ),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: (price) => _dollars(price.round()),
          valueText: _dollars(home.price),
          value: home.price.toDouble(),
          min: 150000,
          max: 2000000,
          step: 10000,
          onDragged: (price) => onDragged(_homeWith(home, price: price)),
          onReleased: (price) => onReleased(_homeWith(home, price: price)),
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
          valueText: _dollars(home.downPayment),
          value: home.downPayment.toDouble(),
          min: 0,
          max: home.price.toDouble(),
          step: 5000,
          onDragged: (down) => onDragged(_homeWith(home, downPayment: down)),
          onReleased: (down) => onReleased(_homeWith(home, downPayment: down)),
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
          valueText: '${home.mortgageRatePercent}%',
          value: home.mortgageRatePercent,
          min: 3,
          max: 9,
          step: 0.05,
          onDragged: (rate) =>
              onDragged(_homeWith(home, mortgageRatePercent: rate)),
          onReleased: (rate) =>
              onReleased(_homeWith(home, mortgageRatePercent: rate)),
        ),
      ],
    },
  ];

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

  PlannedRental _rentalWith(PlannedRental rental, double monthlyRent) =>
      PlannedRental(
        moveInYear: rental.moveInYear,
        monthlyRent: monthlyRent.round(),
      );

  /// A down payment never exceeds the price: lowering the price takes it
  /// along.
  PlannedHome _homeWith(
    PlannedHome home, {
    int? moveInYear,
    double? price,
    double? downPayment,
    double? mortgageRatePercent,
  }) {
    final int newPrice = price?.round() ?? home.price;
    return PlannedHome(
      moveInYear: moveInYear ?? home.moveInYear,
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
  required final String valueText,
  required final double value,
  required final double min,
  required final double max,
  required final double step,
  required final ValueChanged<double> onDragged,
  required final ValueChanged<double> onReleased,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: EText.caption)),
            Text(
              valueText,
              style: EText.caption.copyWith(
                color: EColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 2,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(
              overlayRadius: AssumptionSweepLine.trackInset,
            ),
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: SizedBox(
            height: 18,
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: ((max - min) / step).round(),
              onChanged: (dragged) => onDragged(_snapped(dragged)),
              onChangeEnd: (released) => onReleased(_snapped(released)),
            ),
          ),
        ),
        AssumptionSweepLine(
          range: range,
          shownValue: value.clamp(min, max),
          plannedRetirementAge: plannedRetirementAge,
          valueLabel: valueLabel,
        ),
      ],
    );
  }

  /// Onto the step, with the float noise of fractional steps removed.
  double _snapped(double dragged) =>
      double.parse(((dragged / step).round() * step).toStringAsFixed(2));
}
