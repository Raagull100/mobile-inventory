import 'package:flutter/material.dart';

enum AppFeedbackKind { success, error, info }

class AppFeedback {
  const AppFeedback._();

  static void success(BuildContext context, String message) =>
      _show(context, message, AppFeedbackKind.success);

  static void error(BuildContext context, String message) =>
      _show(context, message, AppFeedbackKind.error);

  static void info(BuildContext context, String message) =>
      _show(context, message, AppFeedbackKind.info);

  static void _show(
    BuildContext context,
    String message,
    AppFeedbackKind kind,
  ) {
    if (!context.mounted) return;
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground, icon) = switch (kind) {
      AppFeedbackKind.success => (
        const Color(0xFF176B4D),
        Colors.white,
        Icons.check_circle_outline,
      ),
      AppFeedbackKind.error => (
        scheme.error,
        scheme.onError,
        Icons.error_outline,
      ),
      AppFeedbackKind.info => (
        scheme.inverseSurface,
        scheme.onInverseSurface,
        Icons.info_outline,
      ),
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: foreground),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: TextStyle(color: foreground)),
              ),
            ],
          ),
          backgroundColor: background,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}
