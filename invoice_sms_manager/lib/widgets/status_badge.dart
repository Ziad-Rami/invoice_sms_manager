import 'package:flutter/material.dart';

import '../models/invoice_log.dart';
import '../theme/app_theme.dart';

/// Small pill showing an [InvoiceStatus] with an icon + color, used on
/// both the Send Status screen and the History log so the visual language
/// for "sent / failed / pending" stays identical across the app.
class StatusBadge extends StatelessWidget {
  final InvoiceStatus status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (color, icon, label) = switch (status) {
      InvoiceStatus.sent => (AppTheme.success, Icons.check_circle, 'Sent'),
      InvoiceStatus.failed => (AppTheme.danger, Icons.cancel, 'Failed'),
      InvoiceStatus.pending => (AppTheme.warning, Icons.schedule, 'Pending'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
