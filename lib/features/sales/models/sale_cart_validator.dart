import 'sales_models.dart';

class SaleCartValidator {
  const SaleCartValidator._();

  static String? validate(List<SaleCartLine> lines) {
    if (lines.isEmpty) return 'Add at least one product.';
    if (lines.length > maxSaleLines) {
      return 'A sale cannot contain more than $maxSaleLines products.';
    }

    final selectedIds = <String>{};
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final product = line.product;
      if (product == null) return 'Choose a product for item ${index + 1}.';
      if (!line.isAvailable) {
        return '${product.name} is no longer active. Remove it or choose another product.';
      }
      if (!selectedIds.add(product.id)) {
        return 'A product can only appear once in the sale.';
      }
      final rawQuantity = line.quantityText.trim();
      if (!RegExp(r'^\d+$').hasMatch(rawQuantity)) {
        return 'Enter a whole-number quantity for ${product.name}.';
      }
      final quantity = int.tryParse(rawQuantity);
      if (quantity == null || quantity < 1 || quantity > maxSaleQuantity) {
        return 'Quantity for ${product.name} must be between 1 and $maxSaleQuantity.';
      }
    }
    return null;
  }

  static List<CreateSaleItem>? toRequestItems(List<SaleCartLine> lines) {
    if (validate(lines) != null) return null;
    return lines
        .map(
          (line) => CreateSaleItem(
            productId: line.product!.id,
            quantity: int.parse(line.quantityText.trim()),
          ),
        )
        .toList(growable: false);
  }

  static BigInt estimateTotalCents(List<SaleCartLine> lines) {
    var total = BigInt.zero;
    for (final line in lines) {
      final quantity = int.tryParse(line.quantityText.trim());
      final price = line.product == null
          ? null
          : salePriceCents(line.product!.sellingPrice);
      if (quantity == null || quantity < 1 || price == null) continue;
      total += price * BigInt.from(quantity);
    }
    return total;
  }
}
