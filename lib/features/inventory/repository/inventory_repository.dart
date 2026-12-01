import '../../../core/network/api_client.dart';
import '../../../core/network/api_paths.dart';
import '../../products/models/product_models.dart';
import '../../products/repository/products_repository.dart';
import '../models/inventory_models.dart';

class InventoryRepository {
  const InventoryRepository({
    required this.apiClient,
    required this.productsRepository,
  });

  final ApiClient apiClient;
  final ProductsRepository productsRepository;

  Future<PaginatedMovementsResponse> fetchMovements({
    required int page,
    int limit = 10,
    String? productId,
    MovementType? movementType,
    String? userId,
    bool deduplicate = true,
  }) async {
    final parameters = <String, String>{'page': '$page', 'limit': '$limit'};
    if (productId != null && productId.trim().isNotEmpty) {
      parameters['productId'] = productId;
    }
    if (movementType != null) {
      parameters['movementType'] = movementType.apiValue;
    }
    if (userId != null && userId.trim().isNotEmpty) {
      parameters['userId'] = userId;
    }
    final query = Uri(queryParameters: parameters).query;
    final response = await apiClient.getJson(
      '${ApiPaths.inventoryMovements}?$query',
      deduplicate: deduplicate,
    );
    return PaginatedMovementsResponse.fromJson(response);
  }

  Future<List<ProductDto>> fetchProductCatalog({bool deduplicate = true}) =>
      productsRepository.fetchCatalog(deduplicate: deduplicate);

  Future<AdjustStockResponse> adjustStock(AdjustStockRequest request) async {
    final response = await apiClient.postJson(
      ApiPaths.inventoryAdjustments,
      body: request.toJson(),
    );
    return AdjustStockResponse.fromJson(response);
  }
}
