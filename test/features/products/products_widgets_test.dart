import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/products/view/products_screen.dart';
import 'package:mobile_inventory/features/products/viewmodel/products_view_model.dart';
import 'package:provider/provider.dart';

import '../../support/memory_token_store.dart';

Map<String, Object?> _product({
  String id = 'p1',
  String name = 'Desk Lamp',
  String sku = 'LAMP-1',
  bool isActive = true,
  int currentStock = 3,
}) => {
  'id': id,
  'name': name,
  'sku': sku,
  'description': 'LED lamp',
  'categoryId': 'c1',
  'categoryName': 'Office',
  'sellingPrice': '34.90',
  'currentStock': currentStock,
  'minimumStock': 5,
  'isActive': isActive,
  'isLowStock': true,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-01T00:00:00.000Z',
};

void main() {
  testWidgets('shows product load errors and retries into an empty state', (
    tester,
  ) async {
    var productCalls = 0;
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        if (request.url.path == '/categories') {
          return http.Response('{"categories":[]}', 200);
        }
        productCalls++;
        if (productCalls == 1) {
          return http.Response(
            '{"error":{"code":"INTERNAL_SERVER_ERROR","message":"Service unavailable"}}',
            500,
          );
        }
        return http.Response(
          '{"items":[],"pagination":{"page":1,"limit":10,"total":0,"totalPages":1}}',
          200,
        );
      }),
    );
    final repository = ProductsRepository(apiClient: api);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ProductsViewModel(repository: repository),
        child: Provider<ProductsRepository>.value(
          value: repository,
          child: Provider<InventoryRepository>.value(
            value: InventoryRepository(
              apiClient: api,
              productsRepository: repository,
            ),
            child: const GetMaterialApp(home: ProductsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Service unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No products match these filters.'), findsOneWidget);
    expect(productCalls, 2);
    api.dispose();
  });

  testWidgets('browse product and open its details and movement preview', (
    tester,
  ) async {
    final requestedPages = <String>[];
    var currentStock = 3;
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        if (request.url.path == '/categories') {
          return http.Response(
            '{"categories":[{"id":"c1","name":"Office","description":null,"createdAt":"2026-01-01T00:00:00.000Z"}]}',
            200,
          );
        }
        if (request.url.path == '/products/p1') {
          return http.Response(
            jsonEncode({
              'product': _product(currentStock: currentStock),
              'recentMovements': [
                {
                  'id': 'm1',
                  'movementType': 'ADJUSTMENT_IN',
                  'quantity': 3,
                  'previousStock': 0,
                  'resultingStock': 3,
                  'reason': 'Restock',
                  'referenceId': null,
                  'userName': 'Admin',
                  'createdAt': '2026-01-02T00:00:00.000Z',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/inventory/adjustments') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final quantity = body['quantity'] as int;
          currentStock += body['type'] == 'IN' ? quantity : -quantity;
          return http.Response(
            jsonEncode({
              'movement': {'id': 'm2'},
              'product': {
                'id': 'p1',
                'name': 'Desk Lamp',
                'sku': 'LAMP-1',
                'currentStock': currentStock,
                'minimumStock': 5,
                'isLowStock': currentStock <= 5,
              },
            }),
            201,
          );
        }
        requestedPages.add(request.url.queryParameters['page']!);
        return http.Response(
          jsonEncode({
            'items': [
              _product(currentStock: currentStock),
              _product(id: 'p2', name: 'Old cable', isActive: false),
            ],
            'pagination': {
              'page': int.parse(request.url.queryParameters['page']!),
              'limit': 10,
              'total': 11,
              'totalPages': 2,
            },
          }),
          200,
        );
      }),
    );
    final repository = ProductsRepository(apiClient: api);
    final productsViewModel = ProductsViewModel(repository: repository);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => productsViewModel,
        child: Provider<ProductsRepository>.value(
          value: repository,
          child: Provider<InventoryRepository>.value(
            value: InventoryRepository(
              apiClient: api,
              productsRepository: repository,
            ),
            child: const GetMaterialApp(home: ProductsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Desk Lamp'), findsOneWidget);
    expect(find.text('Low stock'), findsWidgets);
    expect(find.text('Inactive'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(requestedPages, contains('2'));
    expect(find.textContaining('Page 2 of 2'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('products-search')), 'lamp');
    await tester.pump();
    expect(find.byKey(const Key('products-search')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('products-search')))
          .controller
          ?.text,
      'lamp',
    );
    productsViewModel.setQuery('cleared elsewhere');
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('products-search')))
          .controller
          ?.text,
      'cleared elsewhere',
    );
    productsViewModel.setQuery('lamp');
    expect(find.byKey(const Key('products-category-filter')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('products-search')))
          .controller
          ?.text,
      'lamp',
    );

    await tester.tap(find.byKey(const Key('product-p1')));
    await tester.pumpAndSettle();

    expect(find.text('Product details'), findsOneWidget);
    expect(find.text('Recent stock movements'), findsOneWidget);
    expect(find.text('ADJUSTMENT IN'), findsOneWidget);
    expect(find.textContaining('Restock'), findsOneWidget);
    await tester.tap(find.byKey(const Key('product-adjust-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Adjust stock'), findsOneWidget);
    expect(find.text('Current stock: 3'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('adjustment-quantity')), '2');
    await tester.enterText(
      find.byKey(const Key('adjustment-reason')),
      'Restock shipment',
    );
    await tester.tap(find.byKey(const Key('adjustment-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Current stock: 5'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    final currentStockRow = find.ancestor(
      of: find.text('Current stock'),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(of: currentStockRow, matching: find.text('5')),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Stock 5 · Min 5'), findsOneWidget);
    api.dispose();
  });
}
