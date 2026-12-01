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
    required this.saleNumber,
    required this.totalAmount,
  });
  final String saleNumber;
  final String totalAmount;

  factory CreatedSaleSummary.fromJson(Map<String, dynamic> json) {
    final sale = json['sale'];
    if (sale is! Map<String, dynamic> ||
        sale['saleNumber'] is! String ||
        (sale['totalAmount'] is! String && sale['totalAmount'] is! num)) {
      throw const FormatException('Invalid created sale response.');
    }
    final amount = sale['totalAmount'].toString();
    if (!_isDecimalAmount(amount)) {
      throw const FormatException('Invalid sale total amount.');
    }
    return CreatedSaleSummary(
      saleNumber: sale['saleNumber'] as String,
      totalAmount: amount,
    );
  }
}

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
