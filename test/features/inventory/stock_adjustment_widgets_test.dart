import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/inventory/view/stock_adjustment_screen.dart';
import 'package:mobile_inventory/features/inventory/viewmodel/stock_adjustment_view_model.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';
import 'package:provider/provider.dart';

import 'inventory_test_data.dart';

class _FakeInventoryRepository extends Fake implements InventoryRepository {
  List<ProductDto> catalog = [testProduct()];
  Object? catalogFailure;
  Object? adjustmentFailure;
  AdjustStockResponse? adjustmentResponse;
  bool? lastCatalogDeduplicate;
  AdjustStockRequest? lastRequest;

  @override
  Future<List<ProductDto>> fetchProductCatalog({
    bool deduplicate = true,
  }) async {
    lastCatalogDeduplicate = deduplicate;
    final failure = catalogFailure;
    if (failure != null) throw failure;
    return catalog;
  }

  @override
  Future<AdjustStockResponse> adjustStock(AdjustStockRequest request) async {
    lastRequest = request;
    final failure = adjustmentFailure;
    if (failure != null) throw failure;
    return adjustmentResponse!;
  }
}

void main() {
  testWidgets('submits IN adjustment and shows success with new stock', (
    tester,
  ) async {
    var stockChangeNotifications = 0;
    final repository = _FakeInventoryRepository()
      ..adjustmentResponse = const AdjustStockResponse(
        product: AdjustedProductSummary(
          id: 'p1',
          name: 'Desk Lamp',
          sku: 'LAMP-1',
          currentStock: 10,
          minimumStock: 5,
          isLowStock: false,
        ),
      );
    final model = StockAdjustmentViewModel(
      repository: repository,
      preselectedProductId: 'p1',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: MaterialApp(
          home: StockAdjustmentScreen(
            onAdjustmentSaved: () => stockChangeNotifications++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Current stock: 8'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('adjustment-quantity')), '2');
    await tester.enterText(
      find.byKey(const Key('adjustment-reason')),
      'Restock shipment',
    );
    await tester.tap(find.byKey(const Key('adjustment-submit')));
    await tester.pumpAndSettle();

    expect(repository.lastRequest?.productId, 'p1');
    expect(repository.lastRequest?.type, AdjustmentType.inStock);
    expect(repository.lastRequest?.quantity, 2);
    expect(find.text('Current stock: 10'), findsOneWidget);
    expect(find.text('Stock adjustment saved.'), findsOneWidget);
    expect(stockChangeNotifications, 1);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('adjustment-quantity')))
          .controller
          ?.text,
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('409 keeps inputs and updates the displayed current stock', (
    tester,
  ) async {
    final repository = _FakeInventoryRepository()
      ..catalog = [testProduct(currentStock: 4, minimumStock: 3)]
      ..adjustmentFailure = const ApiError(
        status: 409,
        code: 'INSUFFICIENT_STOCK',
        message: 'Insufficient stock for adjustment',
        details: {'currentStock': 2, 'requestedOut': 5},
      );
    final model = StockAdjustmentViewModel(
      repository: repository,
      preselectedProductId: 'p1',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: StockAdjustmentScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stock out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adjustment-quantity')), '5');
    await tester.enterText(
      find.byKey(const Key('adjustment-reason')),
      'Damaged units',
    );
    await tester.tap(find.byKey(const Key('adjustment-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Current stock: 2'), findsOneWidget);
    // The API error is surfaced once via the shared snackbar, not duplicated
    // inline and in the snackbar.
    expect(find.text('Insufficient stock for adjustment'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('adjustment-quantity')))
          .controller
          ?.text,
      '5',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('adjustment-reason')))
          .controller
          ?.text,
      'Damaged units',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('submits OUT adjustment after selecting stock out', (
    tester,
  ) async {
    final repository = _FakeInventoryRepository()
      ..adjustmentResponse = const AdjustStockResponse(
        product: AdjustedProductSummary(
          id: 'p1',
          name: 'Desk Lamp',
          sku: 'LAMP-1',
          currentStock: 6,
          minimumStock: 5,
          isLowStock: false,
        ),
      );
    final model = StockAdjustmentViewModel(
      repository: repository,
      preselectedProductId: 'p1',
    );
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: StockAdjustmentScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stock out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('adjustment-quantity')), '2');
    await tester.enterText(
      find.byKey(const Key('adjustment-reason')),
      'Damaged units',
    );
    await tester.tap(find.byKey(const Key('adjustment-submit')));
    await tester.pumpAndSettle();

    expect(repository.lastRequest?.type, AdjustmentType.outStock);
    expect(repository.lastRequest?.quantity, 2);
    expect(find.text('Current stock: 6'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('catalog load error offers retry and empty catalog is distinct', (
    tester,
  ) async {
    final repository = _FakeInventoryRepository()
      ..catalogFailure = StateError('offline');
    final model = StockAdjustmentViewModel(repository: repository);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: StockAdjustmentScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load products'), findsOneWidget);

    repository
      ..catalogFailure = null
      ..catalog = [];
    await tester.tap(find.byKey(const Key('adjust-products-retry')));
    await tester.pumpAndSettle();
    expect(repository.lastCatalogDeduplicate, isFalse);
    expect(
      find.text('No products are available for stock adjustment.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('adjustment-submit')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('catalog refresh failure keeps the existing adjustment form', (
    tester,
  ) async {
    final repository = _FakeInventoryRepository();
    final model = StockAdjustmentViewModel(repository: repository);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: StockAdjustmentScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stock-adjustment-form')), findsOneWidget);

    repository.catalogFailure = StateError('offline');
    await model.loadProducts(deduplicate: false);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('stock-adjustment-form')), findsOneWidget);
    expect(find.byKey(const Key('adjustment-submit')), findsOneWidget);
    expect(find.textContaining('Could not load products'), findsOneWidget);
    expect(
      find.byKey(const Key('adjust-products-retry-inline')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });

  testWidgets('long product labels fit a narrow dropdown without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FakeInventoryRepository()
      ..catalog = List.generate(
        24,
        (index) => testProduct(
          id: 'p$index',
          name: 'Long product name for overflow regression $index',
        ),
      );
    final model = StockAdjustmentViewModel(repository: repository);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: StockAdjustmentScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('adjustment-product')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Long product name for overflow regression 0 · LAMP-1'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    model.dispose();
  });
}
