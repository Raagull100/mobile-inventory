import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/features/sales/models/sale_cart_validator.dart';
import 'package:mobile_inventory/features/sales/models/sales_models.dart';

import 'sales_test_data.dart';

void main() {
  group('SaleCartValidator', () {
    test('requires at least one item and a selected product', () {
      expect(SaleCartValidator.validate(const []), 'Add at least one product.');
      expect(
        SaleCartValidator.validate([
          const SaleCartLine(id: 1, product: null, quantityText: '1'),
        ]),
        contains('Choose a product'),
      );
    });

    test('rejects unavailable, duplicate, and invalid quantity lines', () {
      final product = saleTestProduct();
      expect(
        SaleCartValidator.validate([
          SaleCartLine(
            id: 1,
            product: product,
            quantityText: '1',
            isAvailable: false,
          ),
        ]),
        contains('no longer active'),
      );
      expect(
        SaleCartValidator.validate([
          SaleCartLine(id: 1, product: product, quantityText: '1'),
          SaleCartLine(id: 2, product: product, quantityText: '2'),
        ]),
        contains('only appear once'),
      );
      for (final quantity in ['', '0', '-1', '1.5', '2147483648']) {
        expect(
          SaleCartValidator.validate([
            SaleCartLine(id: 1, product: product, quantityText: quantity),
          ]),
          isNotNull,
          reason: 'quantity=$quantity',
        );
      }
    });

    test('estimates exactly in cents and serializes only API fields', () {
      final lines = [
        SaleCartLine(id: 1, product: saleTestProduct(), quantityText: '3'),
        SaleCartLine(
          id: 2,
          product: saleTestProduct(id: 'p2', sellingPrice: '0.10'),
          quantityText: '2',
        ),
      ];
      expect(SaleCartValidator.estimateTotalCents(lines), BigInt.from(3725));
      expect(
        SaleCartValidator.toRequestItems(lines)!
            .map(
              (item) => {
                'productId': item.productId,
                'quantity': item.quantity,
              },
            )
            .toList(),
        [
          {'productId': 'p1', 'quantity': 3},
          {'productId': 'p2', 'quantity': 2},
        ],
      );
      expect(
        const CreateSaleRequest(
          items: [CreateSaleItem(productId: 'p1', quantity: 2)],
        ).toJson(),
        {
          'items': [
            {'productId': 'p1', 'quantity': 2},
          ],
        },
      );
    });

    test('accepts a zero-price product and estimates a zero total', () {
      final line = SaleCartLine(
        id: 1,
        product: saleTestProduct(sellingPrice: '0.00'),
        quantityText: '4',
      );

      expect(SaleCartValidator.validate([line]), isNull);
      expect(SaleCartValidator.estimateTotalCents([line]), BigInt.zero);
      expect(salePriceCents('0'), BigInt.zero);
      expect(salePriceCents('0.00'), BigInt.zero);
    });
  });
}
