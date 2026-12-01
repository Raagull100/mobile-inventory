/// Shared relative API paths. Keep paths relative so ApiClient can preserve
/// configured base URL prefixes such as `/api`.
class ApiPaths {
  ApiPaths._();

  static const authLogin = '/auth/login';
  static const authMe = '/auth/me';
  static const categories = '/categories';
  static const products = '/products';
  static const inventoryAdjustments = '/inventory/adjustments';
  static const inventoryMovements = '/inventory/movements';
  static const sales = '/sales';

  static String productById(String id) =>
      '$products/${Uri.encodeComponent(id)}';

  static String saleById(String id) => '$sales/${Uri.encodeComponent(id)}';
}
