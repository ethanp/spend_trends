import 'package:finances/domain/retirement/life_event.dart';
import 'package:intl/intl.dart';

class const LifeEventFigure(final String label, final String value);

/// Figures that belong together on the detail card, under [title] when the
/// event has more than one kind of them.
class const LifeEventFigureGroup(
  final String? title,
  final List<LifeEventFigure> figures,
);

/// The money an event records, worded for the Life Events screen. Amounts that
/// were never entered (zero) are left out, and so are groups left empty.
extension LifeEventFigures on LifeEvent {
  static final _dollars = NumberFormat.currency(symbol: r'$', decimalDigits: 0);
  static final _shortDollars = NumberFormat.compactCurrency(symbol: r'$');

  /// The line under the event's name: what it is, when, and for how long.
  String summaryOn(DateTime today) {
    final month = DateFormat.yMMM();
    final String since = month.format(startedOn);
    if (startedOn.isAfter(today)) {
      return 'Planned · $since · ${durationCaption(today)}';
    }
    if (isPoint) return '${kind.label} · $since';
    final String span = isOpenEnded
        ? 'since $since'
        : '$since – ${month.format(endedOn!)}';
    final String kindLabel = switch (this) {
      HomeOwnership() => 'Owned',
      _ => kind.label,
    };
    return '$kindLabel · $span · ${durationCaption(today)}';
  }

  List<LifeEventFigureGroup> get figureGroups {
    LifeEventFigure? amount(String label, num dollars, [String unit = '']) =>
        dollars == 0
        ? null
        : LifeEventFigure(label, '${_dollars.format(dollars)}$unit');
    final List<LifeEventFigureGroup> groups = switch (this) {
      final HomeOwnership home => [
        LifeEventFigureGroup('Purchase', [
          ?amount('Price', home.price),
          ?amount('Down', home.downPayment),
          if (home.closingCostPercent != 0)
            LifeEventFigure('Closing', '${home.closingCostPercent._trimmed}%'),
        ]),
        LifeEventFigureGroup('Loan', [
          if (home.mortgage case final Mortgage mortgage) ...[
            LifeEventFigure('Rate', '${mortgage.ratePercent._trimmed}%'),
            LifeEventFigure('Term', '${mortgage.years} yr'),
            ?amount(
              'Payment',
              mortgage.principalAndInterestAnnual(home.loanAmount.toDouble()) /
                  12,
              '/mo',
            ),
          ] else
            const LifeEventFigure('Paid', 'Cash'),
        ]),
        LifeEventFigureGroup('Each year', [
          ?amount('Tax (est.)', home.propertyTaxAnnual(home.price.toDouble())),
          ?amount('Insurance', home.insuranceAnnual),
          ?amount('HOA', home.hoaAnnual),
        ]),
      ],
      final Job job => [
        LifeEventFigureGroup(null, [
          ?amount('Salary', job.takeHomeSalaryAnnual, '/yr'),
          ?amount('Bonus', job.takeHomeBonusAnnual, '/yr'),
        ]),
      ],
      final Rental rental => [
        LifeEventFigureGroup(null, [
          ?amount('Rent', rental.monthlyRent, '/mo'),
        ]),
      ],
      final ChildBirth child => [
        LifeEventFigureGroup(null, [
          // One sample age from each stage of [ChildBirth.costIn].
          for (final (String stage, int age) in const [
            ('Ages 0–4', 0),
            ('School', 5),
            ('College', 19),
          ])
            ?amount(stage, child.costIn(child.startedOn.year + age), '/yr'),
        ]),
      ],
      Milestone() => const [],
    };
    return groups.where((group) => group.figures.isNotEmpty).toList();
  }

  /// The one amount worth printing on the timeline itself.
  String? get headlineFigure => switch (this) {
    final HomeOwnership home when home.price > 0 => _shortDollars.format(
      home.price,
    ),
    final Job job when job.takeHomeAnnual > 0 =>
      '${_shortDollars.format(job.takeHomeAnnual)}/yr',
    final Rental rental when rental.monthlyRent > 0 =>
      '${_dollars.format(rental.monthlyRent)}/mo',
    _ => null,
  };
}

extension on double {
  /// "6" for 6.0, "5.99" for 5.99.
  String get _trimmed => this == roundToDouble() ? '${round()}' : '$this';
}
