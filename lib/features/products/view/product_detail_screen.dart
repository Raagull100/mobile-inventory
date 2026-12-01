import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_empty_view.dart';
import '../../../core/widgets/app_loader.dart';
import '../../inventory/repository/inventory_repository.dart';
import '../../inventory/view/stock_adjustment_screen.dart';
import '../../inventory/viewmodel/stock_adjustment_view_model.dart';
import '../models/product_models.dart';
import '../viewmodel/product_detail_view_model.dart';

class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, this.onProductsChanged});

  final Future<void> Function()? onProductsChanged;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: Get.back,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Product details'),
    ),
    body:
        Selector<
          ProductDetailViewModel,
          ({ProductDetailResponse? detail, bool isLoading, String? error})
        >(
          selector: (_, model) => (
            detail: model.detail,
            isLoading: model.isLoading,
            error: model.error,
          ),
          builder: (context, state, _) {
            if (state.isLoading && state.detail == null) {
              return const AppLoader(label: 'Loading product details');
            }
            if (state.error != null) {
              return _DetailError(
                message: state.error!,
                onRetry: () => context.read<ProductDetailViewModel>().load(
                  deduplicate: false,
                ),
              );
            }
            final detail = state.detail;
            if (detail == null) {
              return const AppEmptyView(
                message: 'Product details are unavailable.',
              );
            }
            return _DetailContent(
              detail: detail,
              onAdjustStock: () => _openAdjustment(context, detail.product.id),
            );
          },
        ),
  );

  Future<void> _openAdjustment(BuildContext context, String productId) async {
    final repository = context.read<InventoryRepository>();
    final detailViewModel = context.read<ProductDetailViewModel>();
    await Get.to<void>(
      () => ChangeNotifierProvider(
        create: (_) => StockAdjustmentViewModel(
          repository: repository,
          preselectedProductId: productId,
        ),
        child: StockAdjustmentScreen(
          onAdjustmentSaved: () {
            unawaited(detailViewModel.load(deduplicate: false));
            final refreshProducts = onProductsChanged;
            if (refreshProducts != null) unawaited(refreshProducts());
          },
        ),
      ),
    );
  }
}

class _DetailContent extends StatelessWidget {
  const _DetailContent({required this.detail, required this.onAdjustStock});
  final ProductDetailResponse detail;
  final VoidCallback onAdjustStock;

  @override
  Widget build(BuildContext context) {
    final product = detail.product;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text('SKU ${product.sku}'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    _StatusBadge(
                      label: product.isActive ? 'Active' : 'Inactive',
                      warning: !product.isActive,
                    ),
                    if (product.isLowStock)
                      const _StatusBadge(label: 'Low stock', warning: true),
                  ],
                ),
                const Divider(height: 24),
                _InfoRow(
                  label: 'Category',
                  value: product.categoryName ?? 'Uncategorized',
                ),
                _InfoRow(
                  label: 'Selling price',
                  value: '\$${product.sellingPrice}',
                ),
                _InfoRow(
                  label: 'Current stock',
                  value: '${product.currentStock}',
                ),
                _InfoRow(
                  label: 'Minimum stock',
                  value: '${product.minimumStock}',
                ),
                if (product.description?.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Description',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(product.description!),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('product-adjust-stock'),
          onPressed: onAdjustStock,
          icon: const Icon(Icons.tune),
          label: const Text('Adjust stock'),
        ),
        const SizedBox(height: 18),
        Text(
          'Recent stock movements',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (detail.recentMovements.isEmpty)
          const SizedBox(
            height: 140,
            child: AppEmptyView(
              message: 'No stock movements yet.',
              icon: Icons.history,
            ),
          )
        else
          ...detail.recentMovements.map(
            (movement) => _MovementTile(movement: movement),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: Text(value, textAlign: TextAlign.end, softWrap: true),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, this.warning = false});
  final String label;
  final bool warning;
  @override
  Widget build(BuildContext context) {
    final color = warning
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Chip(
      label: Text(label),
      side: BorderSide(color: color),
      labelStyle: TextStyle(color: color),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement});
  final ProductRecentMovement movement;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(
        movement.movementType.endsWith('_IN') ||
                movement.movementType == 'SALE_CANCEL'
            ? Icons.south_west
            : Icons.north_east,
      ),
      title: Text(movement.movementType.replaceAll('_', ' ')),
      subtitle: Text(
        '${movement.previousStock} → ${movement.resultingStock}${movement.reason == null ? '' : '\n${movement.reason}'}\n${movement.userName ?? 'Unknown user'} · ${movement.createdAt.toLocal()}',
      ),
      isThreeLine: true,
      trailing: Text('${movement.quantity}'),
    ),
  );
}

class _DetailError extends StatelessWidget {
  const _DetailError({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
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
    ),
  );
}
