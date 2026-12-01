import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/inventory/view/movements_screen.dart';
import 'package:mobile_inventory/features/inventory/viewmodel/movements_view_model.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/products/viewmodel/products_view_model.dart';
import 'package:provider/provider.dart';

import '../../support/memory_token_store.dart';
import 'inventory_test_data.dart';

class _FakeInventoryRepository extends Fake implements InventoryRepository {
  int calls = 0;
  int? lastPage;
  String? lastProductId;
  MovementType? lastType;
  String? lastUserId;
  List<InventoryMovementItem> items = [_movement()];
  Object? failure;

  @override
  Future<PaginatedMovementsResponse> fetchMovements({
    required int page,
    int limit = 10,
    String? productId,
    MovementType? movementType,
    String? userId,
    bool deduplicate = true,
  }) async {
    calls++;
    lastPage = page;
    lastProductId = productId;
    lastType = movementType;
    lastUserId = userId;
    if (failure != null) throw failure!;
    return PaginatedMovementsResponse(
      items: items,
      pagination: PaginationMeta(
        page: page,
        limit: limit,
        total: items.length,
        totalPages: 1,
      ),
    );
  }

  @override
  Future<List<ProductDto>> fetchProductCatalog({
    bool deduplicate = true,
  }) async => [testProduct()];
}

InventoryMovementItem _movement() => InventoryMovementItem(
  id: 'm1',
  productId: 'p1',
  productName: 'Desk Lamp',
  productSku: 'LAMP-1',
  movementType: MovementType.adjustmentIn,
  quantity: 3,
  previousStock: 5,
  resultingStock: 8,
  reason: 'Restock',
  referenceId: null,
  userId: 'u1',
  userName: 'Test Staff',
  userRole: 'STAFF',
  createdAt: DateTime.utc(2026),
);

void main() {
  testWidgets('renders movement rows and opens the linked product details', (
    tester,
  ) async {
    final inventoryRepository = _FakeInventoryRepository();
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        expect(request.url.path, '/products/p1');
        return http.Response(
          jsonEncode({'product': productJson(), 'recentMovements': []}),
          200,
        );
      }),
    );
    final productsRepository = ProductsRepository(apiClient: api);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => MovementsViewModel(
              repository: inventoryRepository,
              currentUserId: 'u1',
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => ProductsViewModel(repository: productsRepository),
          ),
          Provider<ProductsRepository>.value(value: productsRepository),
        ],
        child: const GetMaterialApp(home: MovementsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Movement ledger'), findsOneWidget);
    expect(find.text('Desk Lamp'), findsOneWidget);
    expect(find.text('5 → 8'), findsOneWidget);
    expect(find.byKey(const Key('movement-my-only-filter')), findsOneWidget);

    await tester.tap(find.byKey(const Key('movement-type-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sale').last);
    await tester.pumpAndSettle();
    expect(inventoryRepository.lastType, MovementType.sale);
    await tester.tap(find.byKey(const Key('movement-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.text('All types'), findsOneWidget);
    expect(inventoryRepository.lastType, isNull);

    await tester.tap(find.byKey(const Key('movement-m1')));
    await tester.pumpAndSettle();
    expect(find.text('Product details'), findsOneWidget);
    expect(find.text('SKU LAMP-1'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    api.dispose();
  });

  testWidgets('shows an error with retry instead of a false empty state', (
    tester,
  ) async {
    final repository = _FakeInventoryRepository()
      ..failure = StateError('offline')
      ..items = [];
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) =>
            MovementsViewModel(repository: repository, currentUserId: null),
        child: const GetMaterialApp(home: MovementsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('movement-retry')), findsOneWidget);
    expect(
      find.text('No inventory movements match these filters.'),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
