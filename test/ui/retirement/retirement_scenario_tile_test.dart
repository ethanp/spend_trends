import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/retirement_assumptions.dart';
import 'package:spend_trends/domain/retirement/retirement_scenario.dart';
import 'package:spend_trends/ui/retirement/retirement_scenario_tile.dart';

void main() {
  final scenario = RetirementScenario(
    id: 'scenario-1',
    note: 'Sell house in 2030',
    fireAge: 47,
    assumptions: const RetirementAssumptions(),
    savedOn: DateTime(2026, 11, 29),
  );

  testWidgets('shows the FIRE age in bold beside the note', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RetirementScenarioTile(
            scenario: scenario,
            onRecalled: () {},
            onDeleted: () {},
          ),
        ),
      ),
    );

    expect(
      tester.widget<Text>(find.text('47')).style?.fontWeight,
      FontWeight.w700,
    );
    expect(find.text('Sell house in 2030'), findsOneWidget);
  });

  testWidgets('tapping recalls and the close button deletes', (tester) async {
    var recalled = 0;
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RetirementScenarioTile(
            scenario: scenario,
            onRecalled: () => recalled++,
            onDeleted: () => deleted++,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Sell house in 2030'));
    await tester.tap(find.byTooltip('Delete scenario'));

    expect(recalled, 1);
    expect(deleted, 1);
  });
}
