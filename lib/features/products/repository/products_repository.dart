import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../models/product_models.dart';

const productCatalogPageSize = 100;
const maxConcurrentProductCatalogRequests = 4;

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

  /// Loads every page for picker/catalog use, optionally restricting the
  /// result to active products. All product pickers share this pagination
  /// path so none silently stops at the first API page.
  Future<List<ProductDto>> fetchCatalog({
    bool? isActive,
    bool deduplicate = true,
  }) async {
    final firstPage = await fetchProducts(
      page: 1,
      limit: productCatalogPageSize,
      isActive: isActive,
      deduplicate: deduplicate,
    );
    final products = <String, ProductDto>{
      for (final product in firstPage.items) product.id: product,
    };
    final totalPages = firstPage.pagination.totalPages < 1
        ? 1
        : firstPage.pagination.totalPages;

    for (
      var start = 2;
      start <= totalPages;
      start += maxConcurrentProductCatalogRequests
    ) {
      final end = (start + maxConcurrentProductCatalogRequests - 1).clamp(
        start,
        totalPages,
      );
      final pages = await Future.wait([
        for (var page = start; page <= end; page++)
          fetchProducts(
            page: page,
            limit: productCatalogPageSize,
            isActive: isActive,
            deduplicate: deduplicate,
          ),
      ]);
      for (final response in pages) {
        for (final product in response.items) {
          products.putIfAbsent(product.id, () => product);
        }
      }
    }
    return List<ProductDto>.unmodifiable(products.values);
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
