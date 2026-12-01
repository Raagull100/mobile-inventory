import 'package:flutter/material.dart';

/// A button for async actions. The owner controls [isLoading] and must set its
/// busy state synchronously before the first await to prevent duplicate taps.
class AppAsyncButton extends StatelessWidget {
  const AppAsyncButton({
    super.key,
    required this.onPressed,
    required this.isLoading,
    required this.child,
    this.variant = AppAsyncButtonVariant.filled,
  });

  final VoidCallback? onPressed;
  final bool isLoading;
  final Widget child;
  final AppAsyncButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final content = isLoading
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              key: const Key('async-button-loader'),
              strokeWidth: 2,
              color: variant == AppAsyncButtonVariant.filled
                  ? Theme.of(context).colorScheme.onPrimary
                  : null,
            ),
          )
        : child;

    return switch (variant) {
      AppAsyncButtonVariant.filled => FilledButton(
        onPressed: isLoading ? null : onPressed,
        child: content,
      ),
      AppAsyncButtonVariant.outlined => OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        child: content,
      ),
      AppAsyncButtonVariant.text => TextButton(
        onPressed: isLoading ? null : onPressed,
        child: content,
      ),
    };
  }
}

enum AppAsyncButtonVariant { filled, outlined, text }
