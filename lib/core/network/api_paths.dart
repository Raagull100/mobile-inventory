/// Shared relative API paths. Keep paths relative so ApiClient can preserve
/// configured base URL prefixes such as `/api`.
class ApiPaths {
  ApiPaths._();

  static const authLogin = '/auth/login';
  static const authMe = '/auth/me';
  static const categories = '/categories';
  static const products = '/products';

  static String productById(String id) =>
      '$products/${Uri.encodeComponent(id)}';
}
