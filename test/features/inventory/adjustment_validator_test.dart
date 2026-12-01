import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/features/inventory/models/adjustment_validator.dart';
import 'package:mobile_inventory/features/inventory/models/inventory_models.dart';

void main() {
  group('AdjustmentValidator', () {
    test('requires product, positive integer quantity, and reason', () {
      expect(AdjustmentValidator.productId(null), isNotNull);
      expect(AdjustmentValidator.quantity(''), isNotNull);
      expect(AdjustmentValidator.quantity('0'), isNotNull);
      expect(AdjustmentValidator.quantity('-1'), isNotNull);
      expect(AdjustmentValidator.quantity('1.5'), isNotNull);
      expect(AdjustmentValidator.reason('  '), isNotNull);
      expect(
        AdjustmentValidator.form(
          productId: null,
          type: null,
          quantity: '',
          reason: '',
        ),
        isNotNull,
      );
    });

    test('accepts bounds matching the backend schema', () {
      expect(AdjustmentValidator.quantity('1'), isNull);
      expect(AdjustmentValidator.quantity('2147483647'), isNull);
      expect(AdjustmentValidator.quantity('2147483648'), isNotNull);
      expect(AdjustmentValidator.reason('a' * 500), isNull);
      expect(AdjustmentValidator.reason('a' * 501), isNotNull);
      expect(
        AdjustmentValidator.form(
          productId: 'p1',
          type: AdjustmentType.inStock,
          quantity: '1',
          reason: 'Restock',
        ),
        isNull,
      );
    });
  });
}
