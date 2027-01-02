import 'package:ethan_ui/testing.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:finances/data/repositories/owned_assets_repository.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/accounts/owned_asset_kind.dart';
import 'package:finances/ui/banks/manual_account_form_sheet.dart';
import 'package:finances/ui/owned_assets/owned_asset_form_sheet.dart';
import 'package:finances/use_cases/accounts/manual_accounts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final Finder refusal = find.text('Enter a dollar amount.');

  Future<void> showForm(
    WidgetTester tester, {
    required _SavedAmounts saved,
    required void Function(BuildContext context) show,
    required Future<void> Function(ERenderedScreen rendered) body,
  }) => ERenderedScreen.show(
    tester,
    screen: EScreenFixture.ethansIphone,
    wrapApp: (app) => ProviderScope(
      overrides: [
        ownedAssetsRepositoryProvider.overrideWith((ref) async => saved),
        manualAccountsProvider.overrideWith(
          (ref) async => _SavedBalances(saved),
        ),
      ],
      child: app,
    ),
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => show(context),
          child: const Text('Open the form'),
        ),
      ),
    ),
    body: (rendered) async {
      await tester.tap(find.text('Open the form'));
      await tester.pumpAndSettle();
      await body(rendered);
    },
  );

  final forms = <String, void Function(BuildContext context)>{
    'house value': (context) => OwnedAssetFormSheet.show(
      context,
      updateValueOnly: true,
      ownedAsset: OwnedAssetWithValuations(
        asset: const OwnedAsset(
          id: 'house',
          name: 'House',
          kind: OwnedAssetKind.home,
        ),
        valuations: [
          OwnedAssetValuation(
            id: 'first',
            ownedAssetId: 'house',
            valueCents: 30000050,
            valuedOn: CalendarDay.of(2026, 1, 1),
          ),
        ],
      ),
    ),
    'manual balance': (context) => ManualAccountFormSheet.show(
      context,
      account: const Account(
        id: 'hsa',
        externalId: 'manual:hsa',
        name: 'HSA',
        currency: 'USD',
        balanceCents: 0,
        status: AccountStatus.ok,
      ),
    ),
  };

  for (final MapEntry(key: formName, value: show) in forms.entries) {
    for (final (String typed, int cents) in const [
      ('1,234.50', 123450),
      (r'$12', 1200),
      ('0', 0),
    ]) {
      testWidgets('$formName "$typed" is saved', (tester) async {
        final saved = _SavedAmounts();
        await showForm(
          tester,
          saved: saved,
          show: show,
          body: (rendered) async {
            await tester.enterText(find.byType(TextField), typed);
            await tester.tap(find.text('Save'));
            await tester.pumpAndSettle();
            expect(saved.cents, [cents]);
            expect(find.text('Save'), findsNothing);
          },
        );
      });
    }

    testWidgets('$formName left empty is refused, not saved as zero', (
      tester,
    ) async {
      final saved = _SavedAmounts();
      await showForm(
        tester,
        saved: saved,
        show: show,
        body: (rendered) async {
          await tester.enterText(find.byType(TextField), '');
          await tester.tap(find.text('Save'));
          await tester.pumpAndSettle();
          expect(refusal, findsOneWidget);
          expect(saved.cents, isEmpty);
          await rendered.capture('$formName empty');
        },
      );
    });
  }

  testWidgets('the house value to edit starts from the last one', (
    tester,
  ) async {
    await showForm(
      tester,
      saved: _SavedAmounts(),
      show: forms['house value']!,
      body: (rendered) async =>
          expect(find.widgetWithText(TextField, '300000.50'), findsOneWidget),
    );
  });
}

class _SavedAmounts() implements OwnedAssetsRepository {
  final List<int> cents = [];

  @override
  Future<void> appendValuation({
    required String ownedAssetId,
    required int valueCents,
    required CalendarDay valuedOn,
  }) async => cents.add(valueCents);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SavedBalances(final _SavedAmounts _saved) implements ManualAccounts {
  @override
  Future<void> recordBalance({
    required Account account,
    required int balanceCents,
    required CalendarDay recordedDay,
  }) async => _saved.cents.add(balanceCents);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
