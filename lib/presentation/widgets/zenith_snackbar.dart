import 'package:flutter/material.dart';

enum SnackBarType { info, success, error }

void showZenithSnackBar(BuildContext context, String message, {SnackBarType type = SnackBarType.info}) {
  Color bgColor;
  Color iconColor;
  IconData icon;

  switch (type) {
    case SnackBarType.success:
      bgColor = const Color(0xFF20E0A0).withValues(alpha: 0.15);
      iconColor = const Color(0xFF20E0A0);
      icon = Icons.check_circle_outline;
      break;
    case SnackBarType.error:
      bgColor = const Color(0xFFFF6B6B).withValues(alpha: 0.15);
      iconColor = const Color(0xFFFF6B6B);
      icon = Icons.error_outline;
      break;
    case SnackBarType.info:
    default:
      bgColor = const Color(0xFF78DFFF).withValues(alpha: 0.15);
      iconColor = const Color(0xFF78DFFF);
      icon = Icons.info_outline;
      break;
  }

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFF0D1623),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: iconColor.withValues(alpha: 0.3), width: 1.5),
      ),
      duration: const Duration(seconds: 3),
    ),
  );
}
