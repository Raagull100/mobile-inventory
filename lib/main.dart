import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/network/api_client.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_view_model.dart';
import 'core/widgets/app_error_view.dart';
import 'core/widgets/app_loader.dart';
import 'core/storage/token_store.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/auth/view/login_screen.dart';
import 'features/auth/view/staff_shell.dart';
import 'features/auth/viewmodel/auth_view_model.dart';
import 'features/inventory/repository/inventory_repository.dart';
import 'features/products/repository/products_repository.dart';
import 'features/sales/repository/sales_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final tokenStore = SecureTokenStore();
  runApp(
    MultiProvider(
      providers: [
        Provider<TokenStore>.value(value: tokenStore),
        Provider<ApiClient>(
          create: (_) =>
              ApiClient(baseUri: AppConfig.apiBaseUri, tokenStore: tokenStore),
          dispose: (_, client) => client.dispose(),
        ),
        ProxyProvider<ApiClient, AuthRepository>(
          update: (_, client, _) =>
              AuthRepository(apiClient: client, tokenStore: tokenStore),
        ),
        ProxyProvider<ApiClient, ProductsRepository>(
          update: (_, client, _) => ProductsRepository(apiClient: client),
        ),
        ProxyProvider2<ApiClient, ProductsRepository, InventoryRepository>(
          update: (_, client, products, _) => InventoryRepository(
            apiClient: client,
            productsRepository: products,
          ),
        ),
        ProxyProvider2<ApiClient, ProductsRepository, SalesRepository>(
          update: (_, client, products, _) =>
              SalesRepository(apiClient: client, productsRepository: products),
        ),
        ChangeNotifierProvider<AuthViewModel>(
          create: (context) => AuthViewModel(
            repository: context.read<AuthRepository>(),
            apiClient: context.read<ApiClient>(),
          )..initialize(),
        ),
        ChangeNotifierProvider<ThemeViewModel>(
          create: (_) => ThemeViewModel(preferences)..load(),
        ),
      ],
      child: const InventoryApp(),
    ),
  );
}

class InventoryApp extends StatelessWidget {
  const InventoryApp({super.key});

  @override
  Widget build(BuildContext context) => Selector<ThemeViewModel, AppThemeMode>(
    selector: (_, model) => model.mode,
    builder: (context, mode, _) => GetMaterialApp(
      title: 'Inventory Control',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode == AppThemeMode.dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) =>
          _AuthNavigationListener(child: child ?? const SizedBox.shrink()),
      home: const _AuthGate(),
    ),
  );
}

/// Keeps the navigator stack aligned with auth state. In particular, a 401
/// received from a pushed protected screen must remove that screen before the
/// user can continue viewing it after logout.
class _AuthNavigationListener extends StatefulWidget {
  const _AuthNavigationListener({required this.child});
  final Widget child;

  @override
  State<_AuthNavigationListener> createState() =>
      _AuthNavigationListenerState();
}

class _AuthNavigationListenerState extends State<_AuthNavigationListener> {
  late final AuthViewModel _auth;
  late AuthStatus _previousStatus;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthViewModel>();
    _previousStatus = _auth.status;
    _auth.addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    final currentStatus = _auth.status;
    final previousStatus = _previousStatus;
    if (currentStatus == previousStatus) return;
    _previousStatus = currentStatus;

    if (currentStatus == AuthStatus.signedOut &&
        previousStatus != AuthStatus.initializing) {
      // Keep _AuthGate as the root route. It renders LoginScreen or
      // StaffShell from auth state; only discard protected routes pushed on
      // top of it (for example product details after a token expires).
      Get.until((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) => Selector<AuthViewModel, AuthStatus>(
    selector: (_, model) => model.status,
    builder: (context, status, _) {
      switch (status) {
        case AuthStatus.initializing:
          return const AppLoader(label: 'Checking saved session');
        case AuthStatus.signedOut:
          return const LoginScreen();
        case AuthStatus.signedIn:
          return const StaffShell();
        case AuthStatus.recoverableError:
          return Selector<AuthViewModel, String?>(
            selector: (_, model) => model.sessionError,
            builder: (context, message, _) => AppErrorView(
              message: message ?? 'Could not verify your saved session.',
              onRetry: () => context.read<AuthViewModel>().retrySession(),
              onSignOut: () => context.read<AuthViewModel>().logout(),
            ),
          );
      }
    },
  );
}
