import 'package:finances/domain/retirement/retirement_assumptions.dart';

/// The saved plan: its assumptions, and the scenario they started from.
class const RetirementSettings({
  final RetirementAssumptions assumptions = const RetirementAssumptions(),

  /// The scenario last switched to or saved. It stays while the assumptions
  /// move away from it, and can name a scenario deleted since. Null before
  /// any scenario was used.
  final String? scenarioInUseId,
}) {
  factory fromJson(Map<String, dynamic> json) => RetirementSettings(
    assumptions: RetirementAssumptions.fromJson(json),
    scenarioInUseId: json['scenarioInUseId'] as String?,
  );

  /// The assumption keys at the top level, where they were before scenarios
  /// were tracked.
  Map<String, Object?> toJson() => {
    ...assumptions.toJson(),
    'scenarioInUseId': scenarioInUseId,
  };

  @override
  bool operator ==(Object other) =>
      other is RetirementSettings &&
      other.scenarioInUseId == scenarioInUseId &&
      other.assumptions == assumptions;

  @override
  int get hashCode => Object.hash(scenarioInUseId, assumptions);
}
