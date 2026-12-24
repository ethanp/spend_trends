import 'package:ethan_ui/ethan_ui.dart';
import 'package:finances/domain/retirement/life_event.dart';
import 'package:finances/ui/life_events/life_event_detail_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  testWidgets(
    'a home lists its purchase and loan, with the note behind Notes',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ETheme.material3Dark,
          home: Material(
            child: LifeEventDetailPanel(
              lifeEvent: HomeOwnership(
                id: 'home',
                title: '48 Maple Court',
                startedOn: DateTime(2026, 1, 7),
                note: 'Servicer details',
                price: 480000,
                downPayment: 24000,
                mortgage: const Mortgage(
                  ratePercent: 6.1,
                  years: 30,
                  hasEscrow: false,
                ),
                insuranceAnnual: 3600,
                hoaAnnual: 0,
                maintenancePercent: 1,
                propertyTaxPercent: 2,
              ),
              today: DateTime(2026, 12, 23),
              onCompared: () {},
              onEditSelected: () {},
            ),
          ),
        ),
      );
      expect(find.text('Owned · since Jan 2026 · 11 mo'), findsOneWidget);
      expect(find.text(r'$2,763/mo'), findsOneWidget);
      expect(find.text(r'$9,600'), findsOneWidget);
      expect(find.text('HOA'), findsNothing);
      expect(find.text('Servicer details'), findsNothing);
      await tester.tap(find.text('Notes'));
      await tester.pumpAndSettle();
      expect(find.text('Servicer details'), findsOneWidget);
    },
  );
}
