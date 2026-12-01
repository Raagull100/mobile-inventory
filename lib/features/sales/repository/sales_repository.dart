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

  Future<CreatedSaleSummary> createSale(CreateSaleRequest request) async {
    final response = await apiClient.postJson(
      ApiPaths.sales,
      body: request.toJson(),
    );
    return CreatedSaleSummary.fromJson(response);
  }
}
