import 'package:mobile_inventory/features/products/models/product_models.dart';

ProductDto saleTestProduct({
  String id = 'p1',
  String name = 'Desk Lamp',
  int currentStock = 8,
  String sellingPrice = '12.35',
}) => ProductDto(
  id: id,
  name: name,
  sku: id == 'p1' ? 'LAMP-1' : 'SKU-$id',
  description: null,
  categoryId: 'c1',
  categoryName: 'Office',
  sellingPrice: sellingPrice,
  currentStock: currentStock,
  minimumStock: 2,
  isActive: true,
  isLowStock: currentStock <= 2,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Map<String, Object?> saleProductJson({
  String id = 'p1',
  String name = 'Desk Lamp',
  int currentStock = 8,
  String sellingPrice = '12.35',
}) => {
  'id': id,
  'name': name,
  'sku': id == 'p1' ? 'LAMP-1' : 'SKU-$id',
  'description': null,
  'categoryId': 'c1',
  'categoryName': 'Office',
  'sellingPrice': sellingPrice,
  'currentStock': currentStock,
  'minimumStock': 2,
  'isActive': true,
  'isLowStock': currentStock <= 2,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-01T00:00:00.000Z',
};
