import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_empty_view.dart';
import '../../products/models/product_models.dart';
import '../../products/repository/products_repository.dart';
import '../../products/view/product_detail_screen.dart';
import '../../products/viewmodel/product_detail_view_model.dart';
import '../../products/viewmodel/products_view_model.dart';
import '../models/inventory_models.dart';
import '../viewmodel/movements_view_model.dart';

class MovementsScreen extends StatefulWidget {
  const MovementsScreen({super.key});

  @override
  State<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends State<MovementsScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MovementsViewModel>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movement ledger')),
    body: RefreshIndicator(
      onRefresh: context.read<MovementsViewModel>().refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const _MovementFilters(),
          const SizedBox(height: 8),
          const _MovementResults(),
        ],
      ),
    ),
  );
}

class _MovementFilters extends StatelessWidget {
  const _MovementFilters();

  @override
  Widget build(
    BuildContext context,
  ) => Selector<MovementsViewModel, _FilterState>(
    selector: (_, model) => _FilterState(
      products: model.products,
      productId: model.productId,
      movementType: model.movementType,
      myOnly: model.myMovementsOnly,
      canFilterMine: model.canFilterMyMovements,
      productsError: model.productsError,
      productsLoading: model.productsLoading,
    ),
    builder: (context, state, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.productsLoading) const LinearProgressIndicator(),
        if (state.productsError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(10),
              child: ListTile(
                dense: true,
                title: Text(state.productsError!),
                trailing: IconButton(
                  tooltip: 'Retry products',
                  onPressed: () => context
                      .read<MovementsViewModel>()
                      .loadProducts(deduplicate: false),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
          ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String?>(
                key: const Key('movement-product-filter'),
                isExpanded: true,
                menuMaxHeight: 320,
                initialValue: state.products.any((p) => p.id == state.productId)
                    ? state.productId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Product',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                selectedItemBuilder: (context) => [
                  const Text('All products'),
                  ...state.products.map(
                    (product) => Text(
                      '${product.name} · ${product.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All products'),
                  ),
                  ...state.products.map(
                    (product) => DropdownMenuItem<String?>(
                      value: product.id,
                      child: Text(
                        '${product.name} · ${product.sku}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: context.read<MovementsViewModel>().setProductFilter,
              ),
            ),
            SizedBox(
              width: 210,
              child: DropdownButtonFormField<MovementType?>(
                key: const Key('movement-type-filter'),
                isExpanded: true,
                initialValue: state.movementType,
                decoration: const InputDecoration(
                  labelText: 'Movement type',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<MovementType?>(
                    value: null,
                    child: Text('All types'),
                  ),
                  ...MovementType.values.map(
                    (type) => DropdownMenuItem<MovementType?>(
                      value: type,
                      child: Text(type.label),
                    ),
                  ),
                ],
                onChanged: context
                    .read<MovementsViewModel>()
                    .setMovementTypeFilter,
              ),
            ),
            if (state.canFilterMine)
              FilterChip(
                key: const Key('movement-my-only-filter'),
                label: const Text('My movements'),
                selected: state.myOnly,
                onSelected: context
                    .read<MovementsViewModel>()
                    .setMyMovementsOnly,
              ),
            if (state.productId != null ||
                state.movementType != null ||
                state.myOnly)
              TextButton.icon(
                key: const Key('movement-clear-filters'),
                onPressed: context.read<MovementsViewModel>().clearFilters,
                icon: const Icon(Icons.clear),
                label: const Text('Clear filters'),
              ),
          ],
        ),
      ],
    ),
  );
}

class _FilterState {
  const _FilterState({
    required this.products,
    required this.productId,
    required this.movementType,
    required this.myOnly,
    required this.canFilterMine,
    required this.productsError,
    required this.productsLoading,
  });
  final List<ProductDto> products;
  final String? productId;
  final MovementType? movementType;
  final bool myOnly, canFilterMine, productsLoading;
  final String? productsError;

  @override
  bool operator ==(Object other) =>
      other is _FilterState &&
      identical(products, other.products) &&
      productId == other.productId &&
      movementType == other.movementType &&
      myOnly == other.myOnly &&
      canFilterMine == other.canFilterMine &&
      productsError == other.productsError &&
      productsLoading == other.productsLoading;

  @override
  int get hashCode => Object.hash(
    identityHashCode(products),
    productId,
    movementType,
    myOnly,
    canFilterMine,
    productsError,
    productsLoading,
  );
}

class _MovementResults extends StatelessWidget {
  const _MovementResults();

  @override
  Widget build(BuildContext context) =>
      Selector<MovementsViewModel, _ResultsState>(
        selector: (_, model) => _ResultsState(
          items: model.items,
          pagination: model.pagination,
          isLoading: model.isLoading,
          error: model.error,
        ),
        builder: (context, state, _) {
          if (state.isLoading && state.items.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (state.error != null) {
            return _MovementError(
              message: state.error!,
              onRetry: () => context.read<MovementsViewModel>().loadMovements(
                deduplicate: false,
              ),
            );
          }
          if (state.items.isEmpty) {
            return const SizedBox(
              height: 220,
              child: AppEmptyView(
                icon: Icons.history,
                message: 'No inventory movements match these filters.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.isLoading) const LinearProgressIndicator(),
              ...state.items.map(
                (item) => _MovementCard(
                  item: item,
                  onTap: () => _openProduct(context, item.productId),
                ),
              ),
              _MovementPagination(
                pagination: state.pagination,
                isLoading: state.isLoading,
              ),
            ],
          );
        },
      );
}

void _openProduct(BuildContext context, String productId) {
  final repository = context.read<ProductsRepository>();
  final productsViewModel = context.read<ProductsViewModel>();
  final movementsViewModel = context.read<MovementsViewModel>();
  Get.to<void>(
    () => ChangeNotifierProvider(
      create: (_) =>
          ProductDetailViewModel(repository: repository, productId: productId)
            ..load(),
      child: ProductDetailScreen(
        onProductsChanged: () async {
          await productsViewModel.refresh();
          await movementsViewModel.refresh();
        },
      ),
    ),
  );
}

class _ResultsState {
  const _ResultsState({
    required this.items,
    required this.pagination,
    required this.isLoading,
    required this.error,
  });
  final List<InventoryMovementItem> items;
  final PaginationMeta pagination;
  final bool isLoading;
  final String? error;

  @override
  bool operator ==(Object other) =>
      other is _ResultsState &&
      identical(items, other.items) &&
      pagination.page == other.pagination.page &&
      pagination.limit == other.pagination.limit &&
      pagination.total == other.pagination.total &&
      pagination.totalPages == other.pagination.totalPages &&
      isLoading == other.isLoading &&
      error == other.error;

  @override
  int get hashCode => Object.hash(
    identityHashCode(items),
    pagination.page,
    pagination.limit,
    pagination.total,
    pagination.totalPages,
    isLoading,
    error,
  );
}

class _MovementError extends StatelessWidget {
  const _MovementError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_outlined, size: 40),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('movement-retry'),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.item, required this.onTap});
  final InventoryMovementItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inbound =
        item.movementType == MovementType.adjustmentIn ||
        item.movementType == MovementType.saleCancel;
    final scheme = Theme.of(context).colorScheme;
    final tint = inbound ? scheme.tertiaryContainer : scheme.secondaryContainer;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        key: Key('movement-${item.id}'),
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: tint,
          child: Icon(
            inbound ? Icons.south_west : Icons.north_east,
            color: inbound
                ? scheme.onTertiaryContainer
                : scheme.onSecondaryContainer,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                item.productName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${inbound ? '+' : '−'}${item.quantity}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _MovementTypeBadge(type: item.movementType),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.productSku,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Text('${item.previousStock} → ${item.resultingStock}'),
              if (item.reason?.isNotEmpty == true)
                Text(
                  item.reason!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              Text(
                '${item.userName ?? 'Unknown user'} · ${_formatDate(item.createdAt)}',
              ),
            ],
          ),
        ),
        isThreeLine: true,
      ),
    );
  }
}

class _MovementTypeBadge extends StatelessWidget {
  const _MovementTypeBadge({required this.type});
  final MovementType type;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (type) {
      MovementType.adjustmentIn => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      MovementType.adjustmentOut => (
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      MovementType.sale => (colors.primaryContainer, colors.onPrimaryContainer),
      MovementType.saleCancel => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          type.label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}

class _MovementPagination extends StatelessWidget {
  const _MovementPagination({
    required this.pagination,
    required this.isLoading,
  });
  final PaginationMeta pagination;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      IconButton(
        key: const Key('movement-previous-page'),
        tooltip: 'Previous page',
        onPressed: !isLoading && pagination.page > 1
            ? () => context.read<MovementsViewModel>().goToPage(
                pagination.page - 1,
              )
            : null,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Text(
          'Page ${pagination.page} of ${pagination.totalPages} · ${pagination.total} movements',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      IconButton(
        key: const Key('movement-next-page'),
        tooltip: 'Next page',
        onPressed: !isLoading && pagination.page < pagination.totalPages
            ? () => context.read<MovementsViewModel>().goToPage(
                pagination.page + 1,
              )
            : null,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}
