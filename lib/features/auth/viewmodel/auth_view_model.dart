import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../models/auth_user.dart';
import '../repository/auth_repository.dart';

enum AuthStatus { initializing, signedOut, signedIn, recoverableError }

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required this.repository, required this.apiClient}) {
    apiClient.onUnauthorized = _handleUnauthorized;
  }

  final AuthRepository repository;
  final ApiClient apiClient;
  AuthStatus _status = AuthStatus.initializing;
  AuthUser? _user;
  bool _isSubmitting = false;
  bool _isLoggingOut = false;
  String? _loginError;
  String? _sessionError;
  bool _initialized = false;
  bool _disposed = false;
  int _epoch = 0;
  Future<AuthUser>? _loginInFlight;

  AuthStatus get status => _status;
  AuthUser? get user => _user;
  bool get isSubmitting => _isSubmitting;
  bool get isLoggingOut => _isLoggingOut;
  String? get loginError => _loginError;
  String? get sessionError => _sessionError;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await hydrateSession();
  }

  Future<void> hydrateSession() async {
    final epoch = ++_epoch;
    _status = AuthStatus.initializing;
    _sessionError = null;
    _notify();
    try {
      final token = await repository.readToken();
      if (!_isCurrent(epoch)) return;
      if (token == null || token.isEmpty) {
        _user = null;
        _status = AuthStatus.signedOut;
        _notify();
        return;
      }
      _user = await repository.fetchMe();
      if (!_isCurrent(epoch)) return;
      _status = AuthStatus.signedIn;
      _notify();
    } catch (error) {
      if (!_isCurrent(epoch)) return;
      if (error is ApiError &&
          (error.status == 401 || error.code == 'USER_NOT_FOUND')) {
        try {
          await repository.clearToken();
        } catch (_) {
          if (!_isCurrent(epoch)) return;
          _user = null;
          _status = AuthStatus.recoverableError;
          _sessionError =
              'Your session expired, but the saved sign-in could not be cleared. Retry or sign out.';
          _notify();
          return;
        }
        if (!_isCurrent(epoch)) return;
        _user = null;
        _status = AuthStatus.signedOut;
        _sessionError = null;
      } else {
        _user = null;
        _status = AuthStatus.recoverableError;
        _sessionError = _messageFor(
          error,
          'Could not verify your saved session.',
        );
      }
      _notify();
    }
  }

  Future<AuthUser> login(String email, String password) async {
    final existing = _loginInFlight;
    if (existing != null) return existing;

    final epoch = ++_epoch;
    _isSubmitting = true;
    _loginError = null;
    _notify();
    late Future<AuthUser> request;
    request = _performLogin(email, password, epoch).whenComplete(() {
      if (identical(_loginInFlight, request)) _loginInFlight = null;
      if (_isCurrent(epoch)) {
        _isSubmitting = false;
        _notify();
      }
    });
    _loginInFlight = request;
    return request;
  }

  Future<AuthUser> _performLogin(
    String email,
    String password,
    int epoch,
  ) async {
    try {
      final user = await repository.login(email, password);
      if (_isCurrent(epoch)) {
        _user = user;
        _status = AuthStatus.signedIn;
        _loginError = null;
        _sessionError = null;
        _notify();
      }
      return user;
    } catch (error) {
      if (_isCurrent(epoch)) {
        _status = AuthStatus.signedOut;
        _loginError = _messageFor(
          error,
          'Unable to sign in. Please try again.',
        );
        _notify();
      }
      rethrow;
    }
  }

  Future<void> retrySession() => hydrateSession();

  Future<void> logout() async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;
    _notify();
    try {
      await repository.clearToken();
    } catch (_) {
      _isLoggingOut = false;
      _notify();
      rethrow;
    }
    ++_epoch;
    apiClient.clearInFlightGets();
    _user = null;
    _status = AuthStatus.signedOut;
    _sessionError = null;
    _loginError = null;
    _isSubmitting = false;
    _isLoggingOut = false;
    _notify();
  }

  Future<void> _handleUnauthorized(String? failedToken) async {
    if (_disposed || failedToken == null || failedToken.isEmpty) return;
    try {
      final didClear = await repository.clearTokenIfMatches(failedToken);
      if (!didClear || _disposed) return;
      _finishUnauthorizedLogout(cleanupFailed: false);
    } catch (_) {
      if (_disposed) return;
      // Do not let an old request sign out a newer session if keychain access
      // failed. If the token cannot be read, fail closed and leave login open.
      bool failedTokenStillCurrent;
      try {
        failedTokenStillCurrent = await repository.readToken() == failedToken;
      } catch (_) {
        failedTokenStillCurrent = true;
      }
      if (!failedTokenStillCurrent || _disposed) return;
      _finishUnauthorizedLogout(cleanupFailed: true);
    }
  }

  void _finishUnauthorizedLogout({required bool cleanupFailed}) {
    ++_epoch;
    apiClient.clearInFlightGets();
    _user = null;
    _status = AuthStatus.signedOut;
    _sessionError = null;
    _loginError = cleanupFailed
        ? 'Your session expired, but the saved sign-in could not be cleared. Please sign in again.'
        : 'Your session expired. Please sign in again.';
    _isSubmitting = false;
    _notify();
  }

  bool _isCurrent(int epoch) => !_disposed && epoch == _epoch;

  String _messageFor(Object error, String fallback) {
    if (error is ApiError) return error.message;
    if (error is FormatException) {
      return 'The server returned an invalid response.';
    }
    return fallback;
  }

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    apiClient.onUnauthorized = null;
    super.dispose();
  }
}
