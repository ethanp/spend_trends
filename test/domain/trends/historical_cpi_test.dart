import 'package:finances/domain/trends/historical_cpi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('US CPI-U preserves missing observations and calendar boundaries', () {
    expect(HistoricalCpi.indexFor(DateTime(2020, 12, 31)), isNull);
    expect(HistoricalCpi.indexFor(DateTime(2021)), 261.582);
    expect(HistoricalCpi.indexFor(DateTime(2024, 2, 29)), 310.326);
    expect(HistoricalCpi.indexFor(DateTime(2025, 9, 30)), 324.800);
    expect(HistoricalCpi.indexFor(DateTime(2025, 10)), isNull);
    expect(HistoricalCpi.indexFor(DateTime(2025, 11)), 324.122);
    expect(HistoricalCpi.indexFor(HistoricalCpi.baseMonth), isNotNull);
    expect(HistoricalCpi.indexFor(DateTime(2100)), isNull);
  });
}
