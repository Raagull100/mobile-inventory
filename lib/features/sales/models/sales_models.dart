import '../../products/models/product_models.dart';

const maxSaleLines = 100;
const maxSaleQuantity = 2147483647;
const maxSaleTotalCents = 999999999999;

class SaleCartLine {
  const SaleCartLine({
    required this.id,
    required this.product,
    required this.quantityText,
    this.isAvailable = true,
  });

  final int id;
  final ProductDto? product;
  final String quantityText;
  final bool isAvailable;

  SaleCartLine copyWith({
    ProductDto? product,
    String? quantityText,
    bool? isAvailable,
    bool clearProduct = false,
  }) => SaleCartLine(
    id: id,
    product: clearProduct ? null : product ?? this.product,
    quantityText: quantityText ?? this.quantityText,
    isAvailable: isAvailable ?? this.isAvailable,
  );
}

class CreateSaleRequest {
  const CreateSaleRequest({required this.items});
  final List<CreateSaleItem> items;

  Map<String, Object?> toJson() => {
    'items': items
        .map((item) => {'productId': item.productId, 'quantity': item.quantity})
        .toList(growable: false),
  };
}

class CreateSaleItem {
  const CreateSaleItem({required this.productId, required this.quantity});
  final String productId;
  final int quantity;
}

class CreatedSaleSummary {
  const CreatedSaleSummary({
    required this.id,
    required this.saleNumber,
    required this.totalAmount,
  });
  final String id;
  final String saleNumber;
  final String totalAmount;

  factory CreatedSaleSummary.fromJson(Map<String, dynamic> json) {
    final sale = json['sale'];
    if (sale is! Map<String, dynamic> ||
        sale['id'] is! String ||
        sale['saleNumber'] is! String ||
        sale['totalAmount'] is! String) {
      throw const FormatException('Invalid created sale response.');
    }
    final amount = sale['totalAmount'].toString();
    if (!_isDecimalAmount(amount)) {
      throw const FormatException('Invalid sale total amount.');
    }
    return CreatedSaleSummary(
      id: sale['id'] as String,
      saleNumber: sale['saleNumber'] as String,
      totalAmount: amount,
    );
  }
}

enum SaleStatus {
  completed('COMPLETED', 'Completed'),
  cancelled('CANCELLED', 'Cancelled');

  const SaleStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static SaleStatus parse(Object? value) => switch (value) {
    'COMPLETED' => SaleStatus.completed,
    'CANCELLED' => SaleStatus.cancelled,
    _ => throw const FormatException('Invalid sale status.'),
  };
}

class SaleListItem {
  const SaleListItem({
    required this.id,
    required this.saleNumber,
    required this.status,
    required this.totalAmount,
    required this.createdById,
    required this.createdByName,
    required this.cancelledById,
    required this.cancelReason,
    required this.cancelledAt,
    required this.createdAt,
    required this.itemCount,
  });

  final String id, saleNumber, totalAmount, createdById;
  final SaleStatus status;
  final String? createdByName, cancelledById, cancelReason;
  final DateTime? cancelledAt;
  final DateTime createdAt;
  final int itemCount;

  factory SaleListItem.fromJson(Object? value) {
    final json = _map(value, 'sale');
    return SaleListItem(
      id: _requiredString(json['id'], 'sale.id'),
      saleNumber: _requiredString(json['saleNumber'], 'sale.saleNumber'),
      status: SaleStatus.parse(json['status']),
      totalAmount: _decimalAmount(json['totalAmount'], 'sale.totalAmount'),
      createdById: _requiredString(json['createdById'], 'sale.createdById'),
      createdByName: _optionalString(
        json['createdByName'],
        'sale.createdByName',
      ),
      cancelledById: _optionalString(
        json['cancelledById'],
        'sale.cancelledById',
      ),
      cancelReason: _optionalString(json['cancelReason'], 'sale.cancelReason'),
      cancelledAt: _optionalDate(json['cancelledAt'], 'sale.cancelledAt'),
      createdAt: _requiredDate(json['createdAt'], 'sale.createdAt'),
      itemCount: _int(json['itemCount'], 'sale.itemCount'),
    );
  }
}

class PaginatedSalesResponse {
  const PaginatedSalesResponse({required this.items, required this.pagination});
  final List<SaleListItem> items;
  final SalesPagination pagination;

  factory PaginatedSalesResponse.fromJson(Object? value) {
    final json = _map(value, 'sales response');
    final items = json['items'];
    if (items is! List) throw const FormatException('Invalid sales items.');
    return PaginatedSalesResponse(
      items: items.map(SaleListItem.fromJson).toList(growable: false),
      pagination: SalesPagination.fromJson(json['pagination']),
    );
  }
}

class SalesPagination {
  const SalesPagination({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
  final int page, limit, total, totalPages;

  factory SalesPagination.fromJson(Object? value) {
    final json = _map(value, 'sales pagination');
    return SalesPagination(
      page: _int(json['page'], 'pagination.page'),
      limit: _int(json['limit'], 'pagination.limit'),
      total: _int(json['total'], 'pagination.total'),
      totalPages: _int(json['totalPages'], 'pagination.totalPages'),
    );
  }
}

class SaleDetailRecord {
  const SaleDetailRecord({
    required this.id,
    required this.saleNumber,
    required this.status,
    required this.totalAmount,
    required this.createdById,
    required this.createdByName,
    required this.cancelledById,
    required this.cancelReason,
    required this.cancelledAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id, saleNumber, totalAmount, createdById;
  final SaleStatus status;
  final String? createdByName, cancelledById, cancelReason;
  final DateTime? cancelledAt;
  final DateTime createdAt, updatedAt;

  factory SaleDetailRecord.fromJson(Object? value) {
    final json = _map(value, 'sale detail');
    return SaleDetailRecord(
      id: _requiredString(json['id'], 'sale.id'),
      saleNumber: _requiredString(json['saleNumber'], 'sale.saleNumber'),
      status: SaleStatus.parse(json['status']),
      totalAmount: _decimalAmount(json['totalAmount'], 'sale.totalAmount'),
      createdById: _requiredString(json['createdById'], 'sale.createdById'),
      createdByName: _optionalString(
        json['createdByName'],
        'sale.createdByName',
      ),
      cancelledById: _optionalString(
        json['cancelledById'],
        'sale.cancelledById',
      ),
      cancelReason: _optionalString(json['cancelReason'], 'sale.cancelReason'),
      cancelledAt: _optionalDate(json['cancelledAt'], 'sale.cancelledAt'),
      createdAt: _requiredDate(json['createdAt'], 'sale.createdAt'),
      updatedAt: _requiredDate(json['updatedAt'], 'sale.updatedAt'),
    );
  }
}

class SaleItemDto {
  const SaleItemDto({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String id, productId, unitPrice, lineTotal;
  final String? productName, productSku;
  final int quantity;

  factory SaleItemDto.fromJson(Object? value) {
    final json = _map(value, 'sale item');
    return SaleItemDto(
      id: _requiredString(json['id'], 'item.id'),
      productId: _requiredString(json['productId'], 'item.productId'),
      productName: _optionalString(json['productName'], 'item.productName'),
      productSku: _optionalString(json['productSku'], 'item.productSku'),
      quantity: _int(json['quantity'], 'item.quantity'),
      unitPrice: _decimalAmount(json['unitPrice'], 'item.unitPrice'),
      lineTotal: _decimalAmount(json['lineTotal'], 'item.lineTotal'),
    );
  }
}

class SaleDetailResponse {
  const SaleDetailResponse({required this.sale, required this.items});
  final SaleDetailRecord sale;
  final List<SaleItemDto> items;

  factory SaleDetailResponse.fromJson(Object? value) {
    final json = _map(value, 'sale detail response');
    final items = json['items'];
    if (items is! List) throw const FormatException('Invalid sale items.');
    return SaleDetailResponse(
      sale: SaleDetailRecord.fromJson(json['sale']),
      items: items.map(SaleItemDto.fromJson).toList(growable: false),
    );
  }
}

Map<String, dynamic> _map(Object? value, String label) {
  if (value is Map<String, dynamic>) return value;
  throw FormatException('Invalid $label response.');
}

String _requiredString(Object? value, String label) {
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Invalid $label response.');
}

String? _optionalString(Object? value, String label) {
  if (value == null || value is String) return value as String?;
  throw FormatException('Invalid $label response.');
}

String _decimalAmount(Object? value, String label) {
  if (value is String && RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value)) {
    return value;
  }
  throw FormatException('Invalid $label response.');
}

int _int(Object? value, String label) {
  if (value is int && value >= 0) return value;
  if (value is num && value.isFinite && value >= 0 && value == value.toInt()) {
    return value.toInt();
  }
  throw FormatException('Invalid $label response.');
}

DateTime _requiredDate(Object? value, String label) {
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw FormatException('Invalid $label response.');
}

DateTime? _optionalDate(Object? value, String label) =>
    value == null ? null : _requiredDate(value, label);

BigInt? salePriceCents(String value) {
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) return null;
  final whole = BigInt.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return whole * BigInt.from(100) +
      BigInt.parse(fraction.isEmpty ? '0' : fraction);
}

String formatCents(BigInt cents) {
  final whole = cents ~/ BigInt.from(100);
  final fraction = (cents % BigInt.from(100)).toString().padLeft(2, '0');
  return '$whole.$fraction';
}

bool _isDecimalAmount(String value) =>
    RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(value);
