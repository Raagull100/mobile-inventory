import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/inventory/viewmodel/stock_adjustment_view_model.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';

import 'inventory_test_data.dart';

class _FakeInventoryRepository extends Fake implements InventoryRepository {
  List<ProductDto> catalog = [testProduct()];
  Completer<List<ProductDto>>? catalogRequest;
  Completer<AdjustStockResponse>? adjustmentRequest;
  Object? adjustmentFailure;
  int adjustmentCalls = 0;
  bool? catalogDeduplicate;
  AdjustStockRequest? lastRequest;

  @override
  Future<List<ProductDto>> fetchProductCatalog({bool deduplicate = true}) {
    catalogDeduplicate = deduplicate;
    return catalogRequest?.future ?? Future.value(catalog);
  }

  @override
  Future<AdjustStockResponse> adjustStock(AdjustStockRequest request) {
    adjustmentCalls++;
    lastRequest = request;
    if (adjustmentFailure case final error?) return Future.error(error);
    final pending = adjustmentRequest;
    if (pending != null) return pending.future;
    return Future.error(StateError('No adjustment response configured.'));
  }
}

void main() {
  test('loads the catalog and keeps a valid preselected product', () async {
    final repository = _FakeInventoryRepository();
    final model = StockAdjustmentViewModel(
      repository: repository,
      preselectedProductId: 'p1',
    );

    await model.loadProducts();

    expect(model.products.single.id, 'p1');
    expect(model.selectedProduct?.id, 'p1');
    expect(repository.catalogDeduplicate, isTrue);
    model.dispose();
  });

  test(
    'single-flight submit updates stock and clears input on success',
    () async {
      final repository = _FakeInventoryRepository()
        ..adjustmentRequest = Completer<AdjustStockResponse>();
      final model = StockAdjustmentViewModel(repository: repository);
      await model.loadProducts();
      model.selectProduct('p1');
      model.setQuantity('2');
      model.setReason('Restock');

      final first = model.submit();
      final duplicate = await model.submit();
      expect(duplicate, isFalse);
      expect(repository.adjustmentCalls, 1);
      expect(model.isSubmitting, isTrue);

      repository.adjustmentRequest!.complete(
        const AdjustStockResponse(
          product: AdjustedProductSummary(
            id: 'p1',
            name: 'Desk Lamp',
            sku: 'LAMP-1',
            currentStock: 10,
            minimumStock: 5,
            isLowStock: false,
          ),
        ),
      );
      expect(await first, isTrue);
      expect(repository.lastRequest?.type, AdjustmentType.inStock);
      expect(repository.lastRequest?.quantity, 2);
      expect(model.selectedProduct?.currentStock, 10);
      expect(model.quantity, isEmpty);
      expect(model.reason, isEmpty);
      expect(model.isSubmitting, isFalse);
      model.dispose();
    },
  );

  test(
    'insufficient-stock conflict syncs stock and preserves inputs',
    () async {
      final repository = _FakeInventoryRepository()
        ..catalog = [testProduct(currentStock: 4, minimumStock: 3)]
        ..adjustmentFailure = const ApiError(
          status: 409,
          code: 'INSUFFICIENT_STOCK',
          message: 'Insufficient stock for adjustment',
          details: {'currentStock': 2, 'requestedOut': 5},
        );
      final model = StockAdjustmentViewModel(repository: repository);
      await model.loadProducts();
      model.selectProduct('p1');
      model.setType(AdjustmentType.outStock);
      model.setQuantity('5');
      model.setReason('Damaged units');

      expect(await model.submit(), isFalse);
      expect(model.selectedProduct?.currentStock, 2);
      expect(model.selectedProduct?.isLowStock, isTrue);
      expect(model.quantity, '5');
      expect(model.reason, 'Damaged units');
      expect(model.submissionError, 'Insufficient stock for adjustment');
      model.dispose();
    },
  );

  test('manual catalog retry bypasses GET deduplication', () async {
    final repository = _FakeInventoryRepository();
    final model = StockAdjustmentViewModel(repository: repository);
    await model.loadProducts(deduplicate: false);
    expect(repository.catalogDeduplicate, isFalse);
    model.dispose();
  });

  test(
    'invalid adjustment is rejected without calling the repository',
    () async {
      final repository = _FakeInventoryRepository();
      final model = StockAdjustmentViewModel(repository: repository);
      await model.loadProducts();
      model.selectProduct('p1');
      model.setQuantity('0');
      model.setReason('Restock');

      expect(await model.submit(), isFalse);
      expect(repository.adjustmentCalls, 0);
      expect(model.validationError, isNotNull);
      model.dispose();
    },
  );

  test('a catalog response arriving after dispose is ignored', () async {
    final repository = _FakeInventoryRepository()
      ..catalogRequest = Completer<List<ProductDto>>();
    final model = StockAdjustmentViewModel(repository: repository);
    final request = model.loadProducts();
    model.dispose();
    repository.catalogRequest!.complete([testProduct()]);
    await request;
    expect(model.products, isEmpty);
  });
}
