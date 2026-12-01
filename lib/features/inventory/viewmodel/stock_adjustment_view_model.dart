import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../../products/models/product_models.dart';
import '../models/adjustment_validator.dart';
import '../models/inventory_models.dart';
import '../repository/inventory_repository.dart';

class StockAdjustmentViewModel extends ChangeNotifier {
  StockAdjustmentViewModel({
    required this.repository,
    this.preselectedProductId,
  }) : _selectedProductId = preselectedProductId;

  final InventoryRepository repository;
  final String? preselectedProductId;
  List<ProductDto> _products = const [];
  String? _selectedProductId;
  AdjustmentType _type = AdjustmentType.inStock;
  String _quantity = '';
  String _reason = '';
  bool _loadingProducts = false;
  bool _submitting = false;
  bool _disposed = false;
  int _loadEpoch = 0;
  String? _catalogError;
  String? _submissionError;

  List<ProductDto> get products => _products;
  String? get selectedProductId => _selectedProductId;
  ProductDto? get selectedProduct {
    for (final product in _products) {
      if (product.id == _selectedProductId) return product;
    }
    return null;
  }

  AdjustmentType get type => _type;
  String get quantity => _quantity;
  String get reason => _reason;
  bool get isLoadingProducts => _loadingProducts;
  bool get isSubmitting => _submitting;
  String? get catalogError => _catalogError;
  String? get submissionError => _submissionError;
  bool get isEmpty =>
      !_loadingProducts && _catalogError == null && _products.isEmpty;

  String? get validationError => AdjustmentValidator.form(
    productId: _selectedProductId,
    type: _type,
    quantity: _quantity,
    reason: _reason,
  );

  Future<void> loadProducts({bool deduplicate = true}) async {
    final epoch = ++_loadEpoch;
    _loadingProducts = true;
    _catalogError = null;
    _notify();
    try {
      final products = await repository.fetchProductCatalog(
        deduplicate: deduplicate,
      );
      if (!_isCurrentLoad(epoch)) return;
      _products = products;
      if (_selectedProductId != null &&
          !products.any((product) => product.id == _selectedProductId)) {
        _selectedProductId = null;
      }
    } catch (_) {
      if (!_isCurrentLoad(epoch)) return;
      _catalogError =
          'Could not load products. Check your connection and retry.';
    } finally {
      if (_isCurrentLoad(epoch)) {
        _loadingProducts = false;
        _notify();
      }
    }
  }

  void selectProduct(String? value) {
    _selectedProductId = value;
    _clearSubmissionError();
    _notify();
  }

  void setType(AdjustmentType value) {
    _type = value;
    _clearSubmissionError();
    _notify();
  }

  void setQuantity(String value) {
    _quantity = value;
    _clearSubmissionError();
    _notify();
  }

  void setReason(String value) {
    _reason = value;
    _clearSubmissionError();
    _notify();
  }

  Future<bool> submit() async {
    if (_submitting || validationError != null || selectedProduct == null) {
      return false;
    }
    final productId = _selectedProductId!;
    final parsedQuantity = int.parse(_quantity.trim());
    _submitting = true;
    _submissionError = null;
    _notify();

    try {
      final response = await repository.adjustStock(
        AdjustStockRequest(
          productId: productId,
          type: _type,
          quantity: parsedQuantity,
          reason: _reason,
        ),
      );
      if (_disposed) return false;
      _products = List<ProductDto>.unmodifiable(
        _products.map((product) {
          if (product.id != response.product.id) return product;
          return product.withStock(
            currentStock: response.product.currentStock,
            isLowStock: response.product.isLowStock,
          );
        }),
      );
      _quantity = '';
      _reason = '';
      return true;
    } catch (error) {
      if (_disposed) return false;
      if (error is ApiError) {
        final currentStock = currentStockFromError(error);
        if (currentStock != null) {
          _updateSelectedStock(currentStock);
        }
        _submissionError = error.message;
      } else {
        _submissionError = 'Could not update stock. Please try again.';
      }
      return false;
    } finally {
      if (!_disposed) {
        _submitting = false;
        _notify();
      }
    }
  }

  void _updateSelectedStock(int currentStock) {
    _products = List<ProductDto>.unmodifiable(
      _products.map((product) {
        if (product.id != _selectedProductId) return product;
        return product.withStock(
          currentStock: currentStock,
          isLowStock: currentStock <= product.minimumStock,
        );
      }),
    );
  }

  void _clearSubmissionError() => _submissionError = null;

  bool _isCurrentLoad(int epoch) => !_disposed && epoch == _loadEpoch;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_loadEpoch;
    super.dispose();
  }
}
