import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_error.dart';
import '../../products/models/product_models.dart';
import '../models/sale_cart_validator.dart';
import '../models/sales_models.dart';
import '../repository/sales_repository.dart';

class NewSaleViewModel extends ChangeNotifier {
  NewSaleViewModel({required this.repository});

  final SalesRepository repository;
  List<ProductDto> _products = const [];
  List<SaleCartLine> _lines = const [];
  bool _loadingProducts = false, _submitting = false, _disposed = false;
  String? _catalogError, _submissionError;
  int _loadEpoch = 0, _nextLineId = 0;
  CreatedSaleSummary? _lastCreatedSale;

  List<ProductDto> get products => _products;
  List<SaleCartLine> get lines => _lines;
  bool get isLoadingProducts => _loadingProducts;
  bool get isSubmitting => _submitting;
  String? get catalogError => _catalogError;
  String? get submissionError => _submissionError;
  CreatedSaleSummary? get lastCreatedSale => _lastCreatedSale;
  BigInt get estimatedTotalCents =>
      SaleCartValidator.estimateTotalCents(_lines);
  String? get validationError {
    final cartError = SaleCartValidator.validate(_lines);
    if (cartError != null) return cartError;
    if (estimatedTotalCents > BigInt.from(maxSaleTotalCents)) {
      return 'Estimated sale total exceeds the maximum allowed amount.';
    }
    return null;
  }

  bool get canSubmit => !_submitting && validationError == null;

  Future<void> loadProducts({bool deduplicate = true}) async {
    final epoch = ++_loadEpoch;
    _loadingProducts = true;
    _catalogError = null;
    _notify();
    try {
      final products = await repository.fetchActiveProducts(
        deduplicate: deduplicate,
      );
      if (_disposed || epoch != _loadEpoch) return;
      _products = products;
      final productsById = {
        for (final product in products) product.id: product,
      };
      _lines = List<SaleCartLine>.unmodifiable(
        _lines.map((line) {
          final oldProduct = line.product;
          if (oldProduct == null) return line;
          final currentProduct = productsById[oldProduct.id];
          return currentProduct == null
              ? line.copyWith(isAvailable: false)
              : line.copyWith(product: currentProduct, isAvailable: true);
        }),
      );
    } catch (_) {
      if (_disposed || epoch != _loadEpoch) return;
      _catalogError =
          'Could not load active products. Check your connection and retry.';
    } finally {
      if (!_disposed && epoch == _loadEpoch) {
        _loadingProducts = false;
        _notify();
      }
    }
  }

  bool addLine() {
    if (_submitting || _lines.length >= maxSaleLines) return false;
    _lines = List<SaleCartLine>.unmodifiable([
      ..._lines,
      SaleCartLine(id: _nextLineId++, product: null, quantityText: ''),
    ]);
    _clearSubmissionError();
    _notify();
    return true;
  }

  void removeLine(int lineId) {
    if (_submitting) return;
    _lines = List<SaleCartLine>.unmodifiable(
      _lines.where((line) => line.id != lineId),
    );
    _clearSubmissionError();
    _notify();
  }

  void setProduct(int lineId, String? productId) {
    if (_submitting) return;
    ProductDto? selected;
    if (productId != null) {
      for (final product in _products) {
        if (product.id == productId) {
          selected = product;
          break;
        }
      }
    }
    if (productId != null && selected == null) return;
    if (selected != null &&
        _lines.any(
          (line) => line.id != lineId && line.product?.id == productId,
        )) {
      return;
    }
    _replaceLine(
      lineId,
      (line) => line.copyWith(
        product: selected,
        clearProduct: selected == null,
        isAvailable: true,
      ),
    );
  }

  void setQuantity(int lineId, String quantity) {
    if (_submitting) return;
    _replaceLine(lineId, (line) => line.copyWith(quantityText: quantity));
  }

  Future<CreatedSaleSummary?> submit() async {
    if (!canSubmit) return null;
    final items = SaleCartValidator.toRequestItems(_lines);
    if (items == null) return null;
    _submitting = true;
    _submissionError = null;
    _lastCreatedSale = null;
    _notify();
    try {
      final created = await repository.createSale(
        CreateSaleRequest(items: items),
      );
      if (_disposed) return null;
      _lines = const [];
      _lastCreatedSale = created;
      _submitting = false;
      _notify();
      unawaited(loadProducts(deduplicate: false));
      return created;
    } catch (error) {
      if (_disposed) return null;
      if (error is ApiError) {
        _submissionError = error.message;
        if (error.code == 'INSUFFICIENT_STOCK') {
          _syncAvailableStock(error);
        } else if (error.code == 'PRODUCT_INACTIVE' ||
            error.code == 'PRODUCT_NOT_FOUND') {
          _markUnavailableFromError(error);
          await loadProducts(deduplicate: false);
        }
      } else {
        _submissionError = 'Could not complete the sale. Please try again.';
      }
      return null;
    } finally {
      if (!_disposed) {
        _submitting = false;
        _notify();
      }
    }
  }

  void _syncAvailableStock(ApiError error) {
    if (error.details is! Map) return;
    final details = error.details! as Map;
    final productId = details['productId'];
    final available = details['available'];
    if (productId is! String ||
        available is! num ||
        !available.isFinite ||
        available < 0 ||
        available != available.toInt()) {
      return;
    }
    final stock = available.toInt();
    _products = List<ProductDto>.unmodifiable(
      _products.map(
        (product) => product.id == productId
            ? product.withStock(
                currentStock: stock,
                isLowStock: stock <= product.minimumStock,
              )
            : product,
      ),
    );
    _lines = List<SaleCartLine>.unmodifiable(
      _lines.map(
        (line) => line.product?.id == productId
            ? line.copyWith(
                product: line.product!.withStock(
                  currentStock: stock,
                  isLowStock: stock <= line.product!.minimumStock,
                ),
              )
            : line,
      ),
    );
  }

  void _markUnavailableFromError(ApiError error) {
    final details = error.details;
    final productId = details is Map ? details['productId'] : null;
    _lines = List<SaleCartLine>.unmodifiable(
      _lines.map((line) {
        final product = line.product;
        if (product == null) return line;
        final matchesId = productId is String && product.id == productId;
        // PRODUCT_INACTIVE currently names the affected SKU in its message
        // rather than returning structured productId details.
        final matchesMessage =
            error.code == 'PRODUCT_INACTIVE' &&
            error.message.contains('(${product.sku})');
        final matchesNotFound =
            error.code == 'PRODUCT_NOT_FOUND' &&
            error.message.contains(product.id);
        return matchesId || matchesMessage || matchesNotFound
            ? line.copyWith(isAvailable: false)
            : line;
      }),
    );
  }

  void _replaceLine(int lineId, SaleCartLine Function(SaleCartLine) update) {
    _lines = List<SaleCartLine>.unmodifiable(
      _lines.map((line) => line.id == lineId ? update(line) : line),
    );
    _clearSubmissionError();
    _notify();
  }

  void _clearSubmissionError() => _submissionError = null;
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
