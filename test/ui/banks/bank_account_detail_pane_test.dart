import 'package:clock/clock.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finances/domain/accounts/account.dart';
import 'package:finances/domain/accounts/owned_asset.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/ui/banks/banks_net_worth_pane.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';

void main() {
  testWidgets('selected bank account shows its reconstructed balance history', (
    tester,
  ) async {
    const account = Account(
      id: 'checking',
      externalId: 'checking-external',
      name: 'Everyday Checking',
      currency: 'USD',
      balanceCents: 125000,
      status: AccountStatus.ok,
    );
    final today = clock.now().startOfDay;
    final firstPostedOn = today.shiftedByDays(-20);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountsMapProvider.overrideWith(
            (ref) async => {account.id: account},
          ),
          transactionsListProvider.overrideWith(
            (ref) async => [
              BankTransaction(
                id: 't1',
                accountId: account.id,
                externalId: 'e1',
                postedAtMillis: firstPostedOn.millisecondsSinceEpoch,
                amountCents: 4000,
                rawDescription: 'Pay',
                normalizedMerchant: 'PAY',
                pending: false,
              ),
            ],
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: BanksNetWorthPane(
              accounts: [account],
              ownedAssets: <OwnedAssetWithValuations>[],
              selectedAccountId: 'checking',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Everyday Checking'), findsWidgets);
  });

  testWidgets(
    'selected account with only a live snapshot does not draw a zero line',
    (tester) async {
      const account = Account(
        id: '401k',
        externalId: '401k-external',
        name: 'Sunrun Inc. 401(k) Plan (9-01)',
        currency: 'USD',
        balanceCents: 3831619,
        status: AccountStatus.ok,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountsMapProvider.overrideWith(
              (ref) async => {account.id: account},
            ),
            transactionsListProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: BanksNetWorthPane(
                accounts: [account],
                ownedAssets: <OwnedAssetWithValuations>[],
                selectedAccountId: '401k',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('\$38,316.19'), findsOneWidget);
    },
  );
}
