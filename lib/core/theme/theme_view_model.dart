import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode { dark, light }

abstract interface class ThemePreferenceStore {
  String? getString(String key);
  Future<bool> setString(String key, String value);
}

class SharedPreferencesThemeStore implements ThemePreferenceStore {
  const SharedPreferencesThemeStore(this.preferences);

  final SharedPreferences preferences;

  @override
  String? getString(String key) => preferences.getString(key);

  @override
  Future<bool> setString(String key, String value) =>
      preferences.setString(key, value);
}

class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel(SharedPreferences preferences)
    : _preferences = SharedPreferencesThemeStore(preferences);

  ThemeViewModel.withStore(this._preferences);

  static const _storageKey = 'inventory_theme';
  final ThemePreferenceStore _preferences;
  AppThemeMode _mode = AppThemeMode.dark;
  AppThemeMode _persistedMode = AppThemeMode.dark;
  bool _initialized = false;
  bool _disposed = false;
  bool _isSaving = false;
  int _writeGeneration = 0;
  Future<void> _writeQueue = Future<void>.value();

  AppThemeMode get mode => _mode;
  bool get isInitialized => _initialized;
  bool get isSaving => _isSaving;

  void load() {
    final stored = _preferences.getString(_storageKey);
    if (_disposed) return;
    _mode = stored == 'light' ? AppThemeMode.light : AppThemeMode.dark;
    _persistedMode = _mode;
    _initialized = true;
    notifyListeners();
  }

  Future<bool> setMode(AppThemeMode mode) async {
    final generation = ++_writeGeneration;
    _mode = mode;
    _isSaving = true;
    if (!_disposed) notifyListeners();
    final previousWrite = _writeQueue;
    final result = Completer<bool>();
    _writeQueue = previousWrite.catchError((Object _) {}).then((_) async {
      try {
        final saved = await _preferences.setString(_storageKey, mode.name);
        if (saved) _persistedMode = mode;
        result.complete(saved);
      } catch (_) {
        result.complete(false);
      }
    });
    final saved = await result.future;
    if (generation == _writeGeneration) {
      if (!saved) _mode = _persistedMode;
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
    return saved;
  }

  Future<bool> toggle() => setMode(
    _mode == AppThemeMode.dark ? AppThemeMode.light : AppThemeMode.dark,
  );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
