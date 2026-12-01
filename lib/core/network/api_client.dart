import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../storage/token_store.dart';
import 'api_error.dart';

typedef UnauthorizedHandler = Future<void> Function(String? failedToken);

Uri defaultApiBaseUri() {
  const configured = String.fromEnvironment('API_BASE_URL');
  if (configured.isNotEmpty) {
    final uri = Uri.parse(configured);
    if (kReleaseMode && (uri.scheme != 'https' || uri.host.isEmpty)) {
      throw StateError('API_BASE_URL must be an HTTPS URL for release builds.');
    }
    return uri;
  }
  if (kReleaseMode) {
    throw StateError(
      'Set API_BASE_URL to an HTTPS backend URL for release builds.',
    );
  }
  if (kIsWeb) return Uri.parse('http://localhost:4000');
  if (Platform.isAndroid) return Uri.parse('http://10.0.2.2:4000');
  return Uri.parse('http://localhost:4000');
}

class ApiClient {
  ApiClient({
    required this.baseUri,
    required this.tokenStore,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client() {
    if (baseUri.hasQuery || baseUri.hasFragment) {
      throw ArgumentError('API base URL must not include a query or fragment.');
    }
  }

  final Uri baseUri;
  final TokenStore tokenStore;
  final http.Client _client;
  final Duration timeout;
  final Map<String, Future<Map<String, dynamic>>> _inFlightGets = {};
  UnauthorizedHandler? onUnauthorized;

  Future<Map<String, dynamic>> getJson(
    String path, {
    bool deduplicate = true,
    bool skipUnauthorizedHandler = false,
  }) async {
    final token = await tokenStore.read();
    final uri = _resolve(path);
    final key = '${token ?? ''}::$uri';
    if (deduplicate) {
      final existing = _inFlightGets[key];
      if (existing != null) return existing;
    }

    final request = _send(
      'GET',
      uri,
      token: token,
      skipUnauthorizedHandler: skipUnauthorizedHandler,
    );
    if (!deduplicate) return request;
    _inFlightGets[key] = request;
    try {
      return await request;
    } finally {
      if (identical(_inFlightGets[key], request)) _inFlightGets.remove(key);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, Object?> body,
    bool authenticated = true,
    bool skipUnauthorizedHandler = false,
  }) async {
    final token = authenticated ? await tokenStore.read() : null;
    return _send(
      'POST',
      _resolve(path),
      token: token,
      body: body,
      skipUnauthorizedHandler: skipUnauthorizedHandler,
    );
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    required Map<String, Object?> body,
    bool authenticated = true,
  }) => _sendWithBody('PUT', path, body, authenticated: authenticated);

  Future<Map<String, dynamic>> patchJson(
    String path, {
    required Map<String, Object?> body,
    bool authenticated = true,
  }) => _sendWithBody('PATCH', path, body, authenticated: authenticated);

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Map<String, Object?>? body,
    bool authenticated = true,
  }) async {
    final token = authenticated ? await tokenStore.read() : null;
    return _send('DELETE', _resolve(path), token: token, body: body);
  }

  Future<Map<String, dynamic>> _sendWithBody(
    String method,
    String path,
    Map<String, Object?> body, {
    required bool authenticated,
  }) async {
    final token = authenticated ? await tokenStore.read() : null;
    return _send(method, _resolve(path), token: token, body: body);
  }

  Uri _resolve(String path) {
    final parsed = Uri.parse(path);
    final relativePath = parsed.path.startsWith('/')
        ? parsed.path.substring(1)
        : parsed.path;
    final basePath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    return baseUri.replace(
      path: '$basePath$relativePath',
      query: parsed.hasQuery ? parsed.query : null,
    );
  }

  Future<Map<String, dynamic>> _send(
    String method,
    Uri uri, {
    String? token,
    Map<String, Object?>? body,
    bool skipUnauthorizedHandler = false,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    late http.Response response;
    try {
      final encodedBody = body == null ? null : jsonEncode(body);
      final request = switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'POST' => _client.post(uri, headers: headers, body: encodedBody),
        'PUT' => _client.put(uri, headers: headers, body: encodedBody),
        'PATCH' => _client.patch(uri, headers: headers, body: encodedBody),
        'DELETE' => _client.delete(uri, headers: headers, body: encodedBody),
        _ => throw ArgumentError.value(
          method,
          'method',
          'Unsupported HTTP method',
        ),
      };
      response = await request.timeout(timeout);
    } on TimeoutException {
      throw const ApiError(
        status: 0,
        code: 'NETWORK_ERROR',
        message: 'The server took too long to respond.',
      );
    } on SocketException {
      throw const ApiError(
        status: 0,
        code: 'NETWORK_ERROR',
        message: 'Could not connect to the server.',
      );
    } on http.ClientException {
      throw const ApiError(
        status: 0,
        code: 'NETWORK_ERROR',
        message: 'Could not connect to the server.',
      );
    }

    final decoded = _decodeBody(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded?['error'];
      final payload = error is Map<String, dynamic>
          ? error
          : const <String, dynamic>{};
      if (response.statusCode == 401 && !skipUnauthorizedHandler) {
        try {
          await onUnauthorized?.call(token);
        } catch (_) {
          // Preserve the API error even if local token cleanup fails.
        }
      }
      throw ApiError(
        status: response.statusCode,
        code: payload['code'] is String
            ? payload['code'] as String
            : 'HTTP_ERROR',
        message: payload['message'] is String
            ? payload['message'] as String
            : 'Request failed (${response.statusCode}).',
        details: payload['details'],
      );
    }
    if (response.statusCode == 204) return <String, dynamic>{};
    if (decoded == null) {
      throw const ApiError(
        status: 502,
        code: 'INVALID_RESPONSE',
        message: 'The server returned an unreadable response.',
      );
    }
    return decoded;
  }

  Map<String, dynamic>? _decodeBody(String body) {
    if (body.isEmpty) return null;
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }

  /// Drops dedupe references. Existing HTTP requests are not cancelled.
  void clearInFlightGets() => _inFlightGets.clear();

  void dispose() => _client.close();
}
