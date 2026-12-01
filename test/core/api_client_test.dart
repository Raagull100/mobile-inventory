import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/network/api_error.dart';

import '../support/memory_token_store.dart';

void main() {
  test(
    'sends bearer token and deduplicates only overlapping GET requests',
    () async {
      final tokens = MemoryTokenStore('jwt-a');
      final gate = Completer<http.Response>();
      var requestCount = 0;
      http.Request? captured;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((request) {
          requestCount++;
          captured = request;
          return gate.future;
        }),
      );

      final first = api.getJson('/auth/me');
      await Future<void>.delayed(Duration.zero);
      final second = api.getJson('/auth/me');
      await Future<void>.delayed(Duration.zero);
      expect(requestCount, 1);
      expect(captured?.headers['authorization'], 'Bearer jwt-a');

      gate.complete(
        http.Response(
          jsonEncode({
            'user': {'id': 'u1'},
          }),
          200,
        ),
      );
      expect(await first, await second);
      expect(await api.getJson('/auth/me'), {
        'user': {'id': 'u1'},
      });
      expect(
        requestCount,
        2,
        reason: 'settled GET responses must not be cached',
      );
      api.dispose();
    },
  );

  test(
    'parses backend errors and calls unauthorized handler with the failed token',
    () async {
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('expired-token'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {
                'code': 'TOKEN_EXPIRED',
                'message': 'Sign in again',
                'details': {'source': 'jwt'},
              },
            }),
            401,
          ),
        ),
      );
      String? failedToken;
      api.onUnauthorized = (token) async => failedToken = token;

      await expectLater(
        api.getJson('/auth/me'),
        throwsA(
          isA<ApiError>().having(
            (error) => error.code,
            'code',
            'TOKEN_EXPIRED',
          ),
        ),
      );
      expect(failedToken, 'expired-token');
      api.dispose();
    },
  );

  test('preserves an API path prefix in the configured base URL', () async {
    http.Request? captured;
    final api = ApiClient(
      baseUri: Uri.parse('https://inventory.example.test/api'),
      tokenStore: MemoryTokenStore(),
      client: MockClient((request) async {
        captured = request;
        return http.Response('{"ok":true}', 200);
      }),
    );

    await api.getJson('/auth/me');

    expect(captured?.url.path, '/api/auth/me');
    expect(captured?.url.hasQuery, isFalse);
    expect(captured?.url.hasFragment, isFalse);
    expect(
      captured?.url.toString(),
      'https://inventory.example.test/api/auth/me',
    );
    api.dispose();
  });

  test('rejects base URLs that contain a query or fragment', () {
    ApiClient createClient(String value) => ApiClient(
      baseUri: Uri.parse(value),
      tokenStore: MemoryTokenStore(),
      client: MockClient((_) async => http.Response('{}', 200)),
    );

    expect(
      () => createClient('https://inventory.example.test/api?tenant=one'),
      throwsArgumentError,
    );
    expect(
      () => createClient('https://inventory.example.test/api#section'),
      throwsArgumentError,
    );
  });

  test('sends explicit PUT, PATCH, and DELETE methods', () async {
    final methods = <String>[];
    final api = ApiClient(
      baseUri: Uri.parse('https://inventory.example.test/api'),
      tokenStore: MemoryTokenStore('jwt'),
      client: MockClient((request) async {
        methods.add(request.method);
        return http.Response('{"ok":true}', 200);
      }),
    );

    await api.putJson('/products/p1', body: {'name': 'Updated'});
    await api.patchJson('/products/p1/status', body: {'isActive': false});
    await api.deleteJson('/products/p1');

    expect(methods, ['PUT', 'PATCH', 'DELETE']);
    api.dispose();
  });

  test('sends query parameters separately from the request path', () async {
    http.Request? captured;
    final api = ApiClient(
      baseUri: Uri.parse('https://inventory.example.test/api'),
      tokenStore: MemoryTokenStore(),
      client: MockClient((request) async {
        captured = request;
        return http.Response('{"items":[]}', 200);
      }),
    );

    await api.getJson('/products?q=desk%20lamp&page=2&tag=a&tag=b');

    expect(captured?.url.path, '/api/products');
    expect(captured?.url.queryParameters['q'], 'desk lamp');
    expect(captured?.url.queryParameters['page'], '2');
    expect(captured?.url.queryParametersAll['tag'], ['a', 'b']);
    api.dispose();
  });

  test(
    'clearing dedupe references does not cancel the active request',
    () async {
      final gate = Completer<http.Response>();
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('jwt-a'),
        client: MockClient((_) => gate.future),
      );
      final request = api.getJson('/auth/me');
      await Future<void>.delayed(Duration.zero);
      api.clearInFlightGets();
      gate.complete(http.Response('{"user":{}}', 200));
      expect(await request, {'user': {}});
      api.dispose();
    },
  );
}
