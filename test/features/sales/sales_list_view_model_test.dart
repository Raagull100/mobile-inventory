import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/sales/models/sales_models.dart';
import 'package:mobile_inventory/features/sales/repository/sales_repository.dart';
import 'package:mobile_inventory/features/sales/viewmodel/sales_list_view_model.dart';

import 'sales_test_data.dart';

class _Request {
  const _Request(this.page, this.status, this.createdById, this.deduplicate);
  final int page;
  final SaleStatus? status;
  final String? createdById;
  final bool deduplicate;
}

class _FakeSalesRepository extends Fake implements SalesRepository {
  final requests = <_Request>[];
  Completer<PaginatedSalesResponse>? delayedFirst;
  Object? failure;

  @override
  Future<PaginatedSalesResponse> fetchSales({
    required int page,
    int limit = 10,
    SaleStatus? status,
    String? createdById,
    bool deduplicate = true,
  }) {
    requests.add(_Request(page, status, createdById, deduplicate));
    if (failure != null) return Future.error(failure!);
    final delayed = delayedFirst;
    if (delayed != null) {
      delayedFirst = null;
      return delayed.future;
    }
    return Future.value(_response(page));
  }
}

PaginatedSalesResponse _response(int page, {int totalPages = 2}) =>
    PaginatedSalesResponse(
      items: [SaleListItem.fromJson(saleListItemJson(id: 'sale-$page'))],
      pagination: SalesPagination(
        page: page,
        limit: 10,
        total: 15,
        totalPages: totalPages,
      ),
    );

void main() {
  test(
    'filters by status and current user; clear filters resets page',
    () async {
      final repository = _FakeSalesRepository();
      final model = SalesListViewModel(
        repository: repository,
        currentUserId: 'user-1',
      );
      await model.initialize();
      await model.goToPage(2);
      await model.setStatus(SaleStatus.cancelled);
      await model.setMyOnly(true);

      expect(repository.requests.last.page, 1);
      expect(repository.requests.last.status, SaleStatus.cancelled);
      expect(repository.requests.last.createdById, 'user-1');
      await model.clearFilters();
      expect(repository.requests.last.status, isNull);
      expect(repository.requests.last.createdById, isNull);
      expect(repository.requests.last.page, 1);
      model.dispose();
    },
  );

  test(
    'refresh bypasses deduplication and clears rows on request error',
    () async {
      final repository = _FakeSalesRepository();
      final model = SalesListViewModel(
        repository: repository,
        currentUserId: null,
      );
      await model.initialize();
      repository.failure = const ApiError(
        status: 503,
        code: 'SERVICE_UNAVAILABLE',
        message: 'Service unavailable',
      );
      await model.refresh();

      expect(repository.requests.last.deduplicate, isFalse);
      expect(model.items, isEmpty);
      expect(model.error, 'Service unavailable');
      expect(model.canFilterMine, isFalse);
      model.dispose();
    },
  );

  test('a late response cannot replace data after a newer request', () async {
    final repository = _FakeSalesRepository()
      ..delayedFirst = Completer<PaginatedSalesResponse>();
    final lateResponse = repository.delayedFirst!;
    final model = SalesListViewModel(
      repository: repository,
      currentUserId: 'user-1',
    );
    final oldRequest = model.initialize();
    await model.setStatus(SaleStatus.cancelled);
    lateResponse.complete(_response(1));
    await oldRequest;

    expect(model.items.single.id, 'sale-1');
    expect(model.status, SaleStatus.cancelled);
    model.dispose();
  });
}
