import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/features/products/models/product_models.dart';
import 'package:mobile_inventory/features/products/view/searchable_product_picker.dart';

ProductDto _product(String id, String name, String sku) => ProductDto(
  id: id,
  name: name,
  sku: sku,
  description: null,
  categoryId: 'category-1',
  categoryName: 'Office',
  sellingPrice: '10.00',
  currentStock: 4,
  minimumStock: 1,
  isActive: true,
  isLowStock: false,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  testWidgets('searches product names and SKUs and returns selection', (
    tester,
  ) async {
    ProductDto? selected;
    final products = [
      _product('p1', 'Desk Lamp', 'LAMP-1'),
      _product('p2', 'Notebook', 'OFFICE-42'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchableProductPicker(
            products: products,
            selectedProduct: null,
            label: 'Product',
            testId: 'test-product',
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );
    expect(find.text('Choose a product'), findsOneWidget);
    expect(find.text('Product'), findsOneWidget);

    await tester.tap(find.byKey(const Key('test-product')));
    await tester.pumpAndSettle();
    expect(find.text('2 products · scroll to browse'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('test-product-search')),
      'office-42',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test-product-option-p1')), findsNothing);
    expect(find.byKey(const Key('test-product-option-p2')), findsOneWidget);
    expect(find.text('1 of 2 products'), findsOneWidget);
    await tester.tap(find.byKey(const Key('test-product-option-p2')));
    await tester.pumpAndSettle();
    expect(selected?.id, 'p2');
  });

  testWidgets('supports clearing an optional product filter', (tester) async {
    final product = _product('p1', 'Desk Lamp', 'LAMP-1');
    ProductDto? selected = product;
    final products = [product];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchableProductPicker(
            products: products,
            selectedProduct: selected,
            label: 'Product',
            testId: 'filter-product',
            allowClear: true,
            clearLabel: 'All products',
            onChanged: (value) => selected = value,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('filter-product')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-product-clear')));
    await tester.pumpAndSettle();

    expect(selected, isNull);
    expect(find.byKey(const Key('filter-product-clear')), findsNothing);
  });
}
