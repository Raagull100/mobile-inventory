class CategoryItem {
  const CategoryItem({required this.id, required this.name});

  final String id;
  final String name;

  factory CategoryItem.fromJson(Object? value) {
    final json = _object(value, 'category');
    return CategoryItem(
      id: _string(json['id'], 'category.id'),
      name: _string(json['name'], 'category.name'),
    );
  }
}

class ProductDto {
  const ProductDto({
    required this.id,
    required this.name,
    required this.sku,
    required this.description,
    required this.categoryId,
    required this.categoryName,
    required this.sellingPrice,
    required this.currentStock,
    required this.minimumStock,
    required this.isActive,
    required this.isLowStock,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id, name, sku;
  final String? description, categoryName;
  final String categoryId;

  /// Kept as a decimal string so cents remain exact for display.
  final String sellingPrice;
  final int currentStock, minimumStock;
  final bool isActive, isLowStock;
  final DateTime createdAt, updatedAt;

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

  factory ProductDto.fromJson(Object? value) {
    final json = _object(value, 'product');
    return ProductDto(
      id: _string(json['id'], 'product.id'),
      name: _string(json['name'], 'product.name'),
      sku: _string(json['sku'], 'product.sku'),
      description: _nullableString(json['description'], 'product.description'),
      categoryId: _string(json['categoryId'], 'product.categoryId'),
      categoryName: _nullableString(
        json['categoryName'],
        'product.categoryName',
      ),
      sellingPrice: _decimalString(
        json['sellingPrice'],
        'product.sellingPrice',
      ),
      currentStock: _number(
        json['currentStock'],
        'product.currentStock',
      ).toInt(),
      minimumStock: _number(
        json['minimumStock'],
        'product.minimumStock',
      ).toInt(),
      isActive: _bool(json['isActive'], 'product.isActive'),
      isLowStock: _bool(json['isLowStock'], 'product.isLowStock'),
      createdAt: _date(json['createdAt'], 'product.createdAt'),
      updatedAt: _date(json['updatedAt'], 'product.updatedAt'),
    );
  }
}

class PaginationMeta {
  const PaginationMeta({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
  final int page, limit, total, totalPages;

  factory PaginationMeta.fromJson(Object? value) {
    final json = _object(value, 'pagination');
    return PaginationMeta(
      page: _number(json['page'], 'pagination.page').toInt(),
      limit: _number(json['limit'], 'pagination.limit').toInt(),
      total: _number(json['total'], 'pagination.total').toInt(),
      totalPages: _number(json['totalPages'], 'pagination.totalPages').toInt(),
    );
  }
}

class PaginatedProductsResponse {
  const PaginatedProductsResponse({
    required this.items,
    required this.pagination,
  });
  final List<ProductDto> items;
  final PaginationMeta pagination;

  factory PaginatedProductsResponse.fromJson(Object? value) {
    final json = _object(value, 'products response');
    final items = json['items'];
    if (items is! List) {
      throw const FormatException('Invalid products response items.');
    }
    return PaginatedProductsResponse(
      items: items.map(ProductDto.fromJson).toList(growable: false),
      pagination: PaginationMeta.fromJson(json['pagination']),
    );
  }
}

class ProductRecentMovement {
  const ProductRecentMovement({
    required this.id,
    required this.movementType,
    required this.quantity,
    required this.previousStock,
    required this.resultingStock,
    required this.reason,
    required this.referenceId,
    required this.userName,
    required this.createdAt,
  });
  final String id, movementType;
  final int quantity, previousStock, resultingStock;
  final String? reason, referenceId, userName;
  final DateTime createdAt;

  factory ProductRecentMovement.fromJson(Object? value) {
    final json = _object(value, 'movement');
    return ProductRecentMovement(
      id: _string(json['id'], 'movement.id'),
      movementType: _string(json['movementType'], 'movement.movementType'),
      quantity: _number(json['quantity'], 'movement.quantity').toInt(),
      previousStock: _number(
        json['previousStock'],
        'movement.previousStock',
      ).toInt(),
      resultingStock: _number(
        json['resultingStock'],
        'movement.resultingStock',
      ).toInt(),
      reason: _nullableString(json['reason'], 'movement.reason'),
      referenceId: _nullableString(json['referenceId'], 'movement.referenceId'),
      userName: _nullableString(json['userName'], 'movement.userName'),
      createdAt: _date(json['createdAt'], 'movement.createdAt'),
    );
  }
}

class ProductDetailResponse {
  const ProductDetailResponse({
    required this.product,
    required this.recentMovements,
  });
  final ProductDto product;
  final List<ProductRecentMovement> recentMovements;

  factory ProductDetailResponse.fromJson(Object? value) {
    final json = _object(value, 'product detail');
    final movements = json['recentMovements'];
    if (movements is! List) {
      throw const FormatException('Invalid recent movements.');
    }
    return ProductDetailResponse(
      product: ProductDto.fromJson(json['product']),
      recentMovements: movements
          .map(ProductRecentMovement.fromJson)
          .toList(growable: false),
    );
  }
}

Map<String, dynamic> _object(Object? value, String label) {
  if (value is Map<String, dynamic>) return value;
  throw FormatException('Invalid $label response.');
}

String _string(Object? value, String label) {
  if (value is String) return value;
  throw FormatException('Invalid $label response.');
}

String? _nullableString(Object? value, String label) {
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid $label response.');
}

num _number(Object? value, String label) {
  if (value is num) return value;
  if (value is String) {
    final parsed = num.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Invalid $label response.');
}

String _decimalString(Object? value, String label) {
  if (value is String && RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) {
    return value;
  }
  throw FormatException('Invalid $label response.');
}

bool _bool(Object? value, String label) {
  if (value is bool) return value;
  throw FormatException('Invalid $label response.');
}

DateTime _date(Object? value, String label) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Invalid $label response.');
}
