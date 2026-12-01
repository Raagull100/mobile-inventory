import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_async_button.dart';
import '../../../core/widgets/app_empty_view.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/app_loader.dart';
import '../../products/models/product_models.dart';
import '../../products/view/searchable_product_picker.dart';
import '../models/sales_models.dart';
import '../viewmodel/new_sale_view_model.dart';

class NewSaleScreen extends StatefulWidget {
  const NewSaleScreen({super.key, this.onSaleCreated, this.showAppBar = true});

  final Future<void> Function(CreatedSaleSummary sale)? onSaleCreated;
  final bool showAppBar;

  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NewSaleViewModel>().loadProducts();
    });
  }

  Future<void> _submit() async {
    final model = context.read<NewSaleViewModel>();
    final validationError = model.validationError;
    if (validationError != null) {
      AppFeedback.error(context, validationError);
      return;
    }
    final result = await model.submit();
    if (!mounted) return;
    if (result != null) {
      AppFeedback.success(
        context,
        'Sale ${result.saleNumber} completed · \$${result.totalAmount}',
      );
      final callback = widget.onSaleCreated;
      if (callback != null) unawaited(callback(result));
    } else if (model.submissionError != null) {
      AppFeedback.error(context, model.submissionError!);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.showAppBar ? AppBar(title: const Text('New sale')) : null,
    body: Selector<NewSaleViewModel, _CatalogState>(
      selector: (_, model) => _CatalogState(
        products: model.products,
        isLoading: model.isLoadingProducts,
        error: model.catalogError,
      ),
      builder: (context, state, _) {
        if (state.isLoading && state.products.isEmpty) {
          return const AppLoader(label: 'Loading active products');
        }
        if (state.error != null && state.products.isEmpty) {
          return _CatalogError(
            message: state.error!,
            onRetry: () => context.read<NewSaleViewModel>().loadProducts(
              deduplicate: false,
            ),
          );
        }
        if (state.products.isEmpty) {
          return const AppEmptyView(
            icon: Icons.point_of_sale_outlined,
            message: 'There are no active products available to sell.',
          );
        }
        return RefreshIndicator(
          onRefresh: () =>
              context.read<NewSaleViewModel>().loadProducts(deduplicate: false),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (state.isLoading) const LinearProgressIndicator(),
              if (state.error != null)
                _CatalogWarning(
                  message: state.error!,
                  onRetry: () => context.read<NewSaleViewModel>().loadProducts(
                    deduplicate: false,
                  ),
                ),
              const _CartLines(),
              const SizedBox(height: 12),
              Selector<NewSaleViewModel, ({int lineCount, bool submitting})>(
                selector: (_, model) => (
                  lineCount: model.lines.length,
                  submitting: model.isSubmitting,
                ),
                builder: (context, state, _) => OutlinedButton.icon(
                  key: const Key('sale-add-line'),
                  onPressed: state.submitting || state.lineCount >= maxSaleLines
                      ? null
                      : () => context.read<NewSaleViewModel>().addLine(),
                  icon: const Icon(Icons.add),
                  label: Text(
                    state.lineCount >= maxSaleLines
                        ? 'Sale item limit reached'
                        : 'Add product',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const _SaleEstimate(),
              const SizedBox(height: 16),
              Selector<NewSaleViewModel, bool>(
                selector: (_, model) => model.isSubmitting,
                builder: (context, submitting, _) => AppAsyncButton(
                  key: const Key('sale-submit'),
                  isLoading: submitting,
                  onPressed: submitting ? null : _submit,
                  child: const Text('Complete sale'),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _CatalogState {
  const _CatalogState({
    required this.products,
    required this.isLoading,
    required this.error,
  });
  final List<ProductDto> products;
  final bool isLoading;
  final String? error;

  @override
  bool operator ==(Object other) =>
      other is _CatalogState &&
      identical(products, other.products) &&
      isLoading == other.isLoading &&
      error == other.error;

  @override
  int get hashCode => Object.hash(identityHashCode(products), isLoading, error);
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('sale-products-retry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _CatalogWarning extends StatelessWidget {
  const _CatalogWarning({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        textColor: colors.onErrorContainer,
        iconColor: colors.onErrorContainer,
        title: Text(message),
        trailing: IconButton(
          tooltip: 'Retry products',
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
        ),
      ),
    );
  }
}

class _CartLines extends StatelessWidget {
  const _CartLines();

  @override
  Widget build(BuildContext context) => Selector<NewSaleViewModel, _LinesState>(
    selector: (_, model) => _LinesState(
      lines: model.lines,
      products: model.products,
      submitting: model.isSubmitting,
      loadingProducts: model.isLoadingProducts,
    ),
    builder: (context, state, _) {
      if (state.lines.isEmpty) {
        return const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Text('Your sale is empty. Add a product to begin.'),
          ),
        );
      }
      return Column(
        children: state.lines
            .map(
              (line) => _SaleLineCard(
                key: ValueKey('sale-line-${line.id}'),
                line: line,
                products: state.products,
                disabled: state.submitting || state.loadingProducts,
              ),
            )
            .toList(growable: false),
      );
    },
  );
}

class _LinesState {
  const _LinesState({
    required this.lines,
    required this.products,
    required this.submitting,
    required this.loadingProducts,
  });
  final List<SaleCartLine> lines;
  final List<ProductDto> products;
  final bool submitting;
  final bool loadingProducts;

  @override
  bool operator ==(Object other) =>
      other is _LinesState &&
      identical(lines, other.lines) &&
      identical(products, other.products) &&
      submitting == other.submitting &&
      loadingProducts == other.loadingProducts;

  @override
  int get hashCode => Object.hash(
    identityHashCode(lines),
    identityHashCode(products),
    submitting,
    loadingProducts,
  );
}

class _SaleLineCard extends StatefulWidget {
  const _SaleLineCard({
    super.key,
    required this.line,
    required this.products,
    required this.disabled,
  });
  final SaleCartLine line;
  final List<ProductDto> products;
  final bool disabled;

  @override
  State<_SaleLineCard> createState() => _SaleLineCardState();
}

class _SaleLineCardState extends State<_SaleLineCard> {
  late final TextEditingController _quantityController = TextEditingController(
    text: widget.line.quantityText,
  );

  @override
  void didUpdateWidget(covariant _SaleLineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_quantityController.text != widget.line.quantityText) {
      _quantityController.value = TextEditingValue(
        text: widget.line.quantityText,
        selection: TextSelection.collapsed(
          offset: widget.line.quantityText.length,
        ),
      );
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.line.product;
    final availableOtherProducts = widget.products
        .where(
          (product) =>
              product.id == selected?.id ||
              !context.read<NewSaleViewModel>().lines.any(
                (other) =>
                    other.id != widget.line.id &&
                    other.product?.id == product.id,
              ),
        )
        .toList(growable: false);
    final choices = [
      ...availableOtherProducts,
      if (selected != null &&
          !availableOtherProducts.any((p) => p.id == selected.id))
        selected,
    ];
    final stockWarning =
        selected != null &&
        (int.tryParse(widget.line.quantityText) ?? 0) > selected.currentStock;
    return Card(
      key: Key('sale-line-card-${widget.line.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: SearchableProductPicker(
                    key: Key('sale-product-${widget.line.id}'),
                    products: choices,
                    selectedProduct: selected,
                    label: 'Product',
                    testId: 'sale-product',
                    enabled: !widget.disabled,
                    allowClear: true,
                    clearLabel: 'Choose a product',
                    unavailableProductId: widget.line.isAvailable
                        ? null
                        : selected?.id,
                    onChanged: (product) => context
                        .read<NewSaleViewModel>()
                        .setProduct(widget.line.id, product?.id),
                  ),
                ),
                IconButton(
                  key: Key('sale-remove-${widget.line.id}'),
                  tooltip: 'Remove item',
                  onPressed: widget.disabled
                      ? null
                      : () => context.read<NewSaleViewModel>().removeLine(
                          widget.line.id,
                        ),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: Key('sale-quantity-${widget.line.id}'),
              controller: _quantityController,
              enabled: !widget.disabled,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Quantity',
                border: OutlineInputBorder(),
              ),
              onChanged: (value) => context
                  .read<NewSaleViewModel>()
                  .setQuantity(widget.line.id, value),
            ),
            if (selected != null) ...[
              const SizedBox(height: 8),
              Text(
                'Unit price: \$${selected.sellingPrice} · In stock: ${selected.currentStock}',
              ),
            ],
            if (stockWarning)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Quantity is above the last loaded stock. The server will verify current availability.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (!widget.line.isAvailable)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'This product is no longer active. Remove it before submitting.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SaleEstimate extends StatelessWidget {
  const _SaleEstimate();

  @override
  Widget build(
    BuildContext context,
  ) => Selector<NewSaleViewModel, ({BigInt cents, String? validationError})>(
    selector: (_, model) => (
      cents: model.estimatedTotalCents,
      validationError: model.validationError,
    ),
    builder: (context, state, _) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estimated total: \$${formatCents(state.cents)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Estimate only. The server calculates the final total using current prices.',
            ),
            if (state.validationError != null) ...[
              const SizedBox(height: 8),
              Text(
                state.validationError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
