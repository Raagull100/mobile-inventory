import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../../products/models/product_models.dart';
import '../models/inventory_models.dart';
import '../repository/inventory_repository.dart';

class MovementsViewModel extends ChangeNotifier {
  MovementsViewModel({required this.repository, required this.currentUserId});

  static const pageSize = 10;
  final InventoryRepository repository;
  final String? currentUserId;

  List<InventoryMovementItem> _items = const [];
  List<ProductDto> _products = const [];
  PaginationMeta _pagination = const PaginationMeta(
    page: 1,
    limit: pageSize,
    total: 0,
    totalPages: 1,
  );
  String? _productId;
  MovementType? _movementType;
  bool _myMovementsOnly = false;
  bool _loading = false, _productsLoading = false, _disposed = false;
  String? _error, _productsError;
  int _epoch = 0, _productsEpoch = 0;

  List<InventoryMovementItem> get items => _items;
  List<ProductDto> get products => _products;
  PaginationMeta get pagination => _pagination;
  String? get productId => _productId;
  MovementType? get movementType => _movementType;
  bool get myMovementsOnly => _myMovementsOnly;
  bool get canFilterMyMovements => currentUserId?.isNotEmpty == true;
  bool get isLoading => _loading;
  bool get productsLoading => _productsLoading;
  String? get error => _error;
  String? get productsError => _productsError;
  bool get hasFilters =>
      _productId != null || _movementType != null || _myMovementsOnly;

  Future<void> initialize() async {
    await Future.wait([loadMovements(), loadProducts()]);
  }

  Future<void> loadProducts({
    bool deduplicate = true,
    bool refreshMovementsIfFilterCleared = true,
  }) async {
    final epoch = ++_productsEpoch;
    _productsLoading = true;
    _productsError = null;
    _notify();
    try {
      final products = await repository.fetchProductCatalog(
        deduplicate: deduplicate,
      );
      if (_disposed || epoch != _productsEpoch) return;
      _products = products;
      if (_productId != null && !products.any((p) => p.id == _productId)) {
        _productId = null;
        if (refreshMovementsIfFilterCleared) {
          await loadMovements(resetPage: true, deduplicate: deduplicate);
        }
      }
    } catch (_) {
      if (_disposed || epoch != _productsEpoch) return;
      _productsError = 'Could not load products for the filter.';
    } finally {
      if (!_disposed && epoch == _productsEpoch) {
        _productsLoading = false;
        _notify();
      }
    }
  }

  Future<void> refresh() async {
    // Load the catalog first. It may clear a product filter that no longer
    // exists; fetch the ledger once afterward using the final filter state.
    await loadProducts(
      deduplicate: false,
      refreshMovementsIfFilterCleared: false,
    );
    await loadMovements(deduplicate: false);
  }

  Future<void> setProductFilter(String? value) =>
      _changeFilter(() => _productId = value);

  Future<void> setMovementTypeFilter(MovementType? value) =>
      _changeFilter(() => _movementType = value);

  Future<void> setMyMovementsOnly(bool value) {
    if (value && !canFilterMyMovements) return Future<void>.value();
    return _changeFilter(() => _myMovementsOnly = value);
  }

  Future<void> clearFilters() async {
    if (!hasFilters) return;
    _productId = null;
    _movementType = null;
    _myMovementsOnly = false;
    await loadMovements(resetPage: true);
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > _pagination.totalPages || page == _pagination.page) {
      return;
    }
    await loadMovements(page: page);
  }

  Future<void> _changeFilter(void Function() change) async {
    change();
    await loadMovements(resetPage: true);
  }

  Future<void> loadMovements({
    int? page,
    bool resetPage = false,
    bool deduplicate = true,
  }) async {
    final epoch = ++_epoch;
    var requestedPage = resetPage ? 1 : page ?? _pagination.page;
    if (resetPage || page != null) {
      _items = const [];
      _pagination = PaginationMeta(
        page: requestedPage,
        limit: pageSize,
        total: 0,
        totalPages: 1,
      );
    }
    _loading = true;
    _error = null;
    _notify();
    try {
      var response = await _fetch(requestedPage, deduplicate: deduplicate);
      if (_disposed || epoch != _epoch) return;
      var totalPages = _validTotalPages(response.pagination.totalPages);
      if (requestedPage > totalPages) {
        requestedPage = totalPages;
        response = await _fetch(requestedPage, deduplicate: deduplicate);
        if (_disposed || epoch != _epoch) return;
        totalPages = _validTotalPages(response.pagination.totalPages);
      }
      _items = response.items;
      _pagination = PaginationMeta(
        page: requestedPage,
        limit: response.pagination.limit,
        total: response.pagination.total,
        totalPages: totalPages,
      );
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      _items = const [];
      _error = error is ApiError ? error.message : 'Could not load movements.';
    } finally {
      if (!_disposed && epoch == _epoch) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<PaginatedMovementsResponse> _fetch(
    int page, {
    required bool deduplicate,
  }) => repository.fetchMovements(
    page: page,
    limit: pageSize,
    productId: _productId,
    movementType: _movementType,
    userId: _myMovementsOnly ? currentUserId : null,
    deduplicate: deduplicate,
  );

  int _validTotalPages(int totalPages) => totalPages < 1 ? 1 : totalPages;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    ++_productsEpoch;
    super.dispose();
  }
}
