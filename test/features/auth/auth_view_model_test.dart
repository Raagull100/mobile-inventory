import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/auth/repository/auth_repository.dart';
import 'package:mobile_inventory/features/auth/viewmodel/auth_view_model.dart';

import '../../support/memory_token_store.dart';

http.Response jsonResponse(Object value, int status) =>
    http.Response(jsonEncode(value), status);

Map<String, Object> userJson({String id = 'user-1'}) => {
  'id': id,
  'name': 'Taylor Staff',
  'email': 'staff@example.test',
  'role': 'STAFF',
};

void main() {
  test('does not call /auth/me when there is no persisted token', () async {
    var calls = 0;
    final tokens = MemoryTokenStore();
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((_) async {
        calls++;
        return jsonResponse({}, 200);
      }),
    );
    final model = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );

    await model.initialize();

    expect(model.status, AuthStatus.signedOut);
    expect(calls, 0);
    model.dispose();
    api.dispose();
  });

  test('hydrates a valid stored token once', () async {
    var calls = 0;
    final tokens = MemoryTokenStore('valid-token');
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((request) async {
        calls++;
        expect(request.url.path, '/auth/me');
        expect(request.headers['authorization'], 'Bearer valid-token');
        return jsonResponse({'user': userJson()}, 200);
      }),
    );
    final model = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );

    await model.initialize();
    await model.initialize();

    expect(model.status, AuthStatus.signedIn);
    expect(model.user?.id, 'user-1');
    expect(calls, 1);
    model.dispose();
    api.dispose();
  });

  test(
    'clears an expired token but preserves it after recoverable server errors',
    () async {
      final tokens = MemoryTokenStore('expired-token');
      var returnServerError = false;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((_) async {
          if (returnServerError) {
            return jsonResponse({
              'error': {
                'code': 'INTERNAL_SERVER_ERROR',
                'message': 'Unavailable',
              },
            }, 500);
          }
          return jsonResponse({
            'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
          }, 401);
        }),
      );
      final model = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );

      await model.initialize();
      expect(model.status, AuthStatus.signedOut);
      expect(tokens.token, isNull);

      tokens.token = 'valid-token';
      returnServerError = true;
      await model.retrySession();
      expect(model.status, AuthStatus.recoverableError);
      expect(tokens.token, 'valid-token');
      expect(model.sessionError, 'Unavailable');
      model.dispose();
      api.dispose();
    },
  );

  test(
    'shows recoverable state if an expired token cannot be cleared',
    () async {
      final tokens = MemoryTokenStore('expired-token')
        ..failClear = true
        ..failClearIfMatches = true;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient(
          (_) async => jsonResponse({
            'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
          }, 401),
        ),
      );
      final model = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );

      await model.initialize();

      expect(model.status, AuthStatus.signedOut);
      expect(model.loginError, contains('could not be cleared'));
      expect(tokens.token, 'expired-token');
      model.dispose();
      api.dispose();
    },
  );

  test(
    'logs out locally on an expired token even if secure cleanup fails',
    () async {
      final tokens = MemoryTokenStore('valid-token');
      var isFirstRequest = true;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((_) async {
          if (isFirstRequest) {
            isFirstRequest = false;
            return jsonResponse({'user': userJson()}, 200);
          }
          return jsonResponse({
            'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
          }, 401);
        }),
      );
      final model = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );
      await model.initialize();
      tokens
        ..failClearIfMatches = true
        ..failClear = true;

      await expectLater(api.getJson('/protected'), throwsA(isA<ApiError>()));

      expect(model.status, AuthStatus.signedOut);
      expect(model.loginError, contains('Your session expired'));
      expect(tokens.token, 'valid-token');
      model.dispose();
      api.dispose();
    },
  );

  test(
    'deduplicates concurrent login submissions and saves the token',
    () async {
      final gate = Completer<http.Response>();
      var loginCalls = 0;
      final tokens = MemoryTokenStore();
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((request) {
          loginCalls++;
          expect(request.url.path, '/auth/login');
          expect(request.headers['authorization'], isNull);
          return gate.future;
        }),
      );
      final model = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );
      await model.initialize();

      final first = model.login('staff@example.test', 'password');
      final second = model.login('staff@example.test', 'password');
      await Future<void>.delayed(Duration.zero);
      expect(loginCalls, 1);
      gate.complete(
        jsonResponse({'token': 'new-token', 'user': userJson()}, 200),
      );
      expect((await first).id, (await second).id);
      expect(tokens.token, 'new-token');
      expect(model.status, AuthStatus.signedIn);
      model.dispose();
      api.dispose();
    },
  );

  test('ignores a pending hydration result after dispose', () async {
    final gate = Completer<http.Response>();
    final tokens = MemoryTokenStore('valid-token');
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((_) => gate.future),
    );
    final model = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );
    var notifications = 0;
    model.addListener(() => notifications++);

    final hydration = model.initialize();
    await Future<void>.delayed(Duration.zero);
    final beforeDispose = notifications;
    model.dispose();
    gate.complete(jsonResponse({'user': userJson()}, 200));
    await hydration;

    expect(notifications, beforeDispose);
    api.dispose();
  });

  test(
    'does not clear a newer login token when an old request returns 401',
    () async {
      final tokens = MemoryTokenStore('old-token');
      final oldRequest = Completer<http.Response>();
      var meCalls = 0;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((request) {
          if (request.url.path == '/auth/login') {
            return Future.value(
              jsonResponse({
                'token': 'new-token',
                'user': userJson(id: 'user-2'),
              }, 200),
            );
          }
          meCalls++;
          return oldRequest.future;
        }),
      );
      final model = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );
      final hydration = model.initialize();
      await Future<void>.delayed(Duration.zero);
      await model.login('staff@example.test', 'password');
      oldRequest.complete(
        jsonResponse({
          'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
        }, 401),
      );
      await hydration;

      expect(meCalls, 1);
      expect(tokens.token, 'new-token');
      expect(model.user?.id, 'user-2');
      expect(model.status, AuthStatus.signedIn);
      model.dispose();
      api.dispose();
    },
  );
}
