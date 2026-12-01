import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/widgets/app_error_view.dart';

void main() {
  testWidgets('shows feedback instead of leaking a sign-out failure', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppErrorView(
          message: 'Session could not be checked.',
          onRetry: () async {},
          onSignOut: () async => throw StateError('Storage unavailable'),
        ),
      ),
    );

    await tester.tap(find.text('Sign out'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Could not sign out. Please try again.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
