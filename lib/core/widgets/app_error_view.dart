import 'package:flutter/material.dart';

import 'app_async_button.dart';
import 'app_feedback.dart';

class AppErrorView extends StatefulWidget {
  const AppErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.onSignOut,
    this.title = 'Something went wrong',
  });

  final String message;
  final Future<void> Function() onRetry;
  final Future<void> Function()? onSignOut;
  final String title;

  @override
  State<AppErrorView> createState() => _AppErrorViewState();
}

class _AppErrorViewState extends State<AppErrorView> {
  bool _retrying = false;
  bool _signingOut = false;

  Future<void> _runAction({
    required Future<void> Function() action,
    required void Function(bool) setBusy,
    required String errorMessage,
  }) async {
    setBusy(true);
    try {
      await action();
    } catch (_) {
      if (mounted) AppFeedback.error(context, errorMessage);
    } finally {
      if (mounted) setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 16),
                Text(
                  widget.title,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(widget.message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                AppAsyncButton(
                  isLoading: _retrying,
                  onPressed: (_retrying || _signingOut)
                      ? null
                      : () => _runAction(
                          action: widget.onRetry,
                          setBusy: (value) => setState(() => _retrying = value),
                          errorMessage: 'Could not retry. Please try again.',
                        ),
                  child: const Text('Retry'),
                ),
                if (widget.onSignOut case final action?)
                  AppAsyncButton(
                    variant: AppAsyncButtonVariant.text,
                    isLoading: _signingOut,
                    onPressed: (_retrying || _signingOut)
                        ? null
                        : () => _runAction(
                            action: action,
                            setBusy: (value) =>
                                setState(() => _signingOut = value),
                            errorMessage:
                                'Could not sign out. Please try again.',
                          ),
                    child: const Text('Sign out'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
