import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/sales/models/sales_models.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:mobile_inventory/features/sales/viewmodel/sale_detail_view_model.dart';

import 'sales_test_data.dart';

class _FakeSalesRepository extends Fake implements SalesRepository {
  Object? failure;
  bool? lastDeduplicate;
  Completer<SaleDetailResponse>? delayedResponse;

  @override
  Future<SaleDetailResponse> fetchSaleDetail(
    String id, {
    bool deduplicate = true,
  }) {
    lastDeduplicate = deduplicate;
    if (failure != null) return Future.error(failure!);
    final delayed = delayedResponse;
    if (delayed != null) {
      delayedResponse = null;
      return delayed.future;
    }
    return Future.value(SaleDetailResponse.fromJson(saleDetailJson(id: id)));
  }
}

void main() {
  test('loads sale detail and preserves exact decimal strings', () async {
    final repository = _FakeSalesRepository();
    final model = SaleDetailViewModel(repository: repository, saleId: 'sale-1');
    await model.load();
    expect(model.detail?.sale.totalAmount, '24.70');
    expect(model.detail?.items.single.lineTotal, '24.70');
    model.dispose();
  });

  test('404 clears detail and retry bypasses deduplication', () async {
    final repository = _FakeSalesRepository()
      ..failure = const ApiError(
        status: 404,
        code: 'SALE_NOT_FOUND',
        message: 'Sale not found',
      );
    final model = SaleDetailViewModel(
      repository: repository,
      saleId: 'missing',
    );
    await model.load();
    expect(model.error, 'Sale not found');
    expect(model.detail, isNull);
    repository.failure = null;
    await model.load(deduplicate: false);
    expect(repository.lastDeduplicate, isFalse);
    expect(model.detail?.sale.id, 'missing');
    model.dispose();
  });

  test(
    'late response from an older load cannot replace the latest detail',
    () async {
      final repository = _FakeSalesRepository()
        ..delayedResponse = Completer<SaleDetailResponse>();
      final staleResponse = SaleDetailResponse.fromJson(
        saleDetailJson(id: 'sale-1', saleNumber: 'STALE RESPONSE'),
      );
      final staleRequest = repository.delayedResponse!;
      final model = SaleDetailViewModel(
        repository: repository,
        saleId: 'sale-1',
      );

      final firstLoad = model.load();
      await model.load(deduplicate: false);
      expect(model.detail?.sale.saleNumber, 'SALE-SALE-1');

      staleRequest.complete(staleResponse);
      await firstLoad;
      expect(model.detail?.sale.saleNumber, 'SALE-SALE-1');
      model.dispose();
    },
  );
}
