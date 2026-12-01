import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';

import '../../support/memory_token_store.dart';

void main() {
  test(
    'fetchCatalog loads every page and applies active-only filtering',
    () async {
      final pages = <int>{};
      var requestsInFlight = 0;
      var peakRequests = 0;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('test-token'),
        client: MockClient((request) async {
          final page = int.parse(request.url.queryParameters['page']!);
          expect(request.url.queryParameters['limit'], '100');
          expect(request.url.queryParameters['isActive'], 'true');
          pages.add(page);
          requestsInFlight++;
          if (requestsInFlight > peakRequests) peakRequests = requestsInFlight;
          await Future<void>.delayed(const Duration(milliseconds: 2));
          requestsInFlight--;
          final start = (page - 1) * 100;
          final count = page == 3 ? 1 : 100;
          return http.Response(
            jsonEncode({
              'items': [
                for (var index = 0; index < count; index++)
                  {
                    'id': 'p${start + index}',
                    'name': 'Product ${start + index}',
                    'sku': 'SKU-${start + index}',
                    'description': null,
                    'categoryId': 'c1',
                    'categoryName': 'Office',
                    'sellingPrice': '1.00',
                    'currentStock': 10,
                    'minimumStock': 2,
                    'isActive': true,
                    'isLowStock': false,
                    'createdAt': '2026-01-01T00:00:00.000Z',
                    'updatedAt': '2026-01-01T00:00:00.000Z',
                  },
              ],
              'pagination': {
                'page': page,
                'limit': 100,
                'total': 201,
                'totalPages': 3,
              },
            }),
            200,
          );
        }),
      );
      final repository = ProductsRepository(apiClient: api);

      final products = await repository.fetchCatalog(
        isActive: true,
        deduplicate: false,
      );

      expect(products, hasLength(201));
      expect(pages, {1, 2, 3});
      expect(
        peakRequests,
        lessThanOrEqualTo(maxConcurrentProductCatalogRequests),
      );
      api.dispose();
    },
  );

  test('requests server filters and omits blank/unset filters', () async {
    http.Request? captured;
    final client = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('test-token'),
      client: MockClient((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'items': <Object>[],
            'pagination': {'page': 2, 'limit': 10, 'total': 0, 'totalPages': 1},
          }),
          200,
        );
      }),
    );
    final repository = ProductsRepository(apiClient: client);

    await repository.fetchProducts(
      page: 2,
      query: '  cable ',
      categoryId: 'category-1',
      isActive: false,
      lowStockOnly: false,
    );

    expect(captured!.url.path, '/products');
    expect(captured!.url.queryParameters, {
      'page': '2',
      'limit': '10',
      'q': 'cable',
      'categoryId': 'category-1',
      'isActive': 'false',
    });
    client.dispose();
  });

  test(
    'parses categories and product detail with decimal price strings',
    () async {
      final client = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('test-token'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/categories')) {
            return http.Response(
              '{"categories":[{"id":"c1","name":"Office","description":null,"createdAt":"2026-01-01T00:00:00.000Z"}]}',
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'product': {
                'id': 'p1',
                'name': 'Keyboard',
                'sku': 'KB-1',
                'description': null,
                'categoryId': 'c1',
                'categoryName': 'Office',
                'sellingPrice': '9999999999.99',
                'currentStock': 4,
                'minimumStock': 5,
                'isActive': true,
                'isLowStock': true,
                'createdAt': '2026-01-01T00:00:00.000Z',
                'updatedAt': '2026-01-01T00:00:00.000Z',
              },
              'recentMovements': [
                {
                  'id': 'm1',
                  'movementType': 'ADJUSTMENT_IN',
                  'quantity': 4,
                  'previousStock': 0,
                  'resultingStock': 4,
                  'reason': 'Initial delivery',
                  'referenceId': null,
                  'userName': 'Admin',
                  'createdAt': '2026-01-02T00:00:00.000Z',
                },
              ],
            }),
            200,
          );
        }),
      );
      final repository = ProductsRepository(apiClient: client);

      expect((await repository.fetchCategories()).single.name, 'Office');
      final detail = await repository.fetchProductDetail('p1');
      expect(detail.product.sellingPrice, '9999999999.99');
      expect(detail.product.isLowStock, isTrue);
      expect(detail.recentMovements.single.resultingStock, 4);
      client.dispose();
    },
  );
}
