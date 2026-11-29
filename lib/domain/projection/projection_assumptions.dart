import 'dart:convert';

import 'package:ethan_utils/ethan_utils.dart';
import 'package:spend_trends/domain/projection/life_event.dart';
import 'package:spend_trends/domain/projection/planned_residence.dart';
import 'package:spend_trends/domain/taxes/filing_status.dart';

/// What the retirement projection assumes about the future. Everything is in
/// today's dollars (real), so returns are real returns.
///
/// Live data seeds take-home, spending, and balances; job, home, and child
/// life events change them from when they apply. The spending override
/// replaces the seeded non-housing spending when set. Planned residences
/// are rentals and homes the projection adds on its own, in sequence, to
/// try moves before they are life events.
///
/// Taxes follow the federal return for [filingStatus] (Texas has no state
/// income tax). A Roth conversion bracket fills ordinary income to the top of
/// that bracket each retired year, converting what spending does not use.
///
/// The planned [retirementAge] is not set by hand: whenever the others
/// change, it moves to the earliest age that keeps savings from running out
/// (see PlannedRetirementAge). Its saved value is only where it last was.
class const ProjectionAssumptions({
  final DateTime? birthDate,
  final int retirementAge = 45,

  final int endAge = 95,
  final double realReturnPercent = 6,
  final double inflationPercent = 3.4,
  final FilingStatus filingStatus = FilingStatus.single,

  /// Null: traditional money leaves only when spending needs it or a
  /// required distribution takes it.
  final int? rothConversionBracketPercent,

  /// The benchmark (second-lowest silver) marketplace plan for one adult
  /// your age today, before any credit; it is age-rated from there.
  final int marketplacePremiumMonthlyDollars = 500,
  final int socialSecurityMonthlyDollars = 2561,
  final int? spendingOverrideAnnualDollars,

  /// Where you plan to live after today's residence, in order; empty keeps
  /// the residence you have.
  final List<PlannedResidence> residences = const [],
}) {
  static const settingsId = 'retirement_projection';

  /// [residences] as the life events the projection runs on.
  List<LifeEvent> residenceEvents({required HomeOwnership? currentHome}) => [
    for (var position = 0; position < residences.length; position++)
      residences[position].asLifeEvent(
        position: position,
        currentHome: currentHome,
      ),
  ];

  factory fromJson(Map<String, dynamic> json) {
    const defaults = ProjectionAssumptions();
    return ProjectionAssumptions(
      birthDate: switch (json['birthDate']) {
        final String day => DateTime.parse(day),
        _ => null,
      },
      retirementAge: json['retirementAge'] as int? ?? defaults.retirementAge,
      endAge: json['endAge'] as int? ?? defaults.endAge,
      realReturnPercent:
          (json['realReturnPercent'] as num?)?.toDouble() ??
          defaults.realReturnPercent,
      inflationPercent:
          (json['inflationPercent'] as num?)?.toDouble() ??
          defaults.inflationPercent,
      filingStatus: FilingStatus.fromStorage(json['filingStatus'] as String?),
      rothConversionBracketPercent:
          json['rothConversionBracketPercent'] as int?,
      marketplacePremiumMonthlyDollars:
          json['marketplacePremiumMonthlyDollars'] as int? ??
          defaults.marketplacePremiumMonthlyDollars,
      socialSecurityMonthlyDollars:
          json['socialSecurityMonthlyDollars'] as int? ??
          defaults.socialSecurityMonthlyDollars,
      spendingOverrideAnnualDollars:
          json['spendingOverrideAnnualDollars'] as int?,
      residences:
          [
            for (final residence
                in json['residences'] as List<dynamic>? ?? const [])
              PlannedResidence.fromJson(residence as Map<String, dynamic>),
          ]..sort(
            (earlier, later) => earlier.moveInYear.compareTo(later.moveInYear),
          ),
    );
  }

  Map<String, Object?> toJson() => {
    'birthDate': birthDate?.dayKey,
    'retirementAge': retirementAge,
    'endAge': endAge,
    'realReturnPercent': realReturnPercent,
    'inflationPercent': inflationPercent,
    'filingStatus': filingStatus.name,
    'rothConversionBracketPercent': rothConversionBracketPercent,
    'marketplacePremiumMonthlyDollars': marketplacePremiumMonthlyDollars,
    'socialSecurityMonthlyDollars': socialSecurityMonthlyDollars,
    'spendingOverrideAnnualDollars': spendingOverrideAnnualDollars,
    'residences': [for (final residence in residences) residence.toJson()],
  };

  /// Equal when every saved key is: a sync echo of the same row is not a
  /// change.
  @override
  bool operator ==(Object other) =>
      other is ProjectionAssumptions &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  /// Applies the keys present in [changes] (JSON shape; `null` clears the
  /// override, the birth date, or the assumed move).
  ProjectionAssumptions merged(Map<String, dynamic> changes) {
    final merged = ProjectionAssumptions.fromJson({...toJson(), ...changes});
    final int? bracketPercent = merged.rothConversionBracketPercent;
    if (bracketPercent != null &&
        !merged.filingStatus.fillableBracketPercents.contains(bracketPercent)) {
      throw ArgumentError(
        'rothConversionBracketPercent must be one of '
        '${merged.filingStatus.fillableBracketPercents} or null.',
      );
    }
    return merged;
  }

  /// Whether [other] differs from this only in the retirement age: what a
  /// save of the other assumptions leaves once the age has caught up.
  bool matchesApartFromRetirementAge(ProjectionAssumptions other) =>
      merged({'retirementAge': other.retirementAge}) == other;
}
