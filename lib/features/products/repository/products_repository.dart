import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../models/product_models.dart';

class ProductsRepository {
  const ProductsRepository({required this.apiClient});
  final ApiClient apiClient;

  Future<List<CategoryItem>> fetchCategories({bool deduplicate = true}) async {
    final response = await apiClient.getJson(
      ApiPaths.categories,
      deduplicate: deduplicate,
    );
    final values = response['categories'];
    if (values is! List) {
      throw const FormatException('Invalid categories response.');
    }
    return values.map(CategoryItem.fromJson).toList(growable: false);
  }

  Future<PaginatedProductsResponse> fetchProducts({
    required int page,
    int limit = 10,
    String? query,
    String? categoryId,
    bool? isActive,
    bool? lowStockOnly,
    bool deduplicate = true,
  }) async {
    final parameters = <String, String>{'page': '$page', 'limit': '$limit'};
    if (query != null && query.trim().isNotEmpty) {
      parameters['q'] = query.trim();
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      parameters['categoryId'] = categoryId;
    }
    if (isActive != null) parameters['isActive'] = '$isActive';
    if (lowStockOnly == true) parameters['lowStockOnly'] = 'true';
    final suffix = Uri(queryParameters: parameters).query;
    final response = await apiClient.getJson(
      '${ApiPaths.products}?$suffix',
      deduplicate: deduplicate,
    );
    return PaginatedProductsResponse.fromJson(response);
  }

  Future<ProductDetailResponse> fetchProductDetail(
    String id, {
    bool deduplicate = true,
  }) async {
    final response = await apiClient.getJson(
      ApiPaths.productById(id),
      deduplicate: deduplicate,
    );
    return ProductDetailResponse.fromJson(response);
  }
}
