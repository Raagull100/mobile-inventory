import 'package:mobile_inventory/features/products/models/product_models.dart';

ProductDto testProduct({
  String id = 'p1',
  String name = 'Desk Lamp',
  int currentStock = 8,
  int minimumStock = 5,
}) => ProductDto(
  id: id,
  name: name,
  sku: 'LAMP-1',
  description: null,
  categoryId: 'c1',
  categoryName: 'Office',
  sellingPrice: '34.90',
  currentStock: currentStock,
  minimumStock: minimumStock,
  isActive: true,
  isLowStock: currentStock <= minimumStock,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Map<String, Object?> productJson({
  String id = 'p1',
  int currentStock = 8,
  int minimumStock = 5,
}) => {
  'id': id,
  'name': 'Desk Lamp',
  'sku': 'LAMP-1',
  'description': null,
  'categoryId': 'c1',
  'categoryName': 'Office',
  'sellingPrice': '34.90',
  'currentStock': currentStock,
  'minimumStock': minimumStock,
  'isActive': true,
  'isLowStock': currentStock <= minimumStock,
  'createdAt': '2026-01-01T00:00:00.000Z',
  'updatedAt': '2026-01-01T00:00:00.000Z',
};
