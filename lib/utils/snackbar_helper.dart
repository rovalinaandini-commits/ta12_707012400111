
import 'package:flutter/material.dart';

class SnackbarHelper {
  static void _show(
    BuildContext context, {
    required String message,
    required Color backgroundColor,
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = ScaffoldMessenger.of(context);

    messenger.clearSnackBars();

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor,
        duration: duration,
        action: action,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  static void showSuccess(
    BuildContext context,
    String message,
  ) {
    _show(
      context,
      message: message,
      backgroundColor: const Color(0xFF087F5B),
    );
  }

  static void showInfo(
    BuildContext context,
    String message,
  ) {
    _show(
      context,
      message: message,
      backgroundColor: const Color(0xFF334155),
    );
  }

  static void showError(
    BuildContext context,
    String message,
  ) {
    _show(
      context,
      message: message,
      backgroundColor: const Color(0xFFB91C1C),
    );
  }

  static void showUndo(
    BuildContext context, {
    required String message,
    required VoidCallback onUndo,
  }) {
    _show(
      context,
      message: message,
      backgroundColor: const Color(0xFF1E293B),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'UNDO',
        textColor: const Color(0xFF5EEAD4),
        onPressed: onUndo,
      ),
    );
  }
}
