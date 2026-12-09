import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared, accessible inline feedback. No modal loading route or fake progress.
class ReceiptFeedbackCard extends StatelessWidget {
  const ReceiptFeedbackCard.loading({
    super.key,
    required this.title,
    required this.message,
  }) : loading = true,
       detail = null,
       onRetry = null;
  const ReceiptFeedbackCard.error({
    super.key,
    required this.message,
    this.onRetry,
    this.detail,
    this.title = 'Unable to complete request',
  }) : loading = false;
  final String title;
  final String message;
  final String? detail;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loading)
              Center(child: CircularProgressIndicator(semanticsLabel: title))
            else
              const Align(
                alignment: Alignment.centerLeft,
                child: Icon(Icons.error_outline, color: AppTheme.error),
              ),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(
                color: loading ? AppTheme.textSecondary : AppTheme.error,
              ),
            ),
            if (detail != null) ...[const SizedBox(height: 8), Text(detail!)],
            if (onRetry != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry Scan'),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
