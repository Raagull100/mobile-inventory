import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';

import '../../support/memory_token_store.dart';

void main() {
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
