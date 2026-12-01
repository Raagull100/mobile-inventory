import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/theme/app_theme.dart';
import 'package:mobile_inventory/core/theme/theme_view_model.dart';
import 'package:mobile_inventory/core/widgets/app_confirm_dialog.dart';
import 'package:mobile_inventory/features/auth/repository/auth_repository.dart';
import 'package:mobile_inventory/features/auth/view/login_screen.dart';
import 'package:mobile_inventory/features/auth/view/staff_shell.dart';
import 'package:mobile_inventory/features/auth/viewmodel/auth_view_model.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/memory_token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login validates fields without sending an API request', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    var calls = 0;
    final tokens = MemoryTokenStore();
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    final auth = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );
    await auth.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ThemeViewModel>.value(
            value: ThemeViewModel(preferences),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
      ),
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(calls, 0);
    auth.dispose();
    api.dispose();
  });

  testWidgets(
    'login disables inputs and shows loading while request is pending',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final response = Completer<http.Response>();
      final tokens = MemoryTokenStore();
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: tokens,
        client: MockClient((_) => response.future),
      );
      final auth = AuthViewModel(
        repository: AuthRepository(apiClient: api, tokenStore: tokens),
        apiClient: api,
      );
      await auth.initialize();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>.value(value: auth),
            ChangeNotifierProvider<ThemeViewModel>.value(
              value: ThemeViewModel(preferences),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('login-email')),
        'staff@example.test',
      );
      await tester.enterText(find.byKey(const Key('login-password')), 'secret');
      await tester.tap(find.byKey(const Key('login-submit')));
      await tester.pump();

      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-email')))
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('login-password')))
            .enabled,
        isFalse,
      );
      expect(find.byKey(const Key('async-button-loader')), findsOneWidget);

      response.complete(
        http.Response(
          jsonEncode({
            'token': 'jwt-token',
            'user': {
              'id': 'u1',
              'name': 'Taylor',
              'email': 'staff@example.test',
              'role': 'STAFF',
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(auth.status, AuthStatus.signedIn);
      auth.dispose();
      api.dispose();
    },
  );

  testWidgets('shell shows role and switches theme', (tester) async {
    SharedPreferences.setMockInitialValues({'inventory_theme': 'dark'});
    final preferences = await SharedPreferences.getInstance();
    final tokens = MemoryTokenStore('valid-token');
    final productRequests = <String>[];
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient((request) async {
        if (request.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 'u1',
                'name': 'Taylor',
                'email': 'staff@example.test',
                'role': 'STAFF',
              },
            }),
            200,
          );
        }
        productRequests.add(request.url.path);
        if (request.url.path == '/categories') {
          return http.Response('{"categories":[]}', 200);
        }
        return http.Response(
          '{"items":[],"pagination":{"page":1,"limit":10,"total":0,"totalPages":1}}',
          200,
        );
      }),
    );
    final auth = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );
    await auth.initialize();
    final theme = ThemeViewModel(preferences);
    theme.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ThemeViewModel>.value(value: theme),
          Provider<ProductsRepository>(
            create: (_) => ProductsRepository(apiClient: api),
          ),
          ProxyProvider<ProductsRepository, InventoryRepository>(
            update: (_, products, _) => InventoryRepository(
              apiClient: api,
              productsRepository: products,
            ),
          ),
          ProxyProvider<ProductsRepository, SalesRepository>(
            update: (_, products, _) =>
                SalesRepository(apiClient: api, productsRepository: products),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const StaffShell(),
        ),
      ),
    );
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(
      productRequests,
      containsAll(['/products', '/categories']),
      reason: 'Products should be the initial destination.',
    );
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-name')), findsOneWidget);
    expect(find.byKey(const Key('profile-email')), findsOneWidget);
    expect(find.text('STAFF'), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-theme-toggle')));
    await tester.pumpAndSettle();
    expect(theme.mode, AppThemeMode.light);
    await tester.tap(find.byKey(const Key('nav-products')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-inventory')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inventory-tab-ledger')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('movement-product-filter')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inventory-tab-adjustment')));
    await tester.pumpAndSettle();
    final productCallsAfterOpeningAdjustment = productRequests
        .where((path) => path == '/products')
        .length;
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-inventory')));
    await tester.pumpAndSettle();
    expect(
      productRequests.where((path) => path == '/products').length,
      productCallsAfterOpeningAdjustment + 1,
      reason: 'Returning to Adjust should refresh its product picker catalog.',
    );
    await tester.tap(find.byKey(const Key('inventory-tab-ledger')));
    await tester.pumpAndSettle();
    final movementCallsBeforeReturn = productRequests
        .where((path) => path == '/inventory/movements')
        .length;
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nav-inventory')));
    await tester.pumpAndSettle();
    expect(
      productRequests.where((path) => path == '/inventory/movements').length,
      movementCallsBeforeReturn + 1,
      reason: 'Returning to Ledger should refresh movement rows.',
    );
    await tester.tap(find.byKey(const Key('nav-sell')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sales-tab-new')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sales-tab-history')));
    await tester.pumpAndSettle();
    expect(find.text('No sales match these filters.'), findsOneWidget);
    auth.dispose();
    api.dispose();
    theme.dispose();
  });

  testWidgets('sign out asks for confirmation before clearing the session', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final tokens = MemoryTokenStore('valid-token');
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: tokens,
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'user': {
              'id': 'u1',
              'name': 'Taylor',
              'email': 'staff@example.test',
              'role': 'STAFF',
            },
          }),
          200,
        ),
      ),
    );
    final auth = AuthViewModel(
      repository: AuthRepository(apiClient: api, tokenStore: tokens),
      apiClient: api,
    );
    await auth.initialize();
    final theme = ThemeViewModel(preferences)..load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: auth),
          ChangeNotifierProvider<ThemeViewModel>.value(value: theme),
          Provider<ProductsRepository>(
            create: (_) => ProductsRepository(apiClient: api),
          ),
        ],
        child: MaterialApp(home: const StaffShell()),
      ),
    );
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-button')));
    await tester.pumpAndSettle();

    expect(find.byType(AppConfirmDialog), findsOneWidget);
    expect(auth.status, AuthStatus.signedIn);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(auth.status, AuthStatus.signedIn);

    auth.dispose();
    api.dispose();
    theme.dispose();
  });
}
