import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_inventory/core/theme/theme_view_model.dart';

class _FailingThemeStore implements ThemePreferenceStore {
  @override
  String? getString(String key) => 'dark';

  @override
  Future<bool> setString(String key, String value) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads and persists dark/light theme preference', () async {
    SharedPreferences.setMockInitialValues({'inventory_theme': 'light'});
    final preferences = await SharedPreferences.getInstance();
    final model = ThemeViewModel(preferences);

    model.load();
    expect(model.mode, AppThemeMode.light);
    await model.toggle();
    expect(model.mode, AppThemeMode.dark);
    expect(preferences.getString('inventory_theme'), 'dark');
    model.dispose();
  });

  test('rapid mode changes persist the final selected mode', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final model = ThemeViewModel(preferences);

    final writes = [
      model.setMode(AppThemeMode.light),
      model.setMode(AppThemeMode.dark),
      model.setMode(AppThemeMode.light),
    ];
    await Future.wait(writes);

    expect(preferences.getString('inventory_theme'), 'light');
    model.dispose();
  });

  test('reverts the visible mode when saving the preference fails', () async {
    final model = ThemeViewModel.withStore(_FailingThemeStore())..load();

    final saved = await model.setMode(AppThemeMode.light);

    expect(saved, isFalse);
    expect(model.mode, AppThemeMode.dark);
    expect(model.isSaving, isFalse);
    model.dispose();
  });
}
