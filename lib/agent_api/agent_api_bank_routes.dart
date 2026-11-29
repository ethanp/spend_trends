import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:spend_trends/agent_api/agent_api_json.dart';
import 'package:spend_trends/agent_api/categorization_snapshot.dart';
import 'package:spend_trends/agent_api/rule_change_request.dart';
import 'package:spend_trends/domain/accounts/account.dart';
import 'package:spend_trends/domain/accounts/account_kind.dart';
import 'package:spend_trends/domain/accounts/account_tax_treatment.dart';
import 'package:spend_trends/use_cases/accounts/manual_accounts.dart';
import 'package:spend_trends/use_cases/simplefin_pull/pull_simplefin_transactions.dart';
import 'package:spend_trends/data/sync/spend_data_changed.dart';
import 'package:spend_trends/data/repositories/accounts_repository.dart';
import 'package:spend_trends/data/repositories/account_balance_snapshots_repository.dart';
import 'package:spend_trends/domain/accounts/account_balance_snapshot.dart';

/// Bank pulls and account fixes, the same calls the Banks tab makes.
class const AgentApiBankRoutes({required final ProviderContainer container}) {
  void mount(Router router) {
    router
      ..post('/banks/pull', _pull)
      ..patch('/accounts/<accountId>', _updateAccount)
      ..post('/accounts/manual', _createManualAccount)
      ..post('/accounts/<accountId>/balance', _recordManualBalance)
      ..delete(
        '/accounts/<accountId>/balances/<snapshotId>',
        _deleteBalanceSnapshot,
      );
  }

  /// Removes one recorded balance (the `id` `<accountId>@<isoDate>` for a
  /// pulled day). A manual account's balance then follows its newest
  /// remaining snapshot, as in the Banks tab.
  Future<Response> _deleteBalanceSnapshot(
    Request request,
    String accountId,
    String snapshotId,
  ) async {
    final AccountBalanceSnapshotsRepository snapshotsRepository =
        await container.read(accountBalanceSnapshotsRepositoryProvider.future);
    final AccountBalanceSnapshot? snapshot =
        (await snapshotsRepository.listAll())
            .where(
              (candidate) =>
                  candidate.id == snapshotId &&
                  candidate.accountId == accountId,
            )
            .firstOrNull;
    if (snapshot == null) {
      return jsonError(
        'No balance snapshot $snapshotId on account $accountId',
        status: 404,
      );
    }
    final AccountsRepository accountsRepository = await container.read(
      accountsRepositoryProvider.future,
    );
    final Account? account = await accountsRepository.findById(accountId);
    if (account != null && account.isManual) {
      final ManualAccounts manualAccounts = await container.read(
        manualAccountsProvider.future,
      );
      await manualAccounts.deleteBalance(snapshot);
    } else {
      await snapshotsRepository.delete(snapshot.id);
    }
    return _accountResponse(accountId);
  }

  /// `{fullHistory?: bool}`. Pulls SimpleFIN (since the last pull unless
  /// fullHistory), re-runs every rule, and reports what came in.
  Future<Response> _pull(Request request) async {
    final body = await request.readJsonObject();
    final PullSimpleFinTransactions puller = await container.read(
      pullSimpleFinTransactionsProvider.future,
    );
    final accountIdsBefore = {
      for (final account in (await CategorizationSnapshot.load(
        container,
      )).accounts)
        account.id,
    };
    final pullResult = await puller.pull(
      fullHistory: body['fullHistory'] == true,
    );
    container.read(spendDataChangedProvider.notifier).notify();
    final snapshot = await CategorizationSnapshot.load(container);
    return jsonOk({
      'accountCount': pullResult.accountCount,
      'newTransactionCount': pullResult.transactionCount,
      'errors': pullResult.errors.mapL(
        (error) => {'code': error.code, 'message': error.message},
      ),
      'newAccounts': [
        for (final account in snapshot.accounts)
          if (!accountIdsBefore.contains(account.id))
            snapshot.accountJson(account),
      ],
      'recategorized': pullResult.rulesRerun == null
          ? null
          : RuleChangeReport(
              plan: pullResult.rulesRerun!,
              snapshot: snapshot,
            ).toJson(),
    });
  }

  /// `{kind?, taxTreatment?, taxBasisCents?}`: kind e.g. `investment` for a
  /// crypto exchange the name heuristics missed; taxTreatment for
  /// projections, `null` back to automatic; taxBasisCents is what an
  /// investment account cost (Roth: contributions and conversions), as of
  /// today, `null` to forget it.
  Future<Response> _updateAccount(Request request, String accountId) async {
    final body = await request.readJsonObject();
    final AccountsRepository accountsRepository = await container.read(
      accountsRepositoryProvider.future,
    );
    if (await accountsRepository.findById(accountId) == null) {
      return jsonError('No account $accountId', status: 404);
    }
    if (body.containsKey('kind')) {
      await accountsRepository.updateKind(
        accountId: accountId,
        kind: _requiredKind(body),
      );
    }
    if (body.containsKey('taxTreatment')) {
      await accountsRepository.updateTaxTreatment(
        accountId: accountId,
        taxTreatment: _optionalTaxTreatment(body['taxTreatment']),
      );
    }
    if (body.containsKey('taxBasisCents')) {
      await accountsRepository.updateTaxBasis(
        accountId: accountId,
        taxBasis: switch (body['taxBasisCents']) {
          null => null,
          final int cents => TaxBasis(cents: cents, asOf: DateTime.now()),
          _ => throw ArgumentError('taxBasisCents must be an int or null.'),
        },
      );
    }
    return _accountResponse(accountId);
  }

  static AccountTaxTreatment? _optionalTaxTreatment(Object? value) {
    if (value == null) return null;
    final treatment = AccountTaxTreatment.tryFromStorage(value as String);
    if (treatment != null) return treatment;
    throw ArgumentError(
      'taxTreatment must be null or one of '
      '${AccountTaxTreatment.values.map((option) => option.name).join(', ')}.',
    );
  }

  /// `{name, kind, institution?, fromHistoryAccountId?, balanceCents?,
  /// recordedOn?}`. With fromHistoryAccountId, that history-only account
  /// becomes manual and keeps its transactions.
  Future<Response> _createManualAccount(Request request) async {
    final body = await request.readJsonObject();
    final ManualAccounts manualAccounts = await container.read(
      manualAccountsProvider.future,
    );
    final account = await manualAccounts.create(
      name: body.requiredString('name'),
      kind: _requiredKind(body),
      institution: body['institution'] as String?,
      fromHistoryAccountId: body['fromHistoryAccountId'] as String?,
    );
    if (body['balanceCents'] case final int balanceCents) {
      await manualAccounts.recordBalance(
        account: account,
        balanceCents: balanceCents,
        recordedDay: _recordedDay(body),
      );
    }
    return _accountResponse(account.id);
  }

  /// `{balanceCents, recordedOn?}` (YYYY-MM-DD, default today).
  Future<Response> _recordManualBalance(
    Request request,
    String accountId,
  ) async {
    final body = await request.readJsonObject();
    final balanceCents = body['balanceCents'];
    if (balanceCents is! int) {
      throw ArgumentError('"balanceCents" is required.');
    }
    final AccountsRepository accountsRepository = await container.read(
      accountsRepositoryProvider.future,
    );
    final Account? account = await accountsRepository.findById(accountId);
    if (account == null) {
      return jsonError('No account $accountId', status: 404);
    }
    final ManualAccounts manualAccounts = await container.read(
      manualAccountsProvider.future,
    );
    await manualAccounts.recordBalance(
      account: account,
      balanceCents: balanceCents,
      recordedDay: _recordedDay(body),
    );
    return _accountResponse(accountId);
  }

  Future<Response> _accountResponse(String accountId) async {
    container.read(spendDataChangedProvider.notifier).notify();
    final snapshot = await CategorizationSnapshot.load(container);
    final Account account = snapshot.accounts.firstWhere(
      (candidate) => candidate.id == accountId,
    );
    return jsonOk(snapshot.accountJson(account));
  }

  static AccountKind _requiredKind(Map<String, dynamic> body) {
    final kind = AccountKind.tryFromStorage(body.requiredString('kind'));
    if (kind != null) return kind;
    throw ArgumentError(
      'kind must be one of '
      '${AccountKind.values.map((kind) => kind.name).join(', ')}.',
    );
  }

  static CalendarDay _recordedDay(Map<String, dynamic> body) =>
      switch (body['recordedOn']) {
        final String day => DateTime.parse(day).calendarDay,
        _ => CalendarDay.today(),
      };
}
