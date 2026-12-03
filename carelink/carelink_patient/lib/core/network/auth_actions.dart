import 'package:flutter/material.dart';

import 'auth_session.dart';
import 'medication_api_client.dart';

Future<void> signOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text(
        'You can sign in again with your account credentials.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ApiClient()
        .postJson('/api/auth/logout/', {})
        .timeout(const Duration(seconds: 5));
  } catch (_) {
    /* The local session is still cleared; an unreachable server cannot revoke it immediately. */
  }
  try {
    await AuthSession.clear();
  } catch (_) {
    /* Server revocation still invalidates the stored token. */
  }
}
