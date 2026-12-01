import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../models/sales_models.dart';
import '../repository/sales_repository.dart';

class SaleDetailViewModel extends ChangeNotifier {
  SaleDetailViewModel({required this.repository, required this.saleId});

  final SalesRepository repository;
  final String saleId;
  SaleDetailResponse? _detail;
  bool _loading = false, _disposed = false;
  int _epoch = 0;
  String? _error;

  SaleDetailResponse? get detail => _detail;
  bool get isLoading => _loading;
  String? get error => _error;

  Future<void> load({bool deduplicate = true}) async {
    final epoch = ++_epoch;
    _loading = true;
    _error = null;
    _notify();
    try {
      final detail = await repository.fetchSaleDetail(
        saleId,
        deduplicate: deduplicate,
      );
      if (!_current(epoch)) return;
      _detail = detail;
    } catch (error) {
      if (!_current(epoch)) return;
      _detail = null;
      _error = error is ApiError ? error.message : 'Could not load sale.';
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
