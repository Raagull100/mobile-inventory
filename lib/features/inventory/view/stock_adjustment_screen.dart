import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_async_button.dart';
import '../../../core/widgets/app_empty_view.dart';
import '../../../core/widgets/app_feedback.dart';
import '../../../core/widgets/app_loader.dart';
import '../models/adjustment_validator.dart';
import '../models/inventory_models.dart';
import '../viewmodel/stock_adjustment_view_model.dart';
import '../../products/models/product_models.dart';

class StockAdjustmentScreen extends StatefulWidget {
  const StockAdjustmentScreen({super.key, this.onAdjustmentSaved});

  final VoidCallback? onAdjustmentSaved;

  @override
  State<StockAdjustmentScreen> createState() => _StockAdjustmentScreenState();
}

class _StockAdjustmentScreenState extends State<StockAdjustmentScreen> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<StockAdjustmentViewModel>().loadProducts();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Adjust stock')),
    body: Selector<StockAdjustmentViewModel, _CatalogViewState>(
      selector: (_, model) => _CatalogViewState(
        products: model.products,
        isLoading: model.isLoadingProducts,
        error: model.catalogError,
      ),
      builder: (context, state, _) {
        if (state.isLoading && state.products.isEmpty) {
          return const AppLoader(label: 'Loading products');
        }
        if (state.error != null && state.products.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 42),
                  const SizedBox(height: 12),
                  Text(state.error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('adjust-products-retry'),
                    onPressed: state.isLoading
                        ? null
                        : () => context
                              .read<StockAdjustmentViewModel>()
                              .loadProducts(deduplicate: false),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }
        if (state.products.isEmpty) {
          return const Center(
            child: AppEmptyView(
              icon: Icons.inventory_2_outlined,
              message: 'No products are available for stock adjustment.',
            ),
          );
        }
        return _AdjustmentForm(
          key: const Key('stock-adjustment-form'),
          isRefreshing: state.isLoading,
          catalogError: state.error,
          onRetryCatalog: () => context
              .read<StockAdjustmentViewModel>()
              .loadProducts(deduplicate: false),
          onAdjustmentSaved: widget.onAdjustmentSaved,
        );
      },
    ),
  );
}

class _CatalogViewState {
  const _CatalogViewState({
    required this.products,
    required this.isLoading,
    required this.error,
  });
  final List<ProductDto> products;
  final bool isLoading;
  final String? error;

  @override
  bool operator ==(Object other) =>
      other is _CatalogViewState &&
      identical(products, other.products) &&
      isLoading == other.isLoading &&
      error == other.error;

  @override
  int get hashCode => Object.hash(identityHashCode(products), isLoading, error);
}

class _AdjustmentForm extends StatefulWidget {
  const _AdjustmentForm({
    super.key,
    required this.isRefreshing,
    this.catalogError,
    this.onRetryCatalog,
    this.onAdjustmentSaved,
  });
  final bool isRefreshing;
  final String? catalogError;
  final VoidCallback? onRetryCatalog;
  final VoidCallback? onAdjustmentSaved;

  @override
  State<_AdjustmentForm> createState() => _AdjustmentFormState();
}

class _AdjustmentFormState extends State<_AdjustmentForm> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _quantityController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final model = context.read<StockAdjustmentViewModel>();
    if (model.selectedProductId == null) return;
    final succeeded = await model.submit();
    if (!context.mounted) return;
    if (succeeded) {
      _quantityController.clear();
      _reasonController.clear();
      AppFeedback.success(context, 'Stock adjustment saved.');
      widget.onAdjustmentSaved?.call();
    } else if (model.submissionError != null) {
      AppFeedback.error(context, model.submissionError!);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    child: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.paddingOf(context).bottom + 32,
      ),
      children: [
        if (widget.isRefreshing) const LinearProgressIndicator(),
        if (widget.catalogError != null) ...[
          _CatalogWarning(
            message: widget.catalogError!,
            isLoading: widget.isRefreshing,
            onRetry: widget.onRetryCatalog,
          ),
          const SizedBox(height: 12),
        ],
        const _ProductPicker(),
        const SizedBox(height: 20),
        const _StockSummary(),
        const SizedBox(height: 20),
        const _AdjustmentTypePicker(),
        const SizedBox(height: 16),
        Selector<StockAdjustmentViewModel, bool>(
          selector: (_, model) => model.isSubmitting,
          builder: (context, submitting, _) => TextFormField(
            key: const Key('adjustment-quantity'),
            controller: _quantityController,
            enabled: !submitting,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Quantity',
              hintText: 'Enter a whole number',
              border: OutlineInputBorder(),
            ),
            validator: (value) => AdjustmentValidator.quantity(value ?? ''),
            onChanged: context.read<StockAdjustmentViewModel>().setQuantity,
          ),
        ),
        const SizedBox(height: 16),
        Selector<StockAdjustmentViewModel, bool>(
          selector: (_, model) => model.isSubmitting,
          builder: (context, submitting, _) => TextFormField(
            key: const Key('adjustment-reason'),
            controller: _reasonController,
            enabled: !submitting,
            maxLength: maxAdjustmentReasonLength,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Why is stock being adjusted?',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            validator: (value) => AdjustmentValidator.reason(value ?? ''),
            onChanged: context.read<StockAdjustmentViewModel>().setReason,
          ),
        ),
        Selector<StockAdjustmentViewModel, bool>(
          selector: (_, model) => model.isSubmitting,
          builder: (context, submitting, _) => AppAsyncButton(
            key: const Key('adjustment-submit'),
            isLoading: submitting,
            onPressed: submitting ? null : () => _submit(context),
            child: const Text('Save adjustment'),
          ),
        ),
      ],
    ),
  );
}

class _CatalogWarning extends StatelessWidget {
  const _CatalogWarning({
    required this.message,
    required this.isLoading,
    required this.onRetry,
  });

  final String message;
  final bool isLoading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.errorContainer,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          TextButton(
            key: const Key('adjust-products-retry-inline'),
            onPressed: isLoading ? null : onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

class _ProductPicker extends StatelessWidget {
  const _ProductPicker();

  @override
  Widget build(BuildContext context) =>
      Selector<StockAdjustmentViewModel, _ProductPickerState>(
        selector: (_, model) => _ProductPickerState(
          products: model.products,
          selectedId: model.selectedProductId,
          submitting: model.isSubmitting,
        ),
        builder: (context, state, _) => DropdownButtonFormField<String>(
          key: const Key('adjustment-product'),
          isExpanded: true,
          menuMaxHeight: 320,
          initialValue: state.products.any((p) => p.id == state.selectedId)
              ? state.selectedId
              : null,
          decoration: const InputDecoration(
            labelText: 'Product',
            border: OutlineInputBorder(),
          ),
          selectedItemBuilder: (context) => state.products
              .map(
                (product) => Text(
                  '${product.name} · ${product.sku}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              )
              .toList(growable: false),
          items: state.products
              .map(
                (product) => DropdownMenuItem(
                  value: product.id,
                  child: Text(
                    '${product.name} · ${product.sku}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(growable: false),
          onChanged: state.submitting
              ? null
              : context.read<StockAdjustmentViewModel>().selectProduct,
          validator: (value) => AdjustmentValidator.productId(value),
        ),
      );
}

class _ProductPickerState {
  const _ProductPickerState({
    required this.products,
    required this.selectedId,
    required this.submitting,
  });
  final List<ProductDto> products;
  final String? selectedId;
  final bool submitting;

  @override
  bool operator ==(Object other) =>
      other is _ProductPickerState &&
      identical(products, other.products) &&
      selectedId == other.selectedId &&
      submitting == other.submitting;

  @override
  int get hashCode =>
      Object.hash(identityHashCode(products), selectedId, submitting);
}

class _StockSummary extends StatelessWidget {
  const _StockSummary();

  @override
  Widget build(BuildContext context) =>
      Selector<StockAdjustmentViewModel, ({int? stock, int? minimum})>(
        selector: (_, model) => (
          stock: model.selectedProduct?.currentStock,
          minimum: model.selectedProduct?.minimumStock,
        ),
        builder: (context, state, _) {
          if (state.stock == null) return const SizedBox.shrink();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Current stock: ${state.stock}'),
                  Text('Minimum stock: ${state.minimum}'),
                ],
              ),
            ),
          );
        },
      );
}

class _AdjustmentTypePicker extends StatelessWidget {
  const _AdjustmentTypePicker();

  @override
  Widget build(BuildContext context) =>
      Selector<StockAdjustmentViewModel, ({AdjustmentType type, bool busy})>(
        selector: (_, model) => (type: model.type, busy: model.isSubmitting),
        builder: (context, state, _) => SegmentedButton<AdjustmentType>(
          key: const Key('adjustment-type'),
          segments: const [
            ButtonSegment(
              value: AdjustmentType.inStock,
              label: Text('Stock in'),
              icon: Icon(Icons.add),
            ),
            ButtonSegment(
              value: AdjustmentType.outStock,
              label: Text('Stock out'),
              icon: Icon(Icons.remove),
            ),
          ],
          selected: {state.type},
          onSelectionChanged: state.busy
              ? null
              : (selection) => context.read<StockAdjustmentViewModel>().setType(
                  selection.first,
                ),
        ),
      );
}
