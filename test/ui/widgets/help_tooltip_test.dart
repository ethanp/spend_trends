import 'package:finances/ui/widgets/help_tooltip.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('clicking the (?) with a mouse shows its explanation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: HelpTooltip(message: 'How the pace works')),
        ),
      ),
    );

    await tester.tap(find.byType(HelpTooltip), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(find.text('How the pace works'), findsOneWidget);
  });

  testWidgets('a long explanation wraps instead of spanning the window', (
    tester,
  ) async {
    final String explanation = 'How the pace works. ' * 30;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: HelpTooltip(message: explanation)),
        ),
      ),
    );

    await tester.tap(find.byType(HelpTooltip), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.text(explanation)).width,
      lessThanOrEqualTo(320),
    );
  });
}
