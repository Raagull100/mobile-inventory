import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_inventory/core/widgets/app_feedback.dart';

void main() {
  testWidgets('snackbar message uses its foreground color', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AppFeedback.success(context, 'Saved'),
              child: const Text('Show snackbar'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show snackbar'));
    await tester.pump();

    final message = tester.widget<Text>(find.text('Saved'));
    expect(message.style?.color, Colors.white);
  });
}
