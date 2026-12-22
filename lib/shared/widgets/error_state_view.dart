import 'package:flutter/material.dart';

import 'premium_feedback_and_tiles.dart';

class ErrorStateView extends StatelessWidget {
  const ErrorStateView({
    super.key,
    this.title = 'Unable to Load',
    required this.message,
    this.onRetry,
    this.retryLabel = 'Retry',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return ErrorState(
      title: title,
      message: message,
      onRetry: onRetry,
      retryLabel: retryLabel,
    );
  }
}
