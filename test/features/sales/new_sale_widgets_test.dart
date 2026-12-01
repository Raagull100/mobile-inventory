import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:mobile_inventory/features/sales/view/new_sale_screen.dart';
import 'package:mobile_inventory/features/sales/viewmodel/new_sale_view_model.dart';
import 'package:provider/provider.dart';

import '../../support/memory_token_store.dart';
import 'sales_test_data.dart';

void main() {
  testWidgets('validates an empty cart without posting a sale', (tester) async {
    var postCount = 0;
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        if (request.method == 'POST') postCount++;
        return http.Response(
          jsonEncode({
            'items': [saleProductJson()],
            'pagination': {
              'page': 1,
              'limit': 100,
              'total': 1,
              'totalPages': 1,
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

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => NewSaleViewModel(repository: repository),
        child: const MaterialApp(home: NewSaleScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add at least one product.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sale-submit')));
    await tester.pumpAndSettle();
    expect(postCount, 0);
    api.dispose();
  });

  testWidgets('completes a selected sale and shows the server total', (
    tester,
  ) async {
    var postCount = 0;
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        if (request.method == 'POST') {
          postCount++;
          expect(jsonDecode(request.body), {
            'items': [
              {'productId': 'p7', 'quantity': 2},
            ],
          });
          return http.Response(
            jsonEncode({
              'sale': {
                'id': 'sale-widget-id',
                'saleNumber': 'SALE-WIDGET',
                'totalAmount': '24.70',
              },
              'items': [],
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({
            'items': [
              saleProductJson(),
              ...[
                for (var index = 2; index <= 7; index++)
                  saleProductJson(
                    id: 'p$index',
                    name: index == 7 ? 'Premium Notebook' : 'Product $index',
                  ),
              ],
            ],
            'pagination': {
              'page': 1,
              'limit': 100,
              'total': 1,
              'totalPages': 1,
            },
          }),
          200,
        );
      }),
    );
    var saleCreatedCount = 0;
    final repository = SalesRepository(
      apiClient: api,
      productsRepository: ProductsRepository(apiClient: api),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => NewSaleViewModel(repository: repository),
        child: MaterialApp(
          home: NewSaleScreen(onSaleCreated: (_) async => saleCreatedCount++),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sale-add-line')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sale-product-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sale-product-search')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('sale-product-search')),
      'Premium Notebook',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sale-product-option-p7')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sale-product-option-p7')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('sale-quantity-0')), '2');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sale-submit')));
    await tester.pumpAndSettle();

    expect(postCount, 1);
    expect(saleCreatedCount, 1);
    expect(find.textContaining('SALE-WIDGET'), findsOneWidget);
    expect(find.textContaining('\$24.70'), findsOneWidget);
    expect(
      find.text('Your sale is empty. Add a product to begin.'),
      findsOneWidget,
    );
    api.dispose();
  });
}
