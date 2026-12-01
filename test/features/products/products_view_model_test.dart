import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/network/api_client.dart';
import 'package:mobile_inventory/core/network/api_error.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';
import 'package:mobile_inventory/features/products/repository/products_repository.dart';
import 'package:mobile_inventory/features/products/viewmodel/product_detail_view_model.dart';
import 'package:mobile_inventory/features/products/viewmodel/products_view_model.dart';

class _FakeRepository implements ProductsRepository {
  @override
  ApiClient get apiClient => throw UnimplementedError();

  @override
  Future<List<ProductDto>> fetchCatalog({
    bool? isActive,
    bool deduplicate = true,
  }) async => const [];
  final requests =
      <
        ({
          int page,
          String query,
          String? categoryId,
          bool? active,
          bool lowStock,
          bool deduplicate,
        })
      >[];
  final productResponses = <Completer<PaginatedProductsResponse>>[];
  bool failCategories = false;
  Object? productFailure;
  Object? detailFailure;

  bool? categoryDeduplicate;
  bool? detailDeduplicate;

  @override
  Future<List<CategoryItem>> fetchCategories({bool deduplicate = true}) async {
    categoryDeduplicate = deduplicate;
    if (failCategories) throw StateError('categories offline');
    return const [CategoryItem(id: 'c1', name: 'Office')];
  }

  @override
  Future<PaginatedProductsResponse> fetchProducts({
    required int page,
    int limit = 10,
    String? query,
    String? categoryId,
    bool? isActive,
    bool? lowStockOnly,
    bool deduplicate = true,
  }) {
    requests.add((
      page: page,
      query: query ?? '',
      categoryId: categoryId,
      active: isActive,
      lowStock: lowStockOnly ?? false,
      deduplicate: deduplicate,
    ));
    if (productFailure != null) return Future.error(productFailure!);
    final completer = Completer<PaginatedProductsResponse>();
    productResponses.add(completer);
    return completer.future;
  }

  @override
  Future<ProductDetailResponse> fetchProductDetail(
    String id, {
    bool deduplicate = true,
  }) async {
    detailDeduplicate = deduplicate;
    if (detailFailure != null) throw detailFailure!;
    throw UnimplementedError();
  }
}

PaginatedProductsResponse _page(int page) => PaginatedProductsResponse(
  items: const [],
  pagination: PaginationMeta(page: page, limit: 10, total: 20, totalPages: 2),
);

PaginatedProductsResponse _pageWithMeta({
  required int page,
  required int total,
  required int totalPages,
}) => PaginatedProductsResponse(
  items: const [],
  pagination: PaginationMeta(
    page: page,
    limit: 10,
    total: total,
    totalPages: totalPages,
  ),
);

void main() {
  test('debounces search and resets pagination for a changed query', () async {
    final repository = _FakeRepository();
    final model = ProductsViewModel(repository: repository);
    final initial = model.loadProducts();
    repository.productResponses.first.complete(_page(2));
    await initial;

    model.setQuery('key');
    model.setQuery('keyboard');
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(repository.requests.map((request) => request.page), [1, 1]);
    expect(repository.requests.last.query, 'keyboard');
    repository.productResponses.last.complete(_page(1));
    await Future<void>.delayed(Duration.zero);
    model.dispose();
  });

  test('a late response cannot replace results for a newer request', () async {
    final repository = _FakeRepository();
    final model = ProductsViewModel(repository: repository);
    final older = model.loadProducts();
    final newer = model.loadProducts();
    repository.productResponses[1].complete(_page(2));
    await newer;
    repository.productResponses[0].complete(_page(1));
    await older;
    expect(model.pagination.page, 2);
    model.dispose();
  });

  test(
    'query change hides and invalidates the old page before debounce ends',
    () async {
      final repository = _FakeRepository();
      final model = ProductsViewModel(repository: repository);
      final oldRequest = model.loadProducts();
      model.setQuery('lamp');
      repository.productResponses.first.complete(_page(1));
      await oldRequest;

      expect(model.items, isEmpty);
      expect(model.isLoading, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(repository.requests.last.query, 'lamp');
      repository.productResponses.last.complete(_page(1));
      await Future<void>.delayed(Duration.zero);
      expect(model.isLoading, isFalse);
      model.dispose();
    },
  );

  test('category failure is isolated from product list loading', () async {
    final repository = _FakeRepository()..failCategories = true;
    final model = ProductsViewModel(repository: repository);
    final products = model.loadProducts();
    final categories = model.loadCategories();
    repository.productResponses.first.complete(_page(1));
    await Future.wait([products, categories]);
    expect(model.categoryError, isNotNull);
    expect(model.error, isNull);
    expect(model.pagination.total, 20);
    model.dispose();
  });

  test(
    'category and detail retry can bypass in-flight request deduplication',
    () async {
      final repository = _FakeRepository()
        ..detailFailure = const ApiError(
          status: 404,
          code: 'PRODUCT_NOT_FOUND',
          message: 'Product not found',
        );
      final products = ProductsViewModel(repository: repository);
      await products.loadCategories(deduplicate: false);
      expect(repository.categoryDeduplicate, isFalse);

      final detail = ProductDetailViewModel(
        repository: repository,
        productId: 'p1',
      );
      await detail.load(deduplicate: false);
      expect(repository.detailDeduplicate, isFalse);
      products.dispose();
      detail.dispose();
    },
  );

  test(
    'product request error can be retried into a valid empty result',
    () async {
      final repository = _FakeRepository()
        ..productFailure = const ApiError(
          status: 503,
          code: 'SERVICE_UNAVAILABLE',
          message: 'Service unavailable',
        );
      final model = ProductsViewModel(repository: repository);
      await model.loadProducts();
      expect(model.error, 'Service unavailable');

      repository.productFailure = null;
      final retry = model.refresh();
      repository.productResponses.last.complete(
        _pageWithMeta(page: 1, total: 0, totalPages: 1),
      );
      await retry;
      expect(model.error, isNull);
      expect(model.items, isEmpty);
      expect(model.isLoading, isFalse);
      model.dispose();
    },
  );

  test('category, status, and low-stock filters are sent to the API', () async {
    final repository = _FakeRepository();
    final model = ProductsViewModel(repository: repository);

    final categoryRequest = model.setCategory('c1');
    repository.productResponses.last.complete(_page(1));
    await categoryRequest;
    final statusRequest = model.setStatus(false);
    repository.productResponses.last.complete(_page(1));
    await statusRequest;
    final lowStockRequest = model.setLowStockOnly(true);
    repository.productResponses.last.complete(_page(1));
    await lowStockRequest;

    expect(repository.requests[0].categoryId, 'c1');
    expect(repository.requests[1].active, isFalse);
    expect(repository.requests[2].lowStock, isTrue);
    expect(repository.requests.every((request) => request.page == 1), isTrue);
    model.dispose();
  });

  test(
    'refresh bypasses an existing in-flight GET and uses newest response',
    () async {
      final repository = _FakeRepository();
      final model = ProductsViewModel(repository: repository);
      final olderRequest = model.loadProducts();
      final refreshRequest = model.refresh();

      expect(repository.requests, hasLength(2));
      expect(repository.requests[0].deduplicate, isTrue);
      expect(repository.requests[1].deduplicate, isFalse);
      repository.productResponses[1].complete(
        _pageWithMeta(page: 1, total: 1, totalPages: 1),
      );
      await refreshRequest;
      repository.productResponses[0].complete(
        _pageWithMeta(page: 1, total: 0, totalPages: 1),
      );
      await olderRequest;
      expect(model.pagination.total, 1);
      model.dispose();
    },
  );

  test('refresh clamps to the last valid page if results shrink', () async {
    final repository = _FakeRepository();
    final model = ProductsViewModel(repository: repository);
    final initial = model.loadProducts();
    repository.productResponses.last.complete(
      _pageWithMeta(page: 3, total: 21, totalPages: 3),
    );
    await initial;

    final refresh = model.refresh();
    repository.productResponses.last.complete(
      _pageWithMeta(page: 3, total: 2, totalPages: 1),
    );
    await Future<void>.delayed(Duration.zero);
    expect(repository.requests.last.page, 1);
    repository.productResponses.last.complete(
      _pageWithMeta(page: 1, total: 2, totalPages: 1),
    );
    await refresh;

    expect(model.pagination.page, 1);
    expect(model.pagination.totalPages, 1);
    model.dispose();
  });

  test('product detail maps a backend 404 to a not-found message', () async {
    final repository = _FakeRepository()
      ..detailFailure = const ApiError(
        status: 404,
        code: 'PRODUCT_NOT_FOUND',
        message: 'Product not found',
      );
    final detail = ProductDetailViewModel(
      repository: repository,
      productId: 'p1',
    );

    await detail.load();

    expect(detail.error, 'This product no longer exists.');
    expect(detail.isLoading, isFalse);
    detail.dispose();
  });
}
