import 'package:flutter/material.dart';
import '../theme/wolt_colors.dart';

void showWoltToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  Color iconColor = const Color(0xFF12B76A),
  Duration duration = const Duration(milliseconds: 1700),
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 600;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: isWide ? 380 : null,
        margin: isWide
            ? null
            : EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16 + MediaQuery.viewPaddingOf(context).bottom,
              ),
        duration: duration,
        backgroundColor: WoltColors.textMain,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Row(
          children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: WoltColors.primary,
                onPressed: onAction,
              )
            : null,
      ),
    );
}

void showWoltErrorToast(BuildContext context, Object error) {
  final cleanMsg = error.toString().replaceFirst('Exception: ', '').trim();
  showWoltToast(
    context,
    cleanMsg.isEmpty ? 'Произошла ошибка' : cleanMsg,
    icon: Icons.error_outline_rounded,
    iconColor: WoltColors.statusOffText,
    duration: const Duration(milliseconds: 2400),
  );
}
