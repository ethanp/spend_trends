import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/assumption_sweep.dart';
import 'package:spend_trends/ui/retirement/assumption_sweep_line.dart';
import 'package:spend_trends/ui/retirement/retirement_providers.dart';

void main() {
  testWidgets('sweep stroke and fill follow the planned retirement age', (
    tester,
  ) async {
    const range = AssumptionSweepRange.planThroughAge;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          assumptionSweepProvider(range).overrideWith(
            (ref) async => const [
              SweepPoint(value: 80, plannedRetirementAge: 38),
              SweepPoint(value: 85, plannedRetirementAge: 45),
              SweepPoint(value: 90, plannedRetirementAge: 50),
              SweepPoint(value: 95, plannedRetirementAge: 60),
              SweepPoint(value: 100, plannedRetirementAge: 65),
              SweepPoint(value: 105, plannedRetirementAge: 70),
            ],
          ),
        ],
        child: MaterialApp(
          home: Center(
            child: SizedBox(
              width: 420,
              child: AssumptionSweepLine(
                range: range,
                shownValue: range.min,
                plannedRetirementAge: 38,
                valueLabel: (value) => '${value.round()}',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder plot = find.descendant(
      of: find.byType(AssumptionSweepLine),
      matching: find.byType(CustomPaint),
    );
    await _SweepTintChecks.expectAgeTintedStrokeAndFill(tester, plot);
  });
}

abstract final class _SweepTintChecks() {
  static Future<void> expectAgeTintedStrokeAndFill(
    WidgetTester tester,
    Finder plot,
  ) async {
    final CustomPainter painter = tester.widget<CustomPaint>(plot).painter!;
    final Size size = tester.getSize(plot);
    const scale = 4;
    final int width = (size.width * scale).round();
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder)..scale(scale.toDouble()), size);
    final ui.Picture picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final ui.Image image = picture.toImageSync(
      width,
      (size.height * scale).ceil(),
    );
    addTearDown(image.dispose);
    final ByteData pixels = (await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
    ))!;

    const strokeRgbByColumn = {
      20: [115, 199, 191],
      80: [185, 227, 223],
      160: [255, 255, 255],
      240: [255, 156, 156],
      320: [255, 107, 107],
      380: [255, 107, 107],
    };
    for (final MapEntry(key: x, value: rgb) in strokeRgbByColumn.entries) {
      final int stroke = Iterable<int>.generate(16 * scale)
          .map((y) => (y * width + x * scale) * 4)
          .firstWhere((offset) => pixels.getUint8(offset + 3) == 255);
      final int fill = (61 * width + x * scale) * 4;
      expect(pixels.getUint8(fill + 3), 36);
      for (var channel = 0; channel < rgb.length; channel++) {
        expect(pixels.getUint8(stroke + channel), closeTo(rgb[channel], 1));
        expect(pixels.getUint8(fill + channel), closeTo(rgb[channel], 5));
      }
    }
  }
}
