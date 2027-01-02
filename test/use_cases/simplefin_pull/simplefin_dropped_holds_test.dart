import 'dart:convert';
import 'dart:io';

import 'package:ethan_sync/ethan_sync.dart';
import 'package:finances/data/repositories/account_balance_snapshots_repository.dart';
import 'package:finances/data/repositories/accounts_repository.dart';
import 'package:finances/data/repositories/transactions_repository.dart';
import 'package:finances/data/simplefin/simplefin_client.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/data/sync/powersync_schema.dart';
import 'package:finances/domain/transactions/transaction.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_account_mapper.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_dropped_holds.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_pull_outcome_accumulator.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_pull_windows.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_transaction_mapper.dart';
import 'package:finances/use_cases/simplefin_pull/simplefin_window_ingester.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powersync/sqlite_async.dart';

/// One charge as the bank lists it; no [postedOn] while it is a hold.
class const _BankCharge(
  final String id, {
  required final String amount,
  required final DateTime boughtOn,
  final DateTime? postedOn,
  final String description = 'Corner Market',
  final bool namesPurchaseDate = true,
}) {
  Map<String, Object?> toJson() => {
    'id': id,
    'amount': amount,
    'description': description,
    'posted': (postedOn?.millisecondsSinceEpoch ?? 0) ~/ 1000,
    if (namesPurchaseDate)
      'transacted_at': boughtOn.millisecondsSinceEpoch ~/ 1000,
    if (postedOn == null) 'pending': true,
  };
}

/// A bank behind SimpleFIN, which leaves out what was bought before the
/// requested start, whenever it posted.
class _Bank() {
  List<_BankCharge> charges = [];
  List<Map<String, Object?>> errors = [];
  int statusCode = 200;

  http.Client get client => MockClient((request) async {
    if (statusCode != 200) return http.Response('bridge error', statusCode);
    final int startSeconds = int.parse(
      request.url.queryParameters['start-date']!,
    );
    return http.Response(
      jsonEncode({
        'errlist': errors,
        'accounts': [
          {
            'id': 'card',
            'name': 'Card',
            'currency': 'USD',
            'balance': '-100.00',
            'balance-date': 1,
            'conn_id': 'bank',
            'transactions': [
              for (final charge in charges)
                if (charge.boughtOn.millisecondsSinceEpoch ~/ 1000 >=
                    startSeconds)
                  charge.toJson(),
            ],
          },
        ],
      }),
      200,
    );
  });
}

void main() {
  late Directory emptySnapshot;
  late SqliteConnection database;
  late TransactionsRepository transactions;
  late _Bank bank;

  DateTime march(int day, [int hour = 12]) => DateTime.utc(2026, 3, day, hour);

  final earlierSettledCharge = _BankCharge(
    'earlier',
    amount: '-20.00',
    boughtOn: march(1),
    postedOn: march(2),
    description: 'Bookshop',
  );
  final hold = _BankCharge('hold', amount: '-132.86', boughtOn: march(9));

  setUp(() async {
    emptySnapshot = Directory.systemTemp.createTempSync('dropped_holds');
    database = await RealDataSnapshot(emptySnapshot).openWith(financesSchema);
    transactions = TransactionsRepository(database);
    bank = _Bank();
  });

  tearDown(() async {
    await database.close();
    emptySnapshot.deleteSync(recursive: true);
  });

  Future<SimpleFinWindowIngestResult> pullOn(
    DateTime now, {
    DateTime? lastPull,
  }) =>
      SimpleFinWindowIngester(
        client: SimpleFinClient(
          httpClient: bank.client,
          transientFailureRetryDelays: const [],
        ),
        accountMapper: SimpleFinAccountMapper(
          accountsRepository: AccountsRepository(database),
          snapshotsRepository: AccountBalanceSnapshotsRepository(database),
        ),
        transactionMapper: SimpleFinTransactionMapper(
          transactionsRepository: transactions,
        ),
        droppedHolds: SimpleFinDroppedHolds(
          transactionsRepository: transactions,
        ),
      ).ingest(
        accessUrl: Uri.parse('https://user:secret@bridge.test/simplefin'),
        window: SimpleFinPullWindows.sinceLastPull(
          lastPull: lastPull ?? now.subtract(const Duration(days: 1)),
          now: now,
        ).single,
        syncedAt: now,
        outcomes: SimpleFinPullOutcomeAccumulator(),
        newlyInsertedByAccountExternalId: {},
      );

  Future<Map<String, BankTransaction>> rowsById() async => {
    for (final row in await transactions.listAll()) row.externalId: row,
  };

  Future<void> pullHoldOnMarch10() async {
    bank.charges = [earlierSettledCharge, hold];
    await pullOn(march(10));
    expect((await rowsById())['hold']!.pending, isTrue);
  }

  _BankCharge finalCharge(
    String id, {
    required String amount,
    String description = 'Corner Market*X1',
  }) => _BankCharge(
    id,
    amount: amount,
    boughtOn: march(10),
    postedOn: march(11),
    description: description,
  );

  Future<void> noteHold(String note) async => transactions.setNote(
    transactionId: (await rowsById())['hold']!.id,
    note: note,
  );

  group('a hold the bank replaced', () {
    test('by a lower charge is removed', () async {
      await pullHoldOnMarch10();
      bank.charges = [
        earlierSettledCharge,
        finalCharge('final', amount: '-102.85'),
      ];
      final ingestResult = await pullOn(march(11, 18));

      expect((await rowsById()).keys, unorderedEquals(['earlier', 'final']));
      expect(ingestResult.removedHolds.single.externalId, 'hold');
    });

    test('by split charges is removed, and every part stays', () async {
      await pullHoldOnMarch10();
      bank.charges = [
        earlierSettledCharge,
        finalCharge('part 1', amount: '-89.04'),
        finalCharge('part 2', amount: '-6.07'),
      ];
      await pullOn(march(11, 18));

      expect(
        (await rowsById()).keys,
        unorderedEquals(['earlier', 'part 1', 'part 2']),
      );
    });

    test('by the same amount under a new id hands over its note', () async {
      await pullHoldOnMarch10();
      await noteHold('Party food');
      bank.charges = [
        earlierSettledCharge,
        finalCharge('final', amount: '-132.86'),
      ];
      await pullOn(march(11, 18));

      final Map<String, BankTransaction> rows = await rowsById();
      expect(rows.keys, unorderedEquals(['earlier', 'final']));
      expect(rows['final']!.note, 'Party food');
    });
  });

  test('a hold that expires without a charge is removed', () async {
    await pullHoldOnMarch10();
    bank.charges = [earlierSettledCharge];
    await pullOn(march(16));

    expect((await rowsById()).keys, ['earlier']);
  });

  group('a note whose final charge is uncertain', () {
    test('keeps its hold for 10 days, then goes with it', () async {
      await pullHoldOnMarch10();
      await noteHold('Party food');
      bank.charges = [
        earlierSettledCharge,
        finalCharge('final', amount: '-102.85'),
      ];

      await pullOn(march(12));
      final Map<String, BankTransaction> rowsWhileWaiting = await rowsById();
      expect(rowsWhileWaiting['hold']!.note, 'Party food');
      expect(rowsWhileWaiting['final']!.note, isNull);

      await pullOn(march(20));
      final Map<String, BankTransaction> rowsAfterwards = await rowsById();
      expect(rowsAfterwards, isNot(contains('hold')));
      expect(rowsAfterwards['final']!.note, isNull);
    });

    test('is not given to either of two equal charges', () async {
      await pullHoldOnMarch10();
      await noteHold('Party food');
      bank.charges = [
        earlierSettledCharge,
        finalCharge('one', amount: '-132.86'),
        finalCharge('other', amount: '-132.86'),
      ];
      await pullOn(march(12));

      final Map<String, BankTransaction> rows = await rowsById();
      expect(rows['hold']!.note, 'Party food');
      expect(rows['one']!.note, isNull);
      expect(rows['other']!.note, isNull);
    });
  });

  group('a real pending purchase', () {
    test('stays while the bank reports it, dated by the purchase', () async {
      await pullHoldOnMarch10();
      await pullOn(march(11));
      await pullOn(march(15));

      final BankTransaction heldRow = (await rowsById())['hold']!;
      expect(heldRow.pending, isTrue);
      expect(heldRow.postedAtMillis, hold.boughtOn.millisecondsSinceEpoch);
    });

    test('settles in place when it posts days after the purchase', () async {
      await pullHoldOnMarch10();
      await noteHold('Party food');
      final String rowId = (await rowsById())['hold']!.id;
      bank.charges = [
        earlierSettledCharge,
        _BankCharge(
          'hold',
          amount: '-132.86',
          boughtOn: march(9),
          postedOn: march(14),
        ),
      ];
      await pullOn(march(15));

      final BankTransaction settledRow = (await rowsById())['hold']!;
      expect(settledRow.id, rowId);
      expect(settledRow.pending, isFalse);
      expect(settledRow.note, 'Party food');
    });

    test('stays when bought before the days the pull asked about', () async {
      await pullHoldOnMarch10();
      bank.charges = [
        _BankCharge(
          'new',
          amount: '-5.00',
          boughtOn: march(30),
          postedOn: march(31),
        ),
      ];
      await pullOn(
        DateTime.utc(2026, 4, 20),
        lastPull: DateTime.utc(2026, 4, 19),
      );

      expect((await rowsById()).keys, contains('hold'));
    });

    test('stays when the bank never said when it was made', () async {
      bank.charges = [
        earlierSettledCharge,
        _BankCharge(
          'undated',
          amount: '-7.00',
          boughtOn: march(9),
          namesPurchaseDate: false,
        ),
      ];
      await pullOn(march(10));
      bank.charges = [earlierSettledCharge];
      await pullOn(march(11));

      expect((await rowsById()).keys, contains('undated'));
    });

    test('dated noon today is still removable after a 06:00 pull', () async {
      bank.charges = [
        earlierSettledCharge,
        _BankCharge('noon', amount: '-7.00', boughtOn: march(10)),
      ];
      await pullOn(march(10, 11));
      await pullOn(march(11, 11));
      expect((await rowsById()).keys, contains('noon'));

      bank.charges = [earlierSettledCharge];
      await pullOn(march(12, 11));
      expect((await rowsById()).keys, isNot(contains('noon')));
    });
  });

  group('nothing is removed when', () {
    setUp(pullHoldOnMarch10);

    Future<void> expectHoldStays() async =>
        expect((await rowsById()).keys, contains('hold'));

    test('the pull fails', () async {
      bank.statusCode = 500;
      await expectLater(
        pullOn(march(11)),
        throwsA(isA<SimpleFinFetchException>()),
      );
      await expectHoldStays();
    });

    for (final (String reason, Map<String, Object?> error) in [
      ('the bank needs attention', {'code': 'con.auth', 'conn_id': 'bank'}),
      ('the account failed', {'code': 'act.failed', 'account_id': 'card'}),
      ('an error names no bank', {'code': 'gen.', 'msg': 'Partial data'}),
    ]) {
      test(reason, () async {
        bank.charges = [earlierSettledCharge];
        bank.errors = [error];
        await pullOn(march(11));
        await expectHoldStays();
      });
    }

    test('the account comes back without any charges', () async {
      bank.charges = [];
      await pullOn(march(11));
      await expectHoldStays();
    });

    test('older charges we know of are missing from the reply too', () async {
      bank.charges = [finalCharge('final', amount: '-5.00')];
      await pullOn(march(12));
      await expectHoldStays();
    });
  });

  test('an error about another bank does not keep a dropped hold', () async {
    await pullHoldOnMarch10();
    bank.charges = [earlierSettledCharge];
    bank.errors = [
      {'code': 'con.auth', 'conn_id': 'another bank'},
    ];
    await pullOn(march(11));

    expect((await rowsById()).keys, ['earlier']);
  });

  test(
    'a pending row stored with the pull time is left for the owner',
    () async {
      await pullHoldOnMarch10();
      final int storedAt = march(10).millisecondsSinceEpoch;
      await database.execute(
        "UPDATE transactions SET posted_at = ? WHERE external_id = 'hold'",
        [storedAt],
      );
      bank.charges = [earlierSettledCharge];
      await pullOn(march(11));

      expect((await rowsById()).keys, contains('hold'));
    },
  );
}
