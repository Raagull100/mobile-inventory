import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/utils/debouncer.dart';

void main() {
  test('runs only the latest action after the debounce interval', () async {
    final debouncer = Debouncer(delay: const Duration(milliseconds: 20));
    final values = <int>[];

    debouncer.run(() => values.add(1));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    debouncer.run(() => values.add(2));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(values, [2]);
    debouncer.cancel();
  });

  test('cancel prevents a pending action', () async {
    final debouncer = Debouncer(delay: const Duration(milliseconds: 20));
    var called = false;

    debouncer.run(() => called = true);
    debouncer.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(called, isFalse);
  });
}
