import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../products/models/product_models.dart';
import '../../products/repository/products_repository.dart';
import '../models/sales_models.dart';

class SalesRepository {
  const SalesRepository({
    required this.apiClient,
    required this.productsRepository,
  });

  final ApiClient apiClient;
  final ProductsRepository productsRepository;

  Future<List<ProductDto>> fetchActiveProducts({bool deduplicate = true}) =>
      productsRepository.fetchCatalog(isActive: true, deduplicate: deduplicate);

  Future<PaginatedSalesResponse> fetchSales({
    required int page,
    int limit = 10,
    SaleStatus? status,
    String? createdById,
    bool deduplicate = true,
  }) async {
    final query = <String, String>{'page': '$page', 'limit': '$limit'};
    if (status != null) query['status'] = status.apiValue;
    if (createdById != null && createdById.trim().isNotEmpty) {
      query['createdById'] = createdById.trim();
    }
    final response = await apiClient.getJson(
      '${ApiPaths.sales}?${Uri(queryParameters: query).query}',
      deduplicate: deduplicate,
    );
    return PaginatedSalesResponse.fromJson(response);
  }

  Future<SaleDetailResponse> fetchSaleDetail(
    String id, {
    bool deduplicate = true,
  }) async {
    final response = await apiClient.getJson(
      ApiPaths.saleById(id),
      deduplicate: deduplicate,
    );
    return SaleDetailResponse.fromJson(response);
  }

  Future<CreatedSaleSummary> createSale(CreateSaleRequest request) async {
    final response = await apiClient.postJson(
      ApiPaths.sales,
      body: request.toJson(),
    );
    return CreatedSaleSummary.fromJson(response);
  }
}
