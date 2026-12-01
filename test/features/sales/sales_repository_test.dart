import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/network/api_paths.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/sales/models/sales_models.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';

import 'sales_test_data.dart';
import '../../support/memory_token_store.dart';

void main() {
  test('fetches all active catalog pages with bounded API page size', () async {
    final requests = <Uri>[];
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        requests.add(request.url);
        final page = int.parse(request.url.queryParameters['page']!);
        final items = page == 1
            ? [saleProductJson()]
            : page == 2
            ? [saleProductJson(id: 'p2', name: 'Keyboard')]
            : <Map<String, Object?>>[];
        return http.Response(
          jsonEncode({
            'items': items,
            'pagination': {
              'page': page,
              'limit': 100,
              'total': 2,
              'totalPages': 2,
            },
          }),
          200,
        );
      }),
    );
    final repository = SalesRepository(
      apiClient: api,
      productsRepository: ProductsRepository(apiClient: api),
    );

    final result = await repository.fetchActiveProducts(deduplicate: false);

    expect(result.map((product) => product.id), ['p1', 'p2']);
    expect(requests, hasLength(2));
    expect(requests.every((uri) => uri.path == ApiPaths.products), isTrue);
    expect(
      requests.every((uri) => uri.queryParameters['isActive'] == 'true'),
      isTrue,
    );
    expect(
      requests.every((uri) => uri.queryParameters['limit'] == '100'),
      isTrue,
    );
  });

  test(
    'posts only product IDs and quantities and parses authoritative result',
    () async {
      late http.Request captured;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'sale': {
                'id': 'sale-1',
                'saleNumber': 'SALE-1',
                'totalAmount': '24.70',
              },
              'items': [],
            }),
            201,
          );
        }),
      );
      final repository = SalesRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );

      final result = await repository.createSale(
        const CreateSaleRequest(
          items: [CreateSaleItem(productId: 'p1', quantity: 2)],
        ),
      );

      expect(captured.method, 'POST');
      expect(captured.url.path, ApiPaths.sales);
      expect(jsonDecode(captured.body), {
        'items': [
          {'productId': 'p1', 'quantity': 2},
        ],
      });
      expect(result.saleNumber, 'SALE-1');
      expect(result.totalAmount, '24.70');
      expect(result.id, 'sale-1');
    },
  );

  test(
    'fetchSales sends server filters and omits empty optional filters',
    () async {
      final requests = <http.Request>[];
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          final status = request.url.queryParameters['status'] ?? 'COMPLETED';
          requests.add(request);
          return http.Response(
            jsonEncode({
              'items': [saleListItemJson(status: status)],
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
      final repository = SalesRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );

      final filtered = await repository.fetchSales(
        page: 2,
        status: SaleStatus.cancelled,
        createdById: 'user-1',
        deduplicate: false,
      );
      await repository.fetchSales(page: 1, createdById: '  ');

      expect(filtered.items.single.status, SaleStatus.cancelled);
      expect(requests.first.url.path, ApiPaths.sales);
      expect(requests.first.url.queryParameters, {
        'page': '2',
        'limit': '10',
        'status': 'CANCELLED',
        'createdById': 'user-1',
      });
      expect(requests.last.url.queryParameters, {'page': '1', 'limit': '10'});
      api.dispose();
    },
  );

  test(
    'fetchSaleDetail parses exact amounts and nullable product metadata',
    () async {
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          expect(request.url.path, ApiPaths.saleById('sale-1'));
          return http.Response(jsonEncode(saleDetailJson()), 200);
        }),
      );
      final repository = SalesRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );

      final detail = await repository.fetchSaleDetail(
        'sale-1',
        deduplicate: false,
      );

      expect(detail.sale.totalAmount, '24.70');
      expect(detail.items.single.lineTotal, '24.70');
      expect(detail.items.single.productName, 'Desk Lamp');
      api.dispose();
    },
  );
}
