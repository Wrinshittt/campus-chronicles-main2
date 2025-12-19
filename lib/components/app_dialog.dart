import 'package:flutter/material.dart';

/// A reusable app dialog to replace SnackBars for important messages.
Future<void> showAppDialog(
  BuildContext context, {
  required String title,
  required String message,
  String primaryButtonText = 'OK',
  VoidCallback? onPrimaryPressed,
  String? secondaryButtonText,
  VoidCallback? onSecondaryPressed,
  bool barrierDismissible = false,
}) {
  return showDialog(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          if (secondaryButtonText != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // close dialog
                if (onSecondaryPressed != null) {
                  onSecondaryPressed();
                }
              },
              child: Text(
                secondaryButtonText,
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // close dialog
              if (onPrimaryPressed != null) {
                onPrimaryPressed();
              }
            },
            child: Text(
              primaryButtonText,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      );
    },
  );
}
