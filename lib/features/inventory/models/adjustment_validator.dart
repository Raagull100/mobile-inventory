import 'inventory_models.dart';

const maxAdjustmentQuantity = 2147483647;
const maxAdjustmentReasonLength = 500;

class AdjustmentValidator {
  const AdjustmentValidator._();

  static String? productId(String? value) =>
      value == null || value.isEmpty ? 'Choose a product.' : null;

  static String? quantity(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Enter a quantity.';
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'Quantity must be a whole number.';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 1) return 'Quantity must be at least 1.';
    if (parsed > maxAdjustmentQuantity) {
      return 'Quantity cannot exceed $maxAdjustmentQuantity.';
    }
    return null;
  }

  static String? reason(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Enter a reason.';
    if (trimmed.length > maxAdjustmentReasonLength) {
      return 'Reason cannot exceed $maxAdjustmentReasonLength characters.';
    }
    return null;
  }

  static String? form({
    required String? productId,
    required AdjustmentType? type,
    required String quantity,
    required String reason,
  }) =>
      AdjustmentValidator.productId(productId) ??
      (type == null ? 'Choose IN or OUT.' : null) ??
      AdjustmentValidator.quantity(quantity) ??
      AdjustmentValidator.reason(reason);
}
