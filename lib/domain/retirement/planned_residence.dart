import 'dart:math' as math;

import 'package:spend_trends/domain/retirement/life_event.dart';

import 'residence_lifestyle.dart';

/// A place the retirement plans to live from [moveInYear], tried before it
/// is a life event: renting, or buying a home on a 30-year fixed mortgage.
/// A sequence of them replaces the residence you have today, one after the
/// next, each moving out of the one before.
sealed class const PlannedResidence({
  required final int moveInYear,
  final ResidenceLifestyle lifestyle = const ResidenceLifestyle(),
}) {
  static const defaultMonthlyRent = 2500;
  static const defaultPrice = 600000;
  static const defaultDownPayment = 120000;
  static const defaultMortgageRatePercent = 6.0;
  static const _mortgageYears = 30;

  /// Insurance as a share of price when there is no current home to scale
  /// from.
  static const _insuranceShareOfPriceWithoutHome = 0.009;

  factory fromJson(Map<String, dynamic> json) => switch (json['kind']) {
    'rental' => PlannedRental(
      moveInYear: json['moveInYear'] as int,
      monthlyRent: json['monthlyRent'] as int? ?? defaultMonthlyRent,
      lifestyle: ResidenceLifestyle.fromJson(json),
    ),
    _ => PlannedHome(
      moveInYear: json['moveInYear'] as int,
      price: json['price'] as int? ?? defaultPrice,
      downPayment: json['downPayment'] as int? ?? defaultDownPayment,
      mortgageRatePercent:
          (json['mortgageRatePercent'] as num?)?.toDouble() ??
          defaultMortgageRatePercent,
      lifestyle: ResidenceLifestyle.fromJson(json),
    ),
  };

  Map<String, Object?> toJson();

  static String lifeEventId(int position) => 'planned-residence-$position';

  PlannedResidence withLifestyle(ResidenceLifestyle adjusted) => switch (this) {
    final PlannedRental rental => PlannedRental(
      moveInYear: moveInYear,
      monthlyRent: rental.monthlyRent,
      lifestyle: adjusted,
    ),
    final PlannedHome home => PlannedHome(
      moveInYear: moveInYear,
      price: home.price,
      downPayment: home.downPayment,
      mortgageRatePercent: home.mortgageRatePercent,
      lifestyle: adjusted,
    ),
  };

  /// The life event the retirement plan runs on. A home is carried like
  /// [currentHome] (its tax and upkeep rates, HOA, escrow; insurance scaled
  /// to the new price) and moved into with the usual move costs.
  /// [position] makes its id unique among the planned residences.
  LifeEvent asLifeEvent({
    required int position,
    required HomeOwnership? currentHome,
  });
}

class const PlannedRental({
  required super.moveInYear,
  super.lifestyle,
  required final int monthlyRent,
}) extends PlannedResidence {
  @override
  Map<String, Object?> toJson() => {
    'kind': 'rental',
    'moveInYear': moveInYear,
    'monthlyRent': monthlyRent,
    ...lifestyle.toJson(),
  };

  @override
  LifeEvent asLifeEvent({
    required int position,
    required HomeOwnership? currentHome,
  }) => Rental(
    id: PlannedResidence.lifeEventId(position),
    title: 'Planned rental',
    startedOn: DateTime(moveInYear),
    monthlyRent: monthlyRent,
  );
}

class const PlannedHome({
  required super.moveInYear,
  super.lifestyle,
  required final int price,
  required final int downPayment,
  required final double mortgageRatePercent,
}) extends PlannedResidence {
  @override
  Map<String, Object?> toJson() => {
    'kind': 'owned',
    'moveInYear': moveInYear,
    'price': price,
    'downPayment': downPayment,
    'mortgageRatePercent': mortgageRatePercent,
    ...lifestyle.toJson(),
  };

  @override
  LifeEvent asLifeEvent({
    required int position,
    required HomeOwnership? currentHome,
  }) {
    final int cashDown = math.min(downPayment, price);
    return HomeOwnership(
      id: PlannedResidence.lifeEventId(position),
      title: 'Planned home',
      startedOn: DateTime(moveInYear),
      price: price,
      downPayment: cashDown,
      mortgage: cashDown == price
          ? null
          : Mortgage(
              ratePercent: mortgageRatePercent,
              years: PlannedResidence._mortgageYears,
              hasEscrow: currentHome?.mortgage?.hasEscrow ?? false,
            ),
      insuranceAnnual: currentHome == null || currentHome.price == 0
          ? (price * PlannedResidence._insuranceShareOfPriceWithoutHome).round()
          : (currentHome.insuranceAnnual * price / currentHome.price).round(),
      hoaAnnual: currentHome?.hoaAnnual ?? 0,
      maintenancePercent: currentHome?.maintenancePercent ?? 2,
      propertyTaxPercent: currentHome?.propertyTaxPercent ?? 2,
    );
  }
}
