import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/network/api_paths.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:mobile_inventory/features/sales/view/sale_detail_screen.dart';
import 'package:mobile_inventory/features/sales/view/sales_history_screen.dart';
import 'package:mobile_inventory/features/sales/viewmodel/sale_detail_view_model.dart';
import 'package:mobile_inventory/features/sales/viewmodel/sales_list_view_model.dart';
import 'package:provider/provider.dart';

import '../../support/memory_token_store.dart';
import 'sales_test_data.dart';

void main() {
  testWidgets('cancelled sale shows human-readable metadata, not user UUID', (
    tester,
  ) async {
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient(
        (_) async =>
            http.Response(jsonEncode(saleDetailJson(status: 'CANCELLED')), 200),
      ),
    );
    final repository = SalesRepository(
      apiClient: api,
      productsRepository: ProductsRepository(apiClient: api),
    );
    final viewModel = SaleDetailViewModel(
      repository: repository,
      saleId: 'sale-1',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SalesRepository>.value(value: repository),
          ChangeNotifierProvider<SaleDetailViewModel>.value(value: viewModel),
        ],
        child: const GetMaterialApp(home: SaleDetailScreen(saleId: 'sale-1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cancellation details'), findsOneWidget);
    expect(find.text('Customer returned item'), findsOneWidget);
    expect(find.text('user-2'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    viewModel.dispose();
    api.dispose();
  });

  testWidgets('filters sales, paginates, and opens sale detail', (
    tester,
  ) async {
    final requestedSales = <Uri>[];
    final api = ApiClient(
      baseUri: Uri.parse('http://localhost:4000'),
      tokenStore: MemoryTokenStore('token'),
      client: MockClient((request) async {
        if (request.url.path == ApiPaths.sales) {
          requestedSales.add(request.url);
          final status = request.url.queryParameters['status'];
          final page = int.parse(request.url.queryParameters['page']!);
          return http.Response(
            jsonEncode({
              'items': [
                saleListItemJson(
                  id: 'sale-$page',
                  status: status ?? 'COMPLETED',
                ),
              ],
              'pagination': {
                'page': page,
                'limit': 10,
                'total': 11,
                'totalPages': 2,
              },
            }),
            200,
          );
        }
        if (request.url.path.startsWith('${ApiPaths.sales}/')) {
          final saleId = request.url.path.split('/').last;
          return http.Response(jsonEncode(saleDetailJson(id: saleId)), 200);
        }
        return http.Response('{}', 404);
      }),
    );
    final repository = SalesRepository(
      apiClient: api,
      productsRepository: ProductsRepository(apiClient: api),
    );
    final viewModel = SalesListViewModel(
      repository: repository,
      currentUserId: 'user-1',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SalesRepository>.value(value: repository),
          ChangeNotifierProvider<SalesListViewModel>.value(value: viewModel),
        ],
        child: const GetMaterialApp(home: SalesHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SALE-SALE-1'), findsOneWidget);
    expect(find.byKey(const Key('sales-my-only-filter')), findsOneWidget);

    await tester.tap(find.byKey(const Key('sales-status-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelled').last);
    await tester.pumpAndSettle();
    expect(requestedSales.last.queryParameters['status'], 'CANCELLED');

    await tester.tap(find.byKey(const Key('sales-my-only-filter')));
    await tester.pumpAndSettle();
    expect(requestedSales.last.queryParameters['createdById'], 'user-1');

    await tester.tap(find.byKey(const Key('sales-clear-filters')));
    await tester.pumpAndSettle();
    expect(requestedSales.last.queryParameters.containsKey('status'), isFalse);
    expect(
      requestedSales.last.queryParameters.containsKey('createdById'),
      isFalse,
    );
    expect(find.text('All statuses'), findsOneWidget);
    expect(
      tester
          .widget<FilterChip>(find.byKey(const Key('sales-my-only-filter')))
          .selected,
      isFalse,
    );

    await tester.tap(find.byKey(const Key('sales-next-page')));
    await tester.pumpAndSettle();
    expect(requestedSales.last.queryParameters['page'], '2');
    await tester.tap(find.byKey(const Key('sale-row-sale-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sale-detail-number')), findsOneWidget);
    expect(find.text('Desk Lamp'), findsOneWidget);
    expect(find.textContaining('24.70'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    viewModel.dispose();
    api.dispose();
  });

  testWidgets(
    'shows request errors instead of a false empty state and retries',
    (tester) async {
      var shouldFail = true;
      final api = ApiClient(
        baseUri: Uri.parse('http://localhost:4000'),
        tokenStore: MemoryTokenStore('token'),
        client: MockClient((request) async {
          if (shouldFail) {
            return http.Response(
              jsonEncode({
                'error': {
                  'code': 'SERVICE_UNAVAILABLE',
                  'message': 'Sales are temporarily unavailable.',
                },
              }),
              503,
            );
          }
          return http.Response(
            jsonEncode({
              'items': <Object>[],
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
      final repository = SalesRepository(
        apiClient: api,
        productsRepository: ProductsRepository(apiClient: api),
      );
      final viewModel = SalesListViewModel(
        repository: repository,
        currentUserId: null,
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SalesRepository>.value(value: repository),
            ChangeNotifierProvider<SalesListViewModel>.value(value: viewModel),
          ],
          child: const GetMaterialApp(home: SalesHistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sales are temporarily unavailable.'), findsOneWidget);
      expect(find.text('No sales match these filters.'), findsNothing);

      shouldFail = false;
      await tester.tap(find.byKey(const Key('sales-history-retry')));
      await tester.pumpAndSettle();
      expect(find.text('No sales match these filters.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      viewModel.dispose();
      api.dispose();
    },
  );
}
