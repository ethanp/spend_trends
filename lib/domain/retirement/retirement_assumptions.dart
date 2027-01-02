import 'dart:convert';

import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/domain/retirement/planned_residence.dart';
import 'package:finances/domain/taxes/filing_status.dart';

/// What the retirement assumes about the future. Everything is in
/// today's dollars (real), so returns are real returns.
///
/// Live data seeds take-home, spending, and balances; job, home, and child
/// life events change them from when they apply. The spending override
/// replaces the seeded non-housing spending when set. Planned residences
/// are rentals and homes the retirement adds on its own, in sequence, to
/// try moves before they are life events.
///
/// Taxes follow the federal return for [filingStatus] (Texas has no state
/// income tax). A Roth conversion bracket fills ordinary income to the top of
/// that bracket each retired year, converting what spending does not use.
///
/// The planned [retirementAge] is not set by hand: whenever the others
/// change, it moves to the earliest age that keeps savings from running out
/// (see PlannedRetirementAge). Its saved value is only where it last was.
class const RetirementAssumptions({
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
  final num? spendingOverrideAnnualDollars,

  /// Fixed changes in today's dollars, after residence lifestyle adjustments.
  final List<PlannedSpending> spendingChanges = const [],

  /// Where you plan to live after today's residence, in order; empty keeps
  /// the residence you have.
  final List<PlannedResidence> residences = const [],
}) {
  static const settingsId = 'retirement';

  RetirementAssumptions withSpendingChange(PlannedSpending change) {
    if (change.annualCents == 0) return this;
    return merged({
      'spendingChanges': [
        ...spendingChanges,
        change,
      ].mapL((cost) => cost.toJson()),
    });
  }

  /// [residences] as the life events the retirement runs on.
  List<LifeEvent> residenceEvents({required HomeOwnership? currentHome}) => [
    for (var position = 0; position < residences.length; position++)
      residences[position].asLifeEvent(
        position: position,
        currentHome: currentHome,
      ),
  ];

  factory fromJson(Map<String, dynamic> json) {
    const defaults = RetirementAssumptions();
    return RetirementAssumptions(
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
          json['spendingOverrideAnnualDollars'] as num?,
      spendingChanges: [
        for (final change in json['spendingChanges'] as List? ?? const [])
          PlannedSpending.fromJson(change as Map<String, dynamic>),
      ],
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
    'spendingChanges': spendingChanges.mapL((change) => change.toJson()),
    'residences': [for (final residence in residences) residence.toJson()],
  };

  /// Equal when every saved key is: a sync echo of the same row is not a
  /// change.
  @override
  bool operator ==(Object other) =>
      other is RetirementAssumptions &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;

  /// How many assumptions differ from [other]. The retirement age is left
  /// out: it follows from the others. Residences count as one, as do spending
  /// changes.
  int changesFrom(RetirementAssumptions other) {
    final Map<String, Object?> otherJson = other.toJson();
    return toJson().entries.where((assumption) {
      if (assumption.key == 'retirementAge') return false;
      return _comparable(assumption.value) !=
          _comparable(otherJson[assumption.key]);
    }).length;
  }

  /// 64000 and 64000.0 are the same amount.
  static Object? _comparable(Object? savedValue) => switch (savedValue) {
    final num amount => amount.toDouble(),
    _ => jsonEncode(savedValue),
  };

  /// Applies the keys present in [changes] (JSON shape; `null` clears the
  /// override, the birth date, or the assumed move).
  RetirementAssumptions merged(Map<String, dynamic> changes) {
    final merged = RetirementAssumptions.fromJson({...toJson(), ...changes});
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
}

/// Calendar years keep one-time costs from repeating on restore.
class const PlannedSpending({
  required final String label,
  required final int firstYear,
  required final int annualCents,
  required final bool recurring,
}) {
  int centsIn(int year) {
    if (year == firstYear || (recurring && year > firstYear)) {
      return annualCents;
    }
    return 0;
  }

  factory fromJson(Map<String, dynamic> json) => PlannedSpending(
    label: json['label'] as String,
    firstYear: json['firstYear'] as int,
    annualCents: json['annualCents'] as int,
    recurring: json['recurring'] as bool,
  );

  Map<String, Object> toJson() => {
    'label': label,
    'firstYear': firstYear,
    'annualCents': annualCents,
    'recurring': recurring,
  };
}
