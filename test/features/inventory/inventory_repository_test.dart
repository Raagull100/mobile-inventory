import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';

import '../../support/memory_token_store.dart';
import 'inventory_test_data.dart';

void main() {
  test(
    'fetches all catalog pages with at most four requests at once',
    () async {
      var activeRequests = 0;
      var peakRequests = 0;
      final requestedPages = <int>[];
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          final page = int.parse(request.url.queryParameters['page']!);
          expect(request.url.queryParameters['limit'], '100');
          requestedPages.add(page);
          activeRequests++;
          if (activeRequests > peakRequests) peakRequests = activeRequests;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          activeRequests--;
          return http.Response(
            jsonEncode({
              'items': [
                for (var index = 0; index < (page == 6 ? 1 : 100); index++)
                  productJson(id: 'product-${(page - 1) * 100 + index + 1}'),
              ],
              'pagination': {
                'page': page,
                'limit': 100,
                'total': 501,
                'totalPages': 6,
              },
            }),
            200,
          );
        }),
      );
      final repository = InventoryRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );

      final products = await repository.fetchProductCatalog(deduplicate: false);

      expect(products, hasLength(501));
      expect(products.first.id, 'product-1');
      expect(products.last.id, 'product-501');
      expect(requestedPages.toSet(), {1, 2, 3, 4, 5, 6});
      expect(
        peakRequests,
        lessThanOrEqualTo(maxConcurrentProductCatalogRequests),
      );
      api.dispose();
    },
  );

  test('posts the strict adjustment payload and parses the result', () async {
    Map<String, dynamic>? sentBody;
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/inventory/adjustments');
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'movement': {'id': 'm1'},
            'product': {
              'id': 'p1',
              'name': 'Desk Lamp',
              'sku': 'LAMP-1',
              'currentStock': 10,
              'minimumStock': 5,
              'isLowStock': false,
            },
          }),
          201,
        );
      }),
    );
    final repository = InventoryRepository(
      apiClient: api,
      productsRepository: ProductsRepository(apiClient: api),
    );

    final response = await repository.adjustStock(
      const AdjustStockRequest(
        productId: 'p1',
        type: AdjustmentType.inStock,
        quantity: 2,
        reason: '  Restock  ',
      ),
    );

    expect(sentBody, {
      'productId': 'p1',
      'type': 'IN',
      'quantity': 2,
      'reason': 'Restock',
    });
    expect(response.product.currentStock, 10);
    expect(response.product.isLowStock, isFalse);
    api.dispose();
  });

  test(
    'fetches movement ledger with only active filters and parses items',
    () async {
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          expect(request.url.path, '/inventory/movements');
          expect(request.url.queryParameters, {
            'page': '2',
            'limit': '10',
            'productId': 'p1',
            'movementType': 'SALE',
            'userId': 'u1',
          });
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'id': 'm1',
                  'productId': 'p1',
                  'productName': 'Desk Lamp',
                  'productSku': 'LAMP-1',
                  'movementType': 'SALE',
                  'quantity': 2,
                  'previousStock': 8,
                  'resultingStock': 6,
                  'reason': 'Sale SALE-123',
                  'referenceId': null,
                  'userId': 'u1',
                  'userName': 'Test Staff',
                  'userRole': 'STAFF',
                  'createdAt': '2026-01-01T10:00:00.000Z',
                },
              ],
              'pagination': {
                'page': 2,
                'limit': 10,
                'total': 11,
                'totalPages': 2,
              },
            }),
            200,
          );
        }),
      );
      final repository = InventoryRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );

      final response = await repository.fetchMovements(
        page: 2,
        productId: 'p1',
        movementType: MovementType.sale,
        userId: 'u1',
      );

      expect(response.items.single.productName, 'Desk Lamp');
      expect(response.items.single.movementType, MovementType.sale);
      expect(response.items.single.previousStock, 8);
      expect(response.pagination.totalPages, 2);
      api.dispose();
    },
  );

  test(
    'omits blank movement filters and passes the refresh dedupe option',
    () async {
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          expect(request.url.queryParameters, {'page': '1', 'limit': '10'});
          return http.Response(
            jsonEncode({
              'items': [],
              'pagination': {
                'page': 1,
                'limit': 10,
                'total': 0,
                'totalPages': 1,
              },
            }),
            200,
          );
        }),
      );
      final repository = InventoryRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );
      final response = await repository.fetchMovements(
        page: 1,
        productId: ' ',
        userId: '',
        deduplicate: false,
      );
      expect(response.items, isEmpty);
      api.dispose();
    },
  );
}
