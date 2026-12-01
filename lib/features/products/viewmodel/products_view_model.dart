import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../../../core/utils/debouncer.dart';
import '../models/product_models.dart';
import '../repository/products_repository.dart';

class ProductsViewModel extends ChangeNotifier {
  ProductsViewModel({required this.repository, Debouncer? debouncer})
    : _debouncer = debouncer ?? Debouncer();

  static const pageSize = 10;
  final ProductsRepository repository;
  final Debouncer _debouncer;
  List<ProductDto> _items = const [];
  List<CategoryItem> _categories = const [];
  PaginationMeta _pagination = const PaginationMeta(
    page: 1,
    limit: pageSize,
    total: 0,
    totalPages: 1,
  );
  String _query = '';
  String? _categoryId;
  bool? _isActive;
  bool _lowStockOnly = false;
  bool _loading = false, _categoriesLoading = false, _disposed = false;
  String? _error, _categoryError;
  int _epoch = 0, _categoryEpoch = 0;

  List<ProductDto> get items => _items;
  List<CategoryItem> get categories => _categories;
  PaginationMeta get pagination => _pagination;
  String get query => _query;
  String? get categoryId => _categoryId;
  bool? get isActive => _isActive;
  bool get lowStockOnly => _lowStockOnly;
  bool get isLoading => _loading;
  bool get categoriesLoading => _categoriesLoading;
  String? get error => _error;
  String? get categoryError => _categoryError;

  Future<void> initialize() async {
    await Future.wait([loadProducts(), loadCategories()]);
  }

  Future<void> loadCategories({bool deduplicate = true}) async {
    final epoch = ++_categoryEpoch;
    _categoriesLoading = true;
    _categoryError = null;
    _notify();
    try {
      final values = await repository.fetchCategories(deduplicate: deduplicate);
      if (_disposed || epoch != _categoryEpoch) return;
      _categories = values;
    } catch (_) {
      if (_disposed || epoch != _categoryEpoch) return;
      _categoryError = 'Could not load categories.';
    } finally {
      if (!_disposed && epoch == _categoryEpoch) {
        _categoriesLoading = false;
        _notify();
      }
    }
  }

  void setQuery(String value) {
    _query = value;
    // Invalidate and clear results immediately so an in-flight response for the
    // previous query cannot briefly reappear during the debounce window.
    ++_epoch;
    _items = const [];
    _loading = true;
    _error = null;
    _pagination = const PaginationMeta(
      page: 1,
      limit: pageSize,
      total: 0,
      totalPages: 1,
    );
    _debouncer.run(() => loadProducts(resetPage: true));
    _notify();
  }

  Future<void> setCategory(String? value) =>
      _changeFilter(() => _categoryId = value);
  Future<void> setStatus(bool? value) => _changeFilter(() => _isActive = value);
  Future<void> setLowStockOnly(bool value) =>
      _changeFilter(() => _lowStockOnly = value);

  Future<void> _changeFilter(void Function() change) async {
    _debouncer.cancel();
    change();
    await loadProducts(resetPage: true);
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > _pagination.totalPages || page == _pagination.page) {
      return;
    }
    _debouncer.cancel();
    await loadProducts(page: page);
  }

  Future<void> refresh() async {
    _debouncer.cancel();
    await loadProducts(deduplicate: false);
  }

  Future<void> loadProducts({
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
      var result = await _fetchPage(requestedPage, deduplicate: deduplicate);
      if (_disposed || epoch != _epoch) return;
      if (requestedPage > result.pagination.totalPages) {
        // Another user may have removed/filtered records while this page was
        // open. Re-fetch the last valid page instead of leaving an empty page
        // such as "5 of 1" with no useful forward navigation.
        requestedPage = result.pagination.totalPages < 1
            ? 1
            : result.pagination.totalPages;
        result = await _fetchPage(requestedPage, deduplicate: deduplicate);
        if (_disposed || epoch != _epoch) return;
      }
      _items = result.items;
      _pagination = result.pagination;
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      _items = const [];
      _error = error is ApiError ? error.message : 'Could not load products.';
    } finally {
      if (!_disposed && epoch == _epoch) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<PaginatedProductsResponse> _fetchPage(
    int page, {
    required bool deduplicate,
  }) => repository.fetchProducts(
    page: page,
    limit: pageSize,
    query: _query,
    categoryId: _categoryId,
    isActive: _isActive,
    lowStockOnly: _lowStockOnly ? true : null,
    deduplicate: deduplicate,
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    ++_categoryEpoch;
    _debouncer.cancel();
    super.dispose();
  }
}
