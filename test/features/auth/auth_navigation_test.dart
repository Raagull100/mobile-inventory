import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/theme/theme_view_model.dart';
import 'package:mobile_inventory/features/auth/repository/auth_repository.dart';
import 'package:mobile_inventory/features/auth/view/login_screen.dart';
import 'package:mobile_inventory/features/auth/view/staff_shell.dart';
import 'package:mobile_inventory/features/auth/viewmodel/auth_view_model.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/main.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/memory_token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('auth transitions clear protected routes from the stack', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final tokens = MemoryTokenStore();
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((request) async {
        if (request.url.path == '/auth/login') {
          return http.Response(
            jsonEncode({
              'token': 'session-token',
              'user': {
                'id': 'user-1',
                'name': 'Test Staff',
                'email': 'staff@example.com',
                'role': 'STAFF',
              },
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );
    final auth = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );
    final theme = ThemeViewModel(preferences)..load();
    await auth.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ThemeViewModel>.value(value: theme),
          Provider<ProductsRepository>.value(
            value: ProductsRepository(apiClient: api),
          ),
        ],
        child: const InventoryApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await auth.login('staff@example.com', 'password');
    await tester.pumpAndSettle();
    expect(find.byType(StaffShell), findsOneWidget);

    Get.to<void>(() => const Scaffold(body: Text('Protected product route')));
    await tester.pumpAndSettle();
    expect(find.text('Protected product route'), findsOneWidget);

    await auth.logout();
    await tester.pumpAndSettle();
    expect(find.text('Protected product route'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
    theme.dispose();
    api.dispose();
  });
}
