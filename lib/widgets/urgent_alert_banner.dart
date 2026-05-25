import 'package:flutter/material.dart';

class UrgentAlertBanner extends StatelessWidget {
  final List<Map<String, dynamic>> alerts;
  final VoidCallback? onClose;

  const UrgentAlertBanner({
    super.key,
    required this.alerts,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) return const SizedBox.shrink();

    final alert = alerts.first;
    final severity = alert['severity']?.toString().toLowerCase() ?? 'medium';
    
    Color bgColor;
    Color iconColor;
    Color textColor;

    switch (severity) {
      case 'high':
        bgColor = const Color(0xFFFEF2F2);
        iconColor = const Color(0xFFEF4444);
        textColor = const Color(0xFF991B1B);
        break;
      case 'medium':
        bgColor = const Color(0xFFFFF7ED);
        iconColor = const Color(0xFFF97316);
        textColor = const Color(0xFF9A3412);
        break;
      default:
        bgColor = const Color(0xFFEFF6FF);
        iconColor = const Color(0xFF3B82F6);
        textColor = const Color(0xFF1E40AF);
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: iconColor.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: iconColor.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.warning_amber_rounded, color: iconColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert['title'] ?? 'Cảnh báo y tế',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  alert['content'] ?? '',
                  style: TextStyle(
                    fontSize: 13,
                    color: textColor.withValues(alpha: 0.8),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (onClose != null)
            IconButton(
              onPressed: onClose,
              icon: Icon(Icons.close_rounded, size: 20, color: textColor.withValues(alpha: 0.5)),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
        ],
      ),
    );
  }
}
