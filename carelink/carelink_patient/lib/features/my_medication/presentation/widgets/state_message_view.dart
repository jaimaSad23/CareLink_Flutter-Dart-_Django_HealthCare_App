// ==================================================
// WIDGET: StateMessageView
// PURPOSE: One reusable view for the three non-content states of a page:
//          loading (spinner), empty (icon + text), error (text + Retry button).
// ==================================================

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class StateMessageView extends StatelessWidget {
  final IconData? icon;
  final String message;
  final bool isLoading;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StateMessageView.loading({super.key, this.message = 'Loading...'})
    : isLoading = true,
      icon = null,
      actionLabel = null,
      onAction = null;

  const StateMessageView.empty({
    super.key,
    required this.message,
    this.icon = Icons.medication_outlined,
    this.actionLabel,
    this.onAction,
  }) : isLoading = false;

  const StateMessageView.error({
    super.key,
    required this.message,
    required VoidCallback onRetry,
  }) : isLoading = false,
       icon = Icons.cloud_off_outlined,
       actionLabel = 'Retry',
       onAction = onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              const CircularProgressIndicator()
            else
              Icon(icon, size: 56, color: muted),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 15),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
