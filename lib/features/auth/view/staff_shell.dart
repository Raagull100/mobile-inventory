import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/theme_view_model.dart';
import '../../../core/widgets/app_async_button.dart';
import '../../../core/widgets/app_confirm_dialog.dart';
import '../../../core/widgets/app_empty_view.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../inventory/repository/inventory_repository.dart';
import '../../inventory/view/movements_screen.dart';
import '../../inventory/view/stock_adjustment_screen.dart';
import '../../inventory/viewmodel/movements_view_model.dart';
import '../../inventory/viewmodel/stock_adjustment_view_model.dart';
import '../models/auth_user.dart';
import '../viewmodel/auth_view_model.dart';
import '../../products/view/products_screen.dart';
import '../../products/repository/products_repository.dart';
import '../../products/viewmodel/products_view_model.dart';

class StaffShell extends StatefulWidget {
  const StaffShell({super.key});

  @override
  State<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends State<StaffShell> {
  int _selectedIndex = 0;
  bool _productsBuilt = false;
  bool _adjustmentBuilt = false;
  bool _movementsBuilt = false;
  bool _confirmationOpen = false;

  Future<void> _signOut() async {
    if (_confirmationOpen) return;
    _confirmationOpen = true;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: 'Sign out?',
      message: 'You will need to sign in again to access inventory.',
      confirmLabel: 'Sign out',
      isDestructive: true,
    );
    _confirmationOpen = false;
    if (!confirmed || !mounted) return;

    try {
      await context.read<AuthViewModel>().logout();
    } catch (_) {
      if (mounted) {
        AppFeedback.error(context, 'Could not sign out. Please try again.');
      }
    }
  }

  Future<void> _setTheme(AppThemeMode mode) async {
    final saved = await context.read<ThemeViewModel>().setMode(mode);
    if (mounted && !saved) {
      AppFeedback.error(context, 'Could not save the theme preference.');
    }
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<ProductsViewModel>(
        create: (context) =>
            ProductsViewModel(repository: context.read<ProductsRepository>()),
      ),
      ChangeNotifierProvider<StockAdjustmentViewModel>(
        create: (context) => StockAdjustmentViewModel(
          repository: context.read<InventoryRepository>(),
        ),
      ),
      ChangeNotifierProvider<MovementsViewModel>(
        create: (context) => MovementsViewModel(
          repository: context.read<InventoryRepository>(),
          currentUserId: context.read<AuthViewModel>().user?.id,
        ),
      ),
    ],
    builder: (shellContext, _) => Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            _homeView(),
            _productsBuilt
                ? ProductsScreen(
                    onOtherStockChanged: () => _refreshMovements(shellContext),
                  )
                : const SizedBox.shrink(),
            _adjustmentBuilt
                ? StockAdjustmentScreen(
                    onAdjustmentSaved: () {
                      _refreshProducts(shellContext);
                      unawaited(_refreshMovements(shellContext));
                    },
                  )
                : const SizedBox.shrink(),
            _movementsBuilt ? const MovementsScreen() : const SizedBox.shrink(),
            _profileView(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() {
          _selectedIndex = index;
          if (index == 1) _productsBuilt = true;
          if (index == 2) _adjustmentBuilt = true;
          if (index == 3) _movementsBuilt = true;
        }),
        destinations: const [
          NavigationDestination(
            key: Key('nav-home'),
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            key: Key('nav-products'),
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Products',
          ),
          NavigationDestination(
            key: Key('nav-adjustment'),
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Adjust',
          ),
          NavigationDestination(
            key: Key('nav-ledger'),
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Ledger',
          ),
          NavigationDestination(
            key: Key('nav-profile'),
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    ),
  );

  void _refreshProducts(BuildContext shellContext) {
    if (_productsBuilt) {
      unawaited(shellContext.read<ProductsViewModel>().refresh());
    }
  }

  Future<void> _refreshMovements(BuildContext shellContext) async {
    if (_movementsBuilt) {
      await shellContext.read<MovementsViewModel>().refresh();
    }
  }

  Widget _homeView() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Selector<AuthViewModel, AuthUser?>(
        selector: (_, model) => model.user,
        builder: (context, user, _) => Card(
          child: ListTile(
            key: const Key('home-user-summary'),
            contentPadding: const EdgeInsets.all(16),
            leading: _UserAvatar(user: user, radius: 28),
            title: Text(
              user?.name ?? '',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: Text(user?.email ?? ''),
          ),
        ),
      ),
      const SizedBox(height: 16),
      const AppEmptyView(
        icon: Icons.phone_android,
        message:
            'Your account is connected. Browse products from the Products tab.',
      ),
    ],
  );

  Widget _profileView() => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Selector<AuthViewModel, AuthUser?>(
              selector: (_, model) => model.user,
              builder: (context, user, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _UserAvatar(user: user, radius: 42),
                      const SizedBox(height: 12),
                      Text(
                        user?.name ?? '',
                        key: const Key('profile-name'),
                        style: Theme.of(context).textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.email ?? '',
                        key: const Key('profile-email'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Chip(
                        key: const Key('profile-role'),
                        label: Text(user?.role ?? ''),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Selector<ThemeViewModel, ({AppThemeMode mode, bool isSaving})>(
              selector: (_, model) =>
                  (mode: model.mode, isSaving: model.isSaving),
              builder: (context, state, _) => Card(
                child: SwitchListTile(
                  key: const Key('profile-theme-toggle'),
                  title: const Text('Dark theme'),
                  subtitle: Text(
                    state.isSaving
                        ? 'Saving preference…'
                        : state.mode == AppThemeMode.dark
                        ? 'Currently on'
                        : 'Currently off',
                  ),
                  secondary: state.isSaving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  value: state.mode == AppThemeMode.dark,
                  onChanged: state.isSaving
                      ? null
                      : (isDark) => _setTheme(
                          isDark ? AppThemeMode.dark : AppThemeMode.light,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Selector<AuthViewModel, bool>(
              selector: (_, model) => model.isLoggingOut,
              builder: (context, isLoggingOut, _) => AppAsyncButton(
                key: const Key('logout-button'),
                isLoading: isLoggingOut,
                onPressed: isLoggingOut ? null : _signOut,
                variant: AppAsyncButtonVariant.outlined,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.logout),
                    SizedBox(width: 8),
                    Text('Sign out'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/app-logo.webp',
              width: 24,
              height: 24,
              semanticLabel: 'Inventory Control logo',
            ),
            const SizedBox(width: 8),
            Text(
              'Inventory Control',
              key: const Key('profile-brand-name'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    ],
  );
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.user, required this.radius});

  final AuthUser? user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final imagePath = user?.role == 'ADMIN'
        ? 'assets/images/avatar-admin.webp'
        : 'assets/images/avatar-staff.webp';
    return CircleAvatar(
      radius: radius,
      child: user == null
          ? const Icon(Icons.person_outline)
          : ClipOval(
              child: Image.asset(
                imagePath,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.person_outline),
              ),
            ),
    );
  }
}
