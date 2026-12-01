import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';
import 'package:mobile_inventory/features/sales/models/sales_models.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:mobile_inventory/features/sales/viewmodel/new_sale_view_model.dart';

import 'sales_test_data.dart';

class _FakeSalesRepository extends Fake implements SalesRepository {
  List<ProductDto> catalog = [saleTestProduct()];
  Object? createFailure;
  Completer<CreatedSaleSummary>? createRequest;
  CreateSaleRequest? lastRequest;
  int createCalls = 0;
  int catalogCalls = 0;
  bool? lastDeduplicate;

  @override
  Future<List<ProductDto>> fetchActiveProducts({
    bool deduplicate = true,
  }) async {
    catalogCalls++;
    lastDeduplicate = deduplicate;
    return catalog;
  }

  @override
  Future<CreatedSaleSummary> createSale(CreateSaleRequest request) {
    createCalls++;
    lastRequest = request;
    if (createFailure != null) return Future.error(createFailure!);
    final pending = createRequest;
    if (pending != null) return pending.future;
    return Future.value(
      const CreatedSaleSummary(
        id: 'sale-1',
        saleNumber: 'SALE-1',
        totalAmount: '24.70',
      ),
    );
  }
}

void main() {
  test(
    'creates a sale with server total and refreshes active products',
    () async {
      final repository = _FakeSalesRepository();
      final model = NewSaleViewModel(repository: repository);
      await model.loadProducts();
      model.addLine();
      model.setProduct(0, 'p1');
      model.setQuantity(0, '2');

      final created = await model.submit();
      await Future<void>.delayed(Duration.zero);

      expect(created?.saleNumber, 'SALE-1');
      expect(created?.totalAmount, '24.70');
      expect(repository.lastRequest!.toJson(), {
        'items': [
          {'productId': 'p1', 'quantity': 2},
        ],
      });
      expect(model.lines, isEmpty);
      expect(model.lastCreatedSale?.saleNumber, 'SALE-1');
      expect(repository.lastDeduplicate, isFalse);
      model.dispose();
    },
  );

  test('only one create request can be in flight', () async {
    final repository = _FakeSalesRepository()
      ..createRequest = Completer<CreatedSaleSummary>();
    final model = NewSaleViewModel(repository: repository);
    await model.loadProducts();
    model.addLine();
    model.setProduct(0, 'p1');
    model.setQuantity(0, '1');

    final first = model.submit();
    expect(model.isSubmitting, isTrue);
    expect(await model.submit(), isNull);
    expect(repository.createCalls, 1);

    repository.createRequest!.complete(
      const CreatedSaleSummary(
        id: 'sale-2',
        saleNumber: 'SALE-2',
        totalAmount: '12.35',
      ),
    );
    expect((await first)?.saleNumber, 'SALE-2');
    model.dispose();
  });

  test(
    'insufficient-stock conflict updates stock and preserves cart',
    () async {
      final repository = _FakeSalesRepository()
        ..createFailure = const ApiError(
          status: 409,
          code: 'INSUFFICIENT_STOCK',
          message: 'Insufficient stock',
          details: {'productId': 'p1', 'available': 1, 'requested': 3},
        );
      final model = NewSaleViewModel(repository: repository);
      await model.loadProducts();
      model.addLine();
      model.setProduct(0, 'p1');
      model.setQuantity(0, '3');

      expect(await model.submit(), isNull);
      expect(model.lines.single.product?.currentStock, 1);
      expect(model.lines.single.quantityText, '3');
      expect(model.submissionError, 'Insufficient stock');
      model.dispose();
    },
  );

  test('inactive product remains in cart but is marked unavailable', () async {
    final repository = _FakeSalesRepository()
      ..createFailure = const ApiError(
        status: 409,
        code: 'PRODUCT_INACTIVE',
        message: 'Product "Desk Lamp" (LAMP-1) is inactive and cannot be sold',
      );
    final model = NewSaleViewModel(repository: repository);
    await model.loadProducts();
    model.addLine();
    model.setProduct(0, 'p1');
    model.setQuantity(0, '1');
    repository.catalog = [];

    expect(await model.submit(), isNull);
    expect(model.lines.single.product?.id, 'p1');
    expect(model.lines.single.isAvailable, isFalse);
    expect(model.validationError, contains('no longer active'));
    model.dispose();
  });

  test(
    'does not call API for invalid cart and ignores catalog after dispose',
    () async {
      final repository = _FakeSalesRepository();
      final model = NewSaleViewModel(repository: repository);
      expect(await model.submit(), isNull);
      expect(repository.createCalls, 0);
      await model.loadProducts();
      model.dispose();
      expect(model.products, isNotEmpty);
    },
  );
}
