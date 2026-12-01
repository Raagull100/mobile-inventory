import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';
import 'package:mobile_inventory/features/inventory/repository/inventory_repository.dart';
import 'package:mobile_inventory/features/inventory/viewmodel/movements_view_model.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';

import 'inventory_test_data.dart';

class _FakeInventoryRepository implements InventoryRepository {
  @override
  ApiClient get apiClient => throw UnimplementedError();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  final requests =
      <
        ({
          int page,
          int limit,
          String? productId,
          MovementType? movementType,
          String? userId,
          bool deduplicate,
        })
      >[];
  final responses = <Completer<PaginatedMovementsResponse>>[];
  Object? movementFailure;
  Object? productFailure;
  List<ProductDto> catalog = [testProduct()];
  bool? lastCatalogDeduplicate;

  @override
  Future<PaginatedMovementsResponse> fetchMovements({
    required int page,
    int limit = 10,
    String? productId,
    MovementType? movementType,
    String? userId,
    bool deduplicate = true,
  }) {
    requests.add((
      page: page,
      limit: limit,
      productId: productId,
      movementType: movementType,
      userId: userId,
      deduplicate: deduplicate,
    ));
    if (movementFailure != null) return Future.error(movementFailure!);
    final response = Completer<PaginatedMovementsResponse>();
    responses.add(response);
    return response.future;
  }

  @override
  Future<List<ProductDto>> fetchProductCatalog({
    bool deduplicate = true,
  }) async {
    lastCatalogDeduplicate = deduplicate;
    if (productFailure != null) throw productFailure!;
    return catalog;
  }
}

PaginatedMovementsResponse _page({
  required int page,
  int total = 20,
  int totalPages = 2,
  List<InventoryMovementItem> items = const [],
}) => PaginatedMovementsResponse(
  items: items,
  pagination: PaginationMeta(
    page: page,
    limit: 10,
    total: total,
    totalPages: totalPages,
  ),
);

void main() {
  test(
    'filters and My movements are sent as server query parameters',
    () async {
      final repository = _FakeInventoryRepository();
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: 'user-7',
      );
      final productRequest = model.setProductFilter('p1');
      repository.responses.last.complete(_page(page: 1));
      await productRequest;
      final typeRequest = model.setMovementTypeFilter(MovementType.sale);
      repository.responses.last.complete(_page(page: 1));
      await typeRequest;
      final userRequest = model.setMyMovementsOnly(true);
      repository.responses.last.complete(_page(page: 1));
      await userRequest;

      expect(repository.requests.last.productId, 'p1');
      expect(repository.requests.last.movementType, MovementType.sale);
      expect(repository.requests.last.userId, 'user-7');
      expect(repository.requests.map((request) => request.page), [1, 1, 1]);
      model.dispose();
    },
  );

  test('clear filters resets all filters and paging to page one', () async {
    final repository = _FakeInventoryRepository();
    final model = MovementsViewModel(
      repository: repository,
      currentUserId: 'user-7',
    );
    final filterRequest = model.setMovementTypeFilter(MovementType.sale);
    repository.responses.last.complete(_page(page: 1));
    await filterRequest;
    final clearRequest = model.clearFilters();
    repository.responses.last.complete(_page(page: 1));
    await clearRequest;

    expect(model.hasFilters, isFalse);
    expect(repository.requests.last.productId, isNull);
    expect(repository.requests.last.movementType, isNull);
    expect(repository.requests.last.userId, isNull);
    expect(repository.requests.last.page, 1);
    model.dispose();
  });

  test(
    'pagination requests server pages and clamps when total shrinks',
    () async {
      final repository = _FakeInventoryRepository();
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: null,
      );
      final initial = model.loadMovements();
      repository.responses.last.complete(
        _page(page: 1, totalPages: 3, total: 21),
      );
      await initial;
      final next = model.goToPage(2);
      repository.responses.last.complete(
        _page(page: 2, totalPages: 3, total: 21),
      );
      await next;
      expect(repository.requests.last.page, 2);

      final refresh = model.loadMovements(deduplicate: false);
      repository.responses.last.complete(
        _page(page: 2, totalPages: 1, total: 2),
      );
      await Future<void>.delayed(Duration.zero);
      expect(repository.requests.last.page, 1);
      repository.responses.last.complete(
        _page(page: 1, totalPages: 1, total: 2),
      );
      await refresh;
      expect(model.pagination.page, 1);
      model.dispose();
    },
  );

  test(
    'late movement response cannot replace results for newer filters',
    () async {
      final repository = _FakeInventoryRepository();
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: null,
      );
      final older = model.loadMovements();
      final newer = model.setMovementTypeFilter(MovementType.sale);
      repository.responses[1].complete(_page(page: 1));
      await newer;
      repository.responses[0].complete(
        _page(page: 1, total: 100, totalPages: 10),
      );
      await older;
      expect(model.pagination.total, 20);
      expect(model.movementType, MovementType.sale);
      model.dispose();
    },
  );

  test(
    'pagination clamps an invalid zero totalPages response to page one',
    () async {
      final repository = _FakeInventoryRepository();
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: null,
      );
      final initial = model.loadMovements();
      repository.responses.last.complete(
        _page(page: 1, total: 21, totalPages: 3),
      );
      await initial;

      final pageThree = model.goToPage(3);
      repository.responses.last.complete(
        _page(page: 3, total: 0, totalPages: 0),
      );
      await Future<void>.delayed(Duration.zero);
      expect(repository.requests.last.page, 1);
      repository.responses.last.complete(
        _page(page: 1, total: 0, totalPages: 0),
      );
      await pageThree;
      expect(model.pagination.page, 1);
      expect(model.pagination.totalPages, 1);
      model.dispose();
    },
  );

  test(
    'refresh removes an obsolete product filter without duplicate ledger requests',
    () async {
      final repository = _FakeInventoryRepository()
        ..catalog = [testProduct(id: 'p2')];
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: null,
      );
      final filtered = model.setProductFilter('p2');
      repository.responses.last.complete(_page(page: 1));
      await filtered;

      repository.catalog = [testProduct(id: 'p1')];
      final requestCount = repository.requests.length;
      final refresh = model.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(repository.requests, hasLength(requestCount + 1));
      expect(repository.requests.last.productId, isNull);
      expect(repository.requests.last.deduplicate, isFalse);
      repository.responses.last.complete(_page(page: 1));
      await refresh;
      expect(model.productId, isNull);
      expect(repository.requests, hasLength(requestCount + 1));
      model.dispose();
    },
  );

  test(
    'movement error clears rows and manual retry bypasses deduplication',
    () async {
      final repository = _FakeInventoryRepository()
        ..movementFailure = StateError('offline');
      final model = MovementsViewModel(
        repository: repository,
        currentUserId: null,
      );
      await model.loadMovements();
      expect(model.error, isNotNull);
      expect(model.items, isEmpty);

      repository.movementFailure = null;
      final retry = model.loadMovements(deduplicate: false);
      expect(repository.requests.last.deduplicate, isFalse);
      repository.responses.last.complete(_page(page: 1));
      await retry;
      expect(model.error, isNull);
      model.dispose();
    },
  );

  test('My movements cannot be enabled without a signed-in user id', () async {
    final repository = _FakeInventoryRepository();
    final model = MovementsViewModel(
      repository: repository,
      currentUserId: null,
    );
    await model.setMyMovementsOnly(true);
    expect(repository.requests, isEmpty);
    expect(model.myMovementsOnly, isFalse);
    model.dispose();
  });
}
