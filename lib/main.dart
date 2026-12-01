import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_view_model.dart';
import 'core/widgets/app_error_view.dart';
import 'core/widgets/app_loader.dart';
import 'core/storage/token_store.dart';
import 'features/auth/repository/auth_repository.dart';
import 'features/auth/view/login_screen.dart';
import 'features/auth/view/staff_shell.dart';
import 'features/auth/viewmodel/auth_view_model.dart';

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
              ApiClient(baseUri: defaultApiBaseUri(), tokenStore: tokenStore),
          dispose: (_, client) => client.dispose(),
        ),
        ProxyProvider<ApiClient, AuthRepository>(
          update: (_, client, _) =>
              AuthRepository(apiClient: client, tokenStore: tokenStore),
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
    builder: (context, mode, _) => MaterialApp(
      title: 'Inventory Control',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode == AppThemeMode.dark ? ThemeMode.dark : ThemeMode.light,
      home: const _AuthGate(),
    ),
  );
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
