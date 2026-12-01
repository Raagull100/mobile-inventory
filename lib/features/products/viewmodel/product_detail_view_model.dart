import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../models/product_models.dart';
import '../repository/products_repository.dart';

class ProductDetailViewModel extends ChangeNotifier {
  ProductDetailViewModel({required this.repository, required this.productId});
  final ProductsRepository repository;
  final String productId;
  ProductDetailResponse? _detail;
  bool _loading = false, _disposed = false;
  String? _error;
  int _epoch = 0;

  ProductDetailResponse? get detail => _detail;
  bool get isLoading => _loading;
  String? get error => _error;

  Future<void> load({bool deduplicate = true}) async {
    final epoch = ++_epoch;
    _loading = true;
    _error = null;
    _notify();
    try {
      final result = await repository.fetchProductDetail(
        productId,
        deduplicate: deduplicate,
      );
      if (_disposed || epoch != _epoch) return;
      _detail = result;
    } catch (error) {
      if (_disposed || epoch != _epoch) return;
      _error = error is ApiError && error.status == 404
          ? 'This product no longer exists.'
          : error is ApiError
          ? error.message
          : 'Could not load this product.';
    } finally {
      if (!_disposed && epoch == _epoch) {
        _loading = false;
        _notify();
      }
    }
  }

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
