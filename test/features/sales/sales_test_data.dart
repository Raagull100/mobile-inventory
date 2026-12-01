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

Map<String, Object?> saleListItemJson({
  String id = 'sale-1',
  String status = 'COMPLETED',
  String totalAmount = '24.70',
}) => {
  'id': id,
  'saleNumber': 'SALE-${id.toUpperCase()}',
  'status': status,
  'totalAmount': totalAmount,
  'createdById': 'user-1',
  'createdByName': 'Test Staff',
  if (status == 'CANCELLED') ...{
    'cancelledById': 'user-2',
    'cancelReason': 'Customer returned item',
    'cancelledAt': '2026-01-02T10:00:00.000Z',
  },
  'createdAt': '2026-01-01T10:00:00.000Z',
  'itemCount': 1,
};

Map<String, Object?> saleDetailJson({
  String id = 'sale-1',
  String status = 'COMPLETED',
  String? saleNumber,
}) => {
  'sale': {
    ...saleListItemJson(id: id, status: status),
    'saleNumber': saleNumber ?? 'SALE-${id.toUpperCase()}',
    'updatedAt': '2026-01-01T10:00:00.000Z',
  },
  'items': [
    {
      'id': 'item-1',
      'productId': 'p1',
      'productName': 'Desk Lamp',
      'productSku': 'LAMP-1',
      'quantity': 2,
      'unitPrice': '12.35',
      'lineTotal': '24.70',
    },
  ],
};
