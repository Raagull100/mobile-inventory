import '../../../core/network/api_error.dart';
import '../../products/models/product_models.dart';

enum MovementType {
  adjustmentIn('ADJUSTMENT_IN', 'Adjustment in'),
  adjustmentOut('ADJUSTMENT_OUT', 'Adjustment out'),
  sale('SALE', 'Sale'),
  saleCancel('SALE_CANCEL', 'Sale cancel');

  const MovementType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static MovementType fromApi(Object? value) => MovementType.values.firstWhere(
    (type) => type.apiValue == value,
    orElse: () => throw const FormatException('Invalid movement type.'),
  );
}

class InventoryMovementItem {
  const InventoryMovementItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.movementType,
    required this.quantity,
    required this.previousStock,
    required this.resultingStock,
    required this.reason,
    required this.referenceId,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.createdAt,
  });

  final String id, productId, productName, productSku, userId;
  final MovementType movementType;
  final int quantity, previousStock, resultingStock;
  final String? reason, referenceId, userName, userRole;
  final DateTime createdAt;

  factory InventoryMovementItem.fromJson(Object? value) {
    final json = _movementObject(value, 'movement');
    return InventoryMovementItem(
      id: _movementString(json['id'], 'movement.id'),
      productId: _movementString(json['productId'], 'movement.productId'),
      productName: _movementString(json['productName'], 'movement.productName'),
      productSku: _movementString(json['productSku'], 'movement.productSku'),
      movementType: MovementType.fromApi(json['movementType']),
      quantity: _movementInt(json['quantity'], 'movement.quantity'),
      previousStock: _movementInt(
        json['previousStock'],
        'movement.previousStock',
      ),
      resultingStock: _movementInt(
        json['resultingStock'],
        'movement.resultingStock',
      ),
      reason: _movementNullableString(json['reason'], 'movement.reason'),
      referenceId: _movementNullableString(
        json['referenceId'],
        'movement.referenceId',
      ),
      userId: _movementString(json['userId'], 'movement.userId'),
      userName: _movementNullableString(json['userName'], 'movement.userName'),
      userRole: _movementNullableString(json['userRole'], 'movement.userRole'),
      createdAt: _movementDate(json['createdAt'], 'movement.createdAt'),
    );
  }
}

class PaginatedMovementsResponse {
  const PaginatedMovementsResponse({
    required this.items,
    required this.pagination,
  });
  final List<InventoryMovementItem> items;
  final PaginationMeta pagination;

  factory PaginatedMovementsResponse.fromJson(Object? value) {
    final json = _movementObject(value, 'movements response');
    final items = json['items'];
    if (items is! List) {
      throw const FormatException('Invalid movements response items.');
    }
    return PaginatedMovementsResponse(
      items: items.map(InventoryMovementItem.fromJson).toList(growable: false),
      pagination: PaginationMeta.fromJson(json['pagination']),
    );
  }
}

Map<String, dynamic> _movementObject(Object? value, String label) {
  if (value is Map<String, dynamic>) return value;
  throw FormatException('Invalid $label response.');
}

String _movementString(Object? value, String label) {
  if (value is String) return value;
  throw FormatException('Invalid $label.');
}

String? _movementNullableString(Object? value, String label) {
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid $label.');
}

int _movementInt(Object? value, String label) {
  if (value is num && value.isFinite && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('Invalid $label.');
}

DateTime _movementDate(Object? value, String label) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Invalid $label.');
}

enum AdjustmentType {
  inStock('IN'),
  outStock('OUT');

  const AdjustmentType(this.apiValue);
  final String apiValue;
}

class AdjustStockRequest {
  const AdjustStockRequest({
    required this.productId,
    required this.type,
    required this.quantity,
    required this.reason,
  });

  final String productId;
  final AdjustmentType type;
  final int quantity;
  final String reason;

  Map<String, Object?> toJson() => {
    'productId': productId,
    'type': type.apiValue,
    'quantity': quantity,
    'reason': reason.trim(),
  };
}

class AdjustedProductSummary {
  const AdjustedProductSummary({
    required this.id,
    required this.name,
    required this.sku,
    required this.currentStock,
    required this.minimumStock,
    required this.isLowStock,
  });

  final String id, name, sku;
  final int currentStock, minimumStock;
  final bool isLowStock;

  factory AdjustedProductSummary.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid adjusted product response.');
    }
    final id = value['id'];
    final name = value['name'];
    final sku = value['sku'];
    final currentStock = value['currentStock'];
    final minimumStock = value['minimumStock'];
    final isLowStock = value['isLowStock'];
    if (id is! String ||
        name is! String ||
        sku is! String ||
        currentStock is! num ||
        minimumStock is! num ||
        isLowStock is! bool ||
        !currentStock.isFinite ||
        !minimumStock.isFinite ||
        currentStock != currentStock.toInt() ||
        minimumStock != minimumStock.toInt()) {
      throw const FormatException('Invalid adjusted product response.');
    }
    return AdjustedProductSummary(
      id: id,
      name: name,
      sku: sku,
      currentStock: currentStock.toInt(),
      minimumStock: minimumStock.toInt(),
      isLowStock: isLowStock,
    );
  }
}

class AdjustStockResponse {
  const AdjustStockResponse({required this.product});
  final AdjustedProductSummary product;

  factory AdjustStockResponse.fromJson(Map<String, dynamic> json) {
    if (json['movement'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid inventory movement response.');
    }
    return AdjustStockResponse(
      product: AdjustedProductSummary.fromJson(json['product']),
    );
  }
}

/// Extracts the current stock supplied by the API for an OUT conflict.
int? currentStockFromError(ApiError error) {
  final details = error.details;
  if (error.code != 'INSUFFICIENT_STOCK' || details is! Map) return null;
  final value = details['currentStock'];
  if (value is! num || !value.isFinite || value < 0 || value != value.toInt()) {
    return null;
  }
  return value.toInt();
}

extension ProductDtoStockUpdate on ProductDto {
  ProductDto withStock({required int currentStock, required bool isLowStock}) =>
      ProductDto(
        id: id,
        name: name,
        sku: sku,
        description: description,
        categoryId: categoryId,
        categoryName: categoryName,
        sellingPrice: sellingPrice,
        currentStock: currentStock,
        minimumStock: minimumStock,
        isActive: isActive,
        isLowStock: isLowStock,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}
