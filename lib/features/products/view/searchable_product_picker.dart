import 'package:flutter/material.dart';

import '../models/product_models.dart';

/// Product picker used by inventory, ledger, and sales flows.
///
/// The caller supplies its already-loaded, paginated catalog. Searching is
/// local, so typing does not issue an API request for every character.
class SearchableProductPicker extends StatelessWidget {
  const SearchableProductPicker({
    super.key,
    required this.products,
    required this.selectedProduct,
    required this.label,
    required this.onChanged,
    required this.testId,
    this.enabled = true,
    this.allowClear = false,
    this.clearLabel = 'Clear selection',
    this.unavailableProductId,
    this.validator,
  });

  final List<ProductDto> products;
  final ProductDto? selectedProduct;
  final String label;
  final ValueChanged<ProductDto?> onChanged;
  final String testId;
  final bool enabled;
  final bool allowClear;
  final String clearLabel;
  final String? unavailableProductId;
  final String? Function(ProductDto?)? validator;

  Future<void> _openPicker(
    BuildContext context,
    FormFieldState<ProductDto> field,
  ) async {
    if (!enabled) return;
    final selection = await showModalBottomSheet<_ProductPickerSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProductPickerSheet(
        products: products,
        allowClear: allowClear,
        clearLabel: clearLabel,
        unavailableProductId: unavailableProductId,
        testId: testId,
      ),
    );
    if (!context.mounted || selection == null) return;
    final product = selection.clear ? null : selection.product;
    field.didChange(product);
    onChanged(product);
  }

  @override
  Widget build(BuildContext context) => FormField<ProductDto>(
    key: ValueKey('$testId:${selectedProduct?.id ?? 'none'}'),
    initialValue: selectedProduct,
    validator: validator,
    builder: (field) => Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        key: Key(testId),
        onTap: enabled ? () => _openPicker(context, field) : null,
        borderRadius: BorderRadius.circular(4),
        child: InputDecorator(
          isEmpty: selectedProduct == null,
          decoration: InputDecoration(
            labelText: label,
            hintText: selectedProduct == null
                ? (allowClear ? clearLabel : 'Choose a product')
                : null,
            border: const OutlineInputBorder(),
            enabled: enabled,
            isDense: true,
            suffixIcon: const Icon(Icons.search),
            errorText: field.errorText,
          ),
          child: selectedProduct == null
              ? const SizedBox.shrink()
              : Text(
                  '${selectedProduct!.name} · ${selectedProduct!.sku}${selectedProduct!.id == unavailableProductId ? ' · Inactive' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
      ),
    ),
  );
}

class _ProductPickerSelection {
  const _ProductPickerSelection.product(this.product) : clear = false;
  const _ProductPickerSelection.clear() : product = null, clear = true;

  final ProductDto? product;
  final bool clear;
}

class _ProductPickerSheet extends StatefulWidget {
  const _ProductPickerSheet({
    required this.products,
    required this.allowClear,
    required this.clearLabel,
    required this.unavailableProductId,
    required this.testId,
  });

  final List<ProductDto> products;
  final bool allowClear;
  final String clearLabel;
  final String? unavailableProductId;
  final String testId;

  @override
  State<_ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends State<_ProductPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = _query.trim().toLowerCase();
    final matches = widget.products
        .where((product) {
          return normalizedQuery.isEmpty ||
              product.name.toLowerCase().contains(normalizedQuery) ||
              product.sku.toLowerCase().contains(normalizedQuery);
        })
        .toList(growable: false);
    final media = MediaQuery.of(context);
    final availableHeight = media.size.height - media.viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: media.viewInsets.bottom + 16,
      ),
      child: SizedBox(
        height: availableHeight * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              'Choose a product',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              key: Key('${widget.testId}-search'),
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                labelText: 'Search name or SKU',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                normalizedQuery.isEmpty
                    ? '${widget.products.length} products · scroll to browse'
                    : '${matches.length} of ${widget.products.length} products',
                key: Key('${widget.testId}-count'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView.builder(
                key: Key('${widget.testId}-options'),
                itemCount:
                    (widget.allowClear ? 1 : 0) +
                    (matches.isEmpty ? 1 : matches.length),
                itemBuilder: (context, index) {
                  if (widget.allowClear && index == 0) {
                    return ListTile(
                      key: Key('${widget.testId}-clear'),
                      leading: const Icon(Icons.clear),
                      title: Text(widget.clearLabel),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(const _ProductPickerSelection.clear()),
                    );
                  }
                  if (matches.isEmpty) {
                    return const ListTile(
                      enabled: false,
                      title: Text('No matching products.'),
                    );
                  }
                  final product = matches[index - (widget.allowClear ? 1 : 0)];
                  final unavailable = product.id == widget.unavailableProductId;
                  return ListTile(
                    key: Key('${widget.testId}-option-${product.id}'),
                    enabled: !unavailable,
                    title: Text('${product.name} · ${product.sku}'),
                    subtitle: Text('${product.currentStock} in stock'),
                    trailing: unavailable ? const Text('Inactive') : null,
                    onTap: unavailable
                        ? null
                        : () => Navigator.of(
                            context,
                          ).pop(_ProductPickerSelection.product(product)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
