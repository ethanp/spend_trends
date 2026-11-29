/// Editable starting points for the share of the usual budget spent after a move.
enum ResidenceLifestylePreset(final String label, final int percent) {
  vietnam('Vietnam', 60),
  taiwan('Taiwan', 70),
  austin('Austin', 95),
  currentLifestyle('Current', 100),
  boston('Boston', 102),
  sanDiego('San Diego', 104),
  newYork('New York', 108),
  singapore('Singapore', 120),
}

class const ResidenceLifestyle({
  final int percent = 100,
  final ResidenceLifestylePreset? preset,
}) {
  static int get minPercent => ResidenceLifestylePreset.vietnam.percent;
  static int get maxPercent => ResidenceLifestylePreset.singapore.percent;

  factory fromPreset(ResidenceLifestylePreset preset) =>
      ResidenceLifestyle(percent: preset.percent, preset: preset);

  factory fromJson(Map<String, dynamic> json) {
    final int percent =
        ((json['lifestyleSpendingPercent'] as num?)?.round() ?? 100).clamp(
          minPercent,
          maxPercent,
        );
    final String? presetName = json['lifestylePreset'] as String?;
    for (final preset in ResidenceLifestylePreset.values) {
      if (preset.name == presetName && preset.percent == percent) {
        return ResidenceLifestyle.fromPreset(preset);
      }
    }
    return ResidenceLifestyle(percent: percent);
  }

  Map<String, Object?> toJson() => {
    'lifestyleSpendingPercent': percent,
    if (preset != null) 'lifestylePreset': preset!.name,
  };

  double spendingFrom(double baseAnnual) => baseAnnual * percent / 100;
}
