import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../models/sales_models.dart';
import '../repository/sales_repository.dart';

class SalesListViewModel extends ChangeNotifier {
  SalesListViewModel({required this.repository, required this.currentUserId});

  static const pageSize = 10;
  final SalesRepository repository;
  final String? currentUserId;
  List<SaleListItem> _items = const [];
  SalesPagination _pagination = const SalesPagination(
    page: 1,
    limit: pageSize,
    total: 0,
    totalPages: 1,
  );
  SaleStatus? _status;
  bool _myOnly = false, _loading = false, _disposed = false;
  int _epoch = 0;
  String? _error;

  List<SaleListItem> get items => _items;
  SalesPagination get pagination => _pagination;
  SaleStatus? get status => _status;
  bool get myOnly => _myOnly;
  bool get canFilterMine => currentUserId?.isNotEmpty == true;
  bool get isLoading => _loading;
  String? get error => _error;
  bool get hasFilters => _status != null || _myOnly;

  Future<void> initialize() => load();

  Future<void> setStatus(SaleStatus? value) async {
    if (_status == value) return;
    _status = value;
    await load(resetPage: true);
  }

  Future<void> setMyOnly(bool value) async {
    if (value && !canFilterMine) return;
    if (_myOnly == value) return;
    _myOnly = value;
    await load(resetPage: true);
  }

  Future<void> clearFilters() async {
    if (!hasFilters) return;
    _status = null;
    _myOnly = false;
    await load(resetPage: true);
  }

  Future<void> goToPage(int page) async {
    if (page < 1 || page > _pagination.totalPages || page == _pagination.page) {
      return;
    }
    await load(page: page);
  }

  Future<void> refresh() => load(deduplicate: false);

  Future<void> load({
    int? page,
    bool resetPage = false,
    bool deduplicate = true,
  }) async {
    final epoch = ++_epoch;
    var requestedPage = resetPage ? 1 : page ?? _pagination.page;
    _items = const [];
    if (resetPage || page != null) {
      _pagination = SalesPagination(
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
      var response = await repository.fetchSales(
        page: requestedPage,
        limit: pageSize,
        status: _status,
        createdById: _myOnly ? currentUserId : null,
        deduplicate: deduplicate,
      );
      if (!_current(epoch)) return;
      var totalPages = response.pagination.totalPages.clamp(1, 2147483647);
      if (requestedPage > totalPages) {
        requestedPage = totalPages;
        response = await repository.fetchSales(
          page: requestedPage,
          limit: pageSize,
          status: _status,
          createdById: _myOnly ? currentUserId : null,
          deduplicate: deduplicate,
        );
        if (!_current(epoch)) return;
        totalPages = response.pagination.totalPages.clamp(1, 2147483647);
      }
      _items = response.items;
      _pagination = SalesPagination(
        page: requestedPage,
        limit: response.pagination.limit,
        total: response.pagination.total,
        totalPages: totalPages,
      );
    } catch (error) {
      if (!_current(epoch)) return;
      _items = const [];
      _error = error is ApiError ? error.message : 'Could not load sales.';
    } finally {
      if (_current(epoch)) {
        _loading = false;
        _notify();
      }
    }
  }

  bool _current(int epoch) => !_disposed && epoch == _epoch;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_epoch;
    super.dispose();
  }
}
