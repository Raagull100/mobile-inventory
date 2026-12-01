import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
  Future<bool> clearIfMatches(String token);
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'inventory_auth_token';
  final FlutterSecureStorage _storage;
  Future<void> _tail = Future<void>.value();

  Future<T> _exclusive<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        result.complete(await operation());
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  @override
  Future<String?> read() => _exclusive(() => _storage.read(key: _key));

  @override
  Future<void> write(String token) =>
      _exclusive(() => _storage.write(key: _key, value: token));

  @override
  Future<void> clear() => _exclusive(() => _storage.delete(key: _key));

  @override
  Future<bool> clearIfMatches(String token) => _exclusive(() async {
    if (await _storage.read(key: _key) != token) return false;
    await _storage.delete(key: _key);
    return true;
  });
}
