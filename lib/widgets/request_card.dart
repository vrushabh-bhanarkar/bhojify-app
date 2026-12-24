import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../models/waiter_request_model.dart';
import 'status_chip.dart';
import 'pulsing_badge.dart';

class RequestCard extends StatelessWidget {
  final WaiterRequestModel request;
  final VoidCallback onAttend;
  final VoidCallback onComplete;

  const RequestCard({
    super.key,
    required this.request,
    required this.onAttend,
    required this.onComplete,
  });

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bill':
        return Icons.receipt_long;
      case 'water':
        return Icons.water_drop;
      case 'cutlery':
        return Icons.restaurant;
      case 'clean':
        return Icons.cleaning_services;
      case 'urgent':
        return Icons.priority_high;
      case 'service':
      case 'call':
      default:
        return Icons.room_service;
    }
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'water':
        return const Color(0xFF0284C7);
      case 'bill':
        return const Color(0xFF16A34A);
      case 'cutlery':
        return const Color(0xFFD97706);
      case 'clean':
        return const Color(0xFF0D9488);
      case 'urgent':
        return const Color(0xFFE11D48);
      case 'service':
      case 'call':
      default:
        return const Color(0xFF7C3AED);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrgent = request.isPending;
    final isDark = context.isDarkMode;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isUrgent
              ? AppColors.statusCalling.withAlpha(isDark ? 160 : 200)
              : context.cardBorderColor,
          width: isUrgent ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Header: Table badge on left, Status chip on right
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: PulsingBadge(
                    isPulsing: isUrgent,
                    pulseColor: AppColors.statusCalling,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isUrgent
                            ? AppColors.statusCalling
                            : (isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isUrgent
                              ? AppColors.statusCalling
                              : (isDark ? AppColors.cardBorderDark : AppColors.cardBorderLight),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _getTypeIcon(request.type),
                            size: 15,
                            color: isUrgent ? Colors.white : (isDark ? AppColors.brandBase : AppColors.brandPrimary),
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              request.tableNumber,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isUrgent
                                    ? Colors.white
                                    : (isDark ? Colors.white : AppColors.textPrimaryLight),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(status: request.status),
              ],
            ),

            const SizedBox(height: 8),

            // Type Badge, Location & Time ago row
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: _getTypeColor(request.type).withAlpha(isDark ? 40 : 25),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _getTypeColor(request.type).withAlpha(isDark ? 80 : 50),
                    ),
                  ),
                  child: Text(
                    request.typeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _getTypeColor(request.type),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 13, color: context.textMutedColor),
                    const SizedBox(width: 3),
                    Text(
                      request.area,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                  decoration: BoxDecoration(
                    color: isUrgent
                        ? (isDark ? const Color(0xFF450A0A).withAlpha(190) : const Color(0xFFFEE2E2))
                        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isUrgent
                          ? (isDark ? const Color(0xFFF87171).withAlpha(200) : const Color(0xFFEF4444))
                          : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isUrgent ? Icons.alarm : Icons.schedule_rounded,
                        size: 11.5,
                        color: isUrgent
                            ? (isDark ? const Color(0xFFFECDD3) : const Color(0xFFB91C1C))
                            : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                      ),
                      const SizedBox(width: 3.5),
                      Text(
                        request.timeAgoDisplay,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: isUrgent
                              ? (isDark ? const Color(0xFFFECDD3) : const Color(0xFFB91C1C))
                              : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Note / Request Description
            if (request.note != null && request.note!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark.withAlpha(140) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.cardBorderColor.withAlpha(120)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 15,
                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        request.note!,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.textPrimaryColor,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Assigned Waiter indicator
            if (request.waiterName != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.person_pin, size: 14, color: context.textMutedColor),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Assigned: ${request.waiterName}',
                      style: TextStyle(fontSize: 12, color: context.textMutedColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),
            Divider(color: context.cardBorderColor, height: 1),
            const SizedBox(height: 10),

            // Responsive Action Buttons
            Wrap(
              alignment: WrapAlignment.end,
              runAlignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (request.isPending)
                  OutlinedButton.icon(
                    onPressed: onAttend,
                    icon: const Icon(Icons.front_hand, size: 14),
                    label: const Text('Attend'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? AppColors.statusAttended : const Color(0xFF2563EB),
                      side: BorderSide(
                        color: isDark ? AppColors.statusAttended : const Color(0xFF2563EB),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                if (!request.isCompleted)
                  ElevatedButton.icon(
                    onPressed: onComplete,
                    icon: const Icon(Icons.check_circle_outline, size: 14),
                    label: const Text('Mark Complete'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? AppColors.statusCompleted : const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.done_all,
                        size: 16,
                        color: isDark ? AppColors.statusCompleted : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Completed',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? AppColors.statusCompleted : const Color(0xFF059669),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
