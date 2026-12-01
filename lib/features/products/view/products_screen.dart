import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_empty_view.dart';
import '../models/product_models.dart';
import '../repository/products_repository.dart';
import '../viewmodel/product_detail_view_model.dart';
import '../viewmodel/products_view_model.dart';
import 'product_detail_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, this.onOtherStockChanged});

  final Future<void> Function()? onOtherStockChanged;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ProductsViewModel>().initialize();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Products')),
    body: RefreshIndicator(
      onRefresh: context.read<ProductsViewModel>().refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const _ProductSearchField(),
          const SizedBox(height: 12),
          const _Filters(),
          const SizedBox(height: 8),
          _ProductsResults(onOpenProduct: _openProduct),
        ],
      ),
    ),
  );

  Future<void> _openProduct(ProductDto product) async {
    final productsViewModel = context.read<ProductsViewModel>();
    await Get.to<void>(
      () => ChangeNotifierProvider(
        create: (context) => ProductDetailViewModel(
          repository: context.read<ProductsRepository>(),
          productId: product.id,
        )..load(),
        child: ProductDetailScreen(
          onProductsChanged: () async {
            await productsViewModel.refresh();
            await widget.onOtherStockChanged?.call();
          },
        ),
      ),
    );
  }
}

class _ProductSearchField extends StatefulWidget {
  const _ProductSearchField();

  @override
  State<_ProductSearchField> createState() => _ProductSearchFieldState();
}

class _ProductSearchFieldState extends State<_ProductSearchField> {
  late final TextEditingController _controller = TextEditingController();
  bool _syncingFromViewModel = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (mounted && !_syncingFromViewModel) setState(() {});
  }

  void _syncController(String query) {
    if (_controller.text == query) return;
    _syncingFromViewModel = true;
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
      composing: TextRange.empty,
    );
    _syncingFromViewModel = false;
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Selector<ProductsViewModel, String>(
    selector: (_, model) => model.query,
    builder: (context, query, _) {
      _syncController(query);
      return TextField(
        key: const Key('products-search'),
        controller: _controller,
        onChanged: context.read<ProductsViewModel>().setQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: 'Search name or SKU',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _controller.clear();
                    context.read<ProductsViewModel>().setQuery('');
                  },
                  icon: const Icon(Icons.close),
                ),
        ),
      );
    },
  );
}

class _Filters extends StatelessWidget {
  const _Filters();

  @override
  Widget build(BuildContext context) =>
      Selector<
        ProductsViewModel,
        ({
          List<CategoryItem> categories,
          String? categoryId,
          bool? status,
          bool lowStock,
          String? categoryError,
        })
      >(
        selector: (_, model) => (
          categories: model.categories,
          categoryId: model.categoryId,
          status: model.isActive,
          lowStock: model.lowStockOnly,
          categoryError: model.categoryError,
        ),
        builder: (context, filters, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                DropdownButton<String?>(
                  key: const Key('products-category-filter'),
                  value: filters.categoryId,
                  hint: const Text('All categories'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All categories'),
                    ),
                    ...filters.categories.map(
                      (category) => DropdownMenuItem<String?>(
                        value: category.id,
                        child: Text(category.name),
                      ),
                    ),
                  ],
                  onChanged: context.read<ProductsViewModel>().setCategory,
                ),
                DropdownButton<bool?>(
                  key: const Key('products-status-filter'),
                  value: filters.status,
                  hint: const Text('Any status'),
                  items: const [
                    DropdownMenuItem<bool?>(
                      value: null,
                      child: Text('Any status'),
                    ),
                    DropdownMenuItem<bool?>(value: true, child: Text('Active')),
                    DropdownMenuItem<bool?>(
                      value: false,
                      child: Text('Inactive'),
                    ),
                  ],
                  onChanged: context.read<ProductsViewModel>().setStatus,
                ),
                FilterChip(
                  key: const Key('products-low-stock-filter'),
                  label: const Text('Low stock'),
                  selected: filters.lowStock,
                  onSelected: context.read<ProductsViewModel>().setLowStockOnly,
                ),
              ],
            ),
            if (filters.categoryError != null)
              TextButton.icon(
                onPressed: () => context
                    .read<ProductsViewModel>()
                    .loadCategories(deduplicate: false),
                icon: const Icon(Icons.refresh),
                label: const Text('Categories unavailable. Retry'),
              ),
          ],
        ),
      );
}

class _ProductsResults extends StatelessWidget {
  const _ProductsResults({required this.onOpenProduct});
  final ValueChanged<ProductDto> onOpenProduct;

  @override
  Widget build(BuildContext context) =>
      Selector<
        ProductsViewModel,
        ({
          List<ProductDto> items,
          PaginationMeta pagination,
          bool isLoading,
          String? error,
        })
      >(
        selector: (_, model) => (
          items: model.items,
          pagination: model.pagination,
          isLoading: model.isLoading,
          error: model.error,
        ),
        builder: (context, state, _) {
          if (state.isLoading && state.items.isEmpty && state.error == null) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (state.error != null) {
            return _ErrorPanel(
              message: state.error!,
              onRetry: context.read<ProductsViewModel>().refresh,
            );
          }
          return Column(
            children: [
              if (state.isLoading) const LinearProgressIndicator(),
              if (state.items.isEmpty)
                const SizedBox(
                  height: 160,
                  child: AppEmptyView(
                    message: 'No products match these filters.',
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                for (final product in state.items)
                  _ProductCard(
                    product: product,
                    onTap: () => onOpenProduct(product),
                  ),
                const SizedBox(height: 8),
                _Pagination(
                  pagination: state.pagination,
                  isLoading: state.isLoading,
                  onPage: context.read<ProductsViewModel>().goToPage,
                ),
              ],
            ],
          );
        },
      );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final ProductDto product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      key: Key('product-${product.id}'),
      onTap: onTap,
      title: Text(product.name),
      subtitle: Text(
        '${product.sku} · ${product.categoryName ?? 'Uncategorized'}\nStock ${product.currentStock} · Min ${product.minimumStock}',
      ),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '\$${product.sellingPrice}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              if (product.isLowStock)
                const _Badge(label: 'Low stock', warning: true),
              _Badge(
                label: product.isActive ? 'Active' : 'Inactive',
                inactive: !product.isActive,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.pagination,
    required this.isLoading,
    required this.onPage,
  });
  final PaginationMeta pagination;
  final bool isLoading;
  final Future<void> Function(int) onPage;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        onPressed: pagination.page > 1 && !isLoading
            ? () => onPage(pagination.page - 1)
            : null,
        icon: const Icon(Icons.chevron_left),
        tooltip: 'Previous page',
      ),
      Text(
        'Page ${pagination.page} of ${pagination.totalPages} · ${pagination.total} products',
      ),
      IconButton(
        onPressed: pagination.page < pagination.totalPages && !isLoading
            ? () => onPage(pagination.page + 1)
            : null,
        icon: const Icon(Icons.chevron_right),
        tooltip: 'Next page',
      ),
    ],
  );
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    this.warning = false,
    this.inactive = false,
  });
  final String label;
  final bool warning, inactive;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = warning
        ? colors.error
        : inactive
        ? colors.outline
        : colors.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(label, style: TextStyle(color: color, fontSize: 11)),
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_outlined, size: 42),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}
