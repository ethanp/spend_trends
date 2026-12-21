/// US city average CPI-U, all items, not seasonally adjusted (BLS via FRED).
/// October 2025 has no observation. Never fill missing prices with a forecast.
abstract final class HistoricalCpi() {
  static const sourceUrl = 'https://fred.stlouisfed.org/series/CPIAUCNS';
  static final baseMonth = DateTime(
    _monthly.keys.last,
    _monthly.values.last.length,
  );

  static double? indexFor(DateTime date) {
    final List<double?>? months = _monthly[date.year];
    if (months == null || date.month > months.length) return null;
    return months[date.month - 1];
  }

  static const _monthly = <int, List<double?>>{
    2021: [
      261.582,
      263.014,
      264.877,
      267.054,
      269.195,
      271.696,
      273.003,
      273.567,
      274.310,
      276.589,
      277.948,
      278.802,
    ],
    2022: [
      281.148,
      283.716,
      287.504,
      289.109,
      292.296,
      296.311,
      296.276,
      296.171,
      296.808,
      298.012,
      297.711,
      296.797,
    ],
    2023: [
      299.170,
      300.840,
      301.836,
      303.363,
      304.127,
      305.109,
      305.691,
      307.026,
      307.789,
      307.671,
      307.051,
      306.746,
    ],
    2024: [
      308.417,
      310.326,
      312.332,
      313.548,
      314.069,
      314.175,
      314.540,
      314.796,
      315.301,
      315.664,
      315.493,
      315.605,
    ],
    2025: [
      317.671,
      319.082,
      319.799,
      320.795,
      321.465,
      322.561,
      323.048,
      323.976,
      324.800,
      null,
      324.122,
      324.054,
    ],
    2026: [
      325.252,
      326.785,
      330.213,
      333.020,
      335.123,
      333.952,
      333.918,
      334.980,
      336.940,
      337.511,
      336.040,
    ],
  };
}
