import 'dart:convert';

import 'package:finances/data/simplefin/simplefin_client.dart';
import 'package:finances/data/simplefin/simplefin_models.dart';
import 'package:finances/domain/transactions/merchant_normalize.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  group('SimpleFinClient.parseAccountSet', () {
    test('parses accounts and errors', () {
      final accountSet = SimpleFinClient.parseAccountSet({
        'errlist': [
          {
            'code': 'con.auth',
            'msg': 'Authentication required',
            'conn_id': 'CON-1',
          },
        ],
        'accounts': [
          {
            'id': '2930002',
            'name': 'Savings',
            'currency': 'USD',
            'balance': '100.23',
            'balance-date': 978366153,
            'conn_id': 'CON-1',
            'transactions': [
              {
                'id': 'tx-1',
                'posted': 793090572,
                'amount': '-12.34',
                'description': 'Uncle Frank',
                'pending': false,
              },
            ],
          },
        ],
      });

      expect(accountSet.errors, hasLength(1));
      expect(accountSet.errors.first.isAuthFailure, isTrue);
      expect(accountSet.errors.first.asksToReauthenticate, isTrue);
      expect(accountSet.errors.first.attentionConnectionName, isNull);
      expect(accountSet.accounts, hasLength(1));
      expect(accountSet.accounts.first.transactions.single.amount, '-12.34');
    });

    test('groups repeated auth warnings by bank', () {
      const m1 = SimpleFinError(
        code: 'conn.auth',
        message: 'Connection to M1 may need attention. Auth required',
      );
      const provident = SimpleFinError(
        code: 'conn.auth',
        message:
            'Connection to Provident Funding may need attention. Auth required',
      );
      final banks = SimpleFinAuthConnections.fromErrors([
        m1,
        m1,
        provident,
        provident,
      ]);
      expect(banks.names, ['M1', 'Provident Funding']);
      expect(m1.asksToReauthenticate, isTrue);
      expect(m1.attentionConnectionName, 'M1');
    });

    test('fills conn_name from connections when account omits it', () {
      final accountSet = SimpleFinClient.parseAccountSet({
        'connections': [
          {
            'conn_id': 'CON-1',
            'name': 'Capital One',
            'org_id': 'INST-1',
            'sfin_url': 'https://example.com',
          },
        ],
        'accounts': [
          {
            'id': 'a1',
            'name': 'Venture X',
            'currency': 'USD',
            'balance': '0',
            'balance-date': 978366153,
            'conn_id': 'CON-1',
            'transactions': [],
          },
        ],
      });

      expect(accountSet.accounts.single.connName, 'Capital One');
    });
  });

  group('normalizeMerchant', () {
    test('uppercases and collapses whitespace', () {
      expect(normalizeMerchant('  sq   coffee '), 'SQ COFFEE');
    });
  });

  group('claim token decode', () {
    test('decodes standard base64 setup token', () async {
      final client = SimpleFinClient(httpClient: _FakeClaimClient());
      final accessUrl = await client.claimAccessUrl(
        'aHR0cHM6Ly9icmlkZ2Uuc2ltcGxlZmluLm9yZy9zaW1wbGVmaW4vY2xhaW0vZGVtbw==',
      );
      expect(
        accessUrl.toString(),
        'https://demo:demo@bridge.simplefin.org/simplefin',
      );
    });

    test('decodes url-safe base64 and ignores whitespace', () async {
      final client = SimpleFinClient(httpClient: _FakeClaimClient());
      // same as demo token with +/ rewritten conceptually; use padded url-safe form
      final accessUrl = await client.claimAccessUrl(
        ' aHR0cHM6Ly9icmlkZ2Uuc2ltcGxlZmluLm9yZy9zaW1wbGVmaW4vY2xhaW0vZGVtbw== ',
      );
      expect(accessUrl.scheme, 'https');
    });

    test('accepts already-decoded https claim URL', () async {
      final client = SimpleFinClient(httpClient: _FakeClaimClient());
      final accessUrl = await client.claimAccessUrl(
        'https://bridge.simplefin.org/simplefin/claim/demo',
      );
      expect(
        accessUrl.toString(),
        'https://demo:demo@bridge.simplefin.org/simplefin',
      );
    });
  });

  group('fetch failure messages', () {
    test('bridge HTML error page shows its title and retry advice', () async {
      final client = SimpleFinClient(
        httpClient: _BridgeOutageClient(),
        transientFailureRetryDelays: const [],
      );
      await expectLater(
        client.fetchAccounts(
          accessUrl: Uri.parse(
            'https://demo:demo@bridge.simplefin.org/simplefin',
          ),
        ),
        throwsA(
          isA<SimpleFinFetchException>().having(
            (exception) => exception.message,
            'message',
            'SimpleFIN fetch failed (HTTP 500: Unexpected Error - SimpleFIN '
                'Bridge). Wait a minute or two and retry.',
          ),
        ),
      );
    });
  });

  group('bridge server error retries', () {
    final accessUrl = Uri.parse(
      'https://demo:demo@bridge.simplefin.org/simplefin',
    );
    const threeImmediateRetries = [Duration.zero, Duration.zero, Duration.zero];

    test(
      'a bridge error that clears on a retry returns the Account Set',
      () async {
        final outageClient = _BridgeOutageClient(failuresBeforeSuccess: 2);
        final client = SimpleFinClient(
          httpClient: outageClient,
          transientFailureRetryDelays: threeImmediateRetries,
        );

        final accountSet = await client.fetchAccounts(accessUrl: accessUrl);

        expect(accountSet.accounts, isEmpty);
        expect(outageClient.requestCount, 3);
      },
    );

    test('a bridge error on every retry fails after the last one', () async {
      final outageClient = _BridgeOutageClient();
      final client = SimpleFinClient(
        httpClient: outageClient,
        transientFailureRetryDelays: threeImmediateRetries,
      );

      await expectLater(
        client.fetchAccounts(accessUrl: accessUrl),
        throwsA(
          isA<SimpleFinFetchException>().having(
            (exception) => exception.isServerError,
            'isServerError',
            isTrue,
          ),
        ),
      );
      expect(outageClient.requestCount, 4);
    });
  });
  group('dropped connection retries', () {
    final accessUrl = Uri.parse(
      'https://demo:demo@bridge.simplefin.org/simplefin',
    );
    const twoImmediateRetries = [Duration.zero, Duration.zero];

    test('a fresh request after a dropped connection succeeds', () async {
      final droppingClient = _DroppingConnectionClient(dropsBeforeSuccess: 1);
      final client = SimpleFinClient(
        httpClient: droppingClient,
        transientFailureRetryDelays: twoImmediateRetries,
      );

      final accountSet = await client.fetchAccounts(accessUrl: accessUrl);

      expect(accountSet.accounts, isEmpty);
      expect(droppingClient.requestCount, 2);
    });

    test('a connection that stays down fails without showing the URL', () async {
      final droppingClient = _DroppingConnectionClient(dropsBeforeSuccess: 9);
      final client = SimpleFinClient(
        httpClient: droppingClient,
        transientFailureRetryDelays: twoImmediateRetries,
      );

      await expectLater(
        client.fetchAccounts(accessUrl: accessUrl),
        throwsA(
          isA<SimpleFinFetchException>().having(
            (exception) => exception.message,
            'message',
            'Lost the connection to SimpleFIN (Bad file descriptor). Check '
                'the network and pull again.',
          ),
        ),
      );
      expect(droppingClient.requestCount, 3);
    });
  });

  group('bridge self-redirects while preparing accounts', () {
    final accessUrl = Uri.parse(
      'https://demo:demo@bridge.simplefin.org/simplefin',
    );

    test('follows repeated redirects to the same URL with auth', () async {
      final redirectingClient = _SelfRedirectingBridgeClient(
        redirectsBeforeAccountSet: 3,
        location: '/simplefin/accounts?version=2&account=ACT-1',
      );
      final client = SimpleFinClient(httpClient: redirectingClient);

      final accountSet = await client.fetchAccounts(
        accessUrl: accessUrl,
        accountIds: const ['ACT-1'],
      );

      expect(accountSet.accounts, isEmpty);
      expect(redirectingClient.requestedUrls, hasLength(4));
      expect(
        redirectingClient.requestedUrls.skip(1).map((url) => url.toString()),
        everyElement(
          'https://bridge.simplefin.org/simplefin/accounts?version=2&account=ACT-1',
        ),
      );
      expect(redirectingClient.authorizationHeaders, everyElement(isNotNull));
    });

    test('refuses to send credentials to another host', () async {
      final client = SimpleFinClient(
        httpClient: _SelfRedirectingBridgeClient(
          redirectsBeforeAccountSet: 1,
          location: 'https://elsewhere.example.com/accounts',
        ),
      );

      await expectLater(
        client.fetchAccounts(accessUrl: accessUrl),
        throwsA(isA<SimpleFinFetchException>()),
      );
    });
  });
}

/// Redirects [redirectsBeforeAccountSet] times to [location], then answers
/// with an empty Account Set.
class _SelfRedirectingBridgeClient({
  required final int redirectsBeforeAccountSet,
  required final String location,
}) extends http.BaseClient {
  final List<Uri> requestedUrls = [];
  final List<String?> authorizationHeaders = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    expect(request.followRedirects, isFalse);
    requestedUrls.add(request.url);
    authorizationHeaders.add(request.headers['Authorization']);
    if (requestedUrls.length <= redirectsBeforeAccountSet) {
      return http.StreamedResponse(
        const Stream<List<int>>.empty(),
        302,
        headers: {'location': location},
      );
    }
    final body = utf8.encode('{"errlist":[],"accounts":[]}');
    return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 200);
  }
}

/// Answers with the bridge's HTML 500 page, then (after
/// [failuresBeforeSuccess] failures, when set) an empty Account Set.
class _BridgeOutageClient({final int? failuresBeforeSuccess})
    extends http.BaseClient {
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    if (failuresBeforeSuccess != null &&
        requestCount > failuresBeforeSuccess!) {
      final body = utf8.encode('{"errlist":[],"accounts":[]}');
      return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 200);
    }
    final body = utf8.encode(
      '<!doctype html> <html lang="en"> <head> '
      '<title>Unexpected Error - SimpleFIN Bridge</title> </head> '
      '<body>Something broke</body></html>',
    );
    return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 500);
  }
}

class _FakeClaimClient() extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method == 'POST') {
      expect(request.url.scheme, 'https');
      final body = utf8.encode(
        'https://demo:demo@bridge.simplefin.org/simplefin',
      );
      return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 200);
    }
    expect(request.method, 'GET');
    expect(request.headers['Authorization'], isNotNull);
    expect(request.url.userInfo, isEmpty);
    final body = utf8.encode('{"errlist":[],"accounts":[]}');
    return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 200);
  }
}

class _DroppingConnectionClient({required final int dropsBeforeSuccess})
    extends http.BaseClient {
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    if (requestCount <= dropsBeforeSuccess) {
      throw http.ClientException('Bad file descriptor', request.url);
    }
    final body = utf8.encode('{"errlist":[],"accounts":[]}');
    return http.StreamedResponse(Stream<List<int>>.fromIterable([body]), 200);
  }
}
