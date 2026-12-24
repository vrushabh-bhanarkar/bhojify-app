import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';
import '../core/services/storage_service.dart';
import '../core/utils/date_time_utils.dart';
import '../models/order_model.dart';
import 'status_chip.dart';

class OrderCard extends StatelessWidget {
  final OrderModel order;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onReassignWaiter;
  final VoidCallback? onMarkPaymentCompleted;
  final bool isPaymentProcessing;
  final VoidCallback? onTap;

  const OrderCard({
    super.key,
    required this.order,
    this.onAccept,
    this.onDecline,
    this.onReassignWaiter,
    this.onMarkPaymentCompleted,
    this.isPaymentProcessing = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);
    final isUnaccepted = order.isPendingAcceptance;
    final isDark = context.isDarkMode;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: context.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isUnaccepted
              ? AppColors.statusPending
              : context.cardBorderColor,
          width: isUnaccepted ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Pending Acceptance Banner
              if (isUnaccepted) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.statusPending.withAlpha(isDark ? 30 : 20),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.statusPending.withAlpha(isDark ? 90 : 60)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.assignment_late, size: 16, color: AppColors.statusPending),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'New Order Assignment! Please Accept or Decline.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.statusPending,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Header: Table & Order details on left, Price & Status on right
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.brandPrimary.withAlpha(isDark ? 40 : 20),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.brandPrimary.withAlpha(isDark ? 80 : 40),
                                  ),
                                ),
                                child: Text(
                                  order.tableNumber,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                order.orderNumber,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimaryColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${order.guestCount} Guests • ${formatIndianTime(order.createdAt)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.textMutedColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        currencyFormat.format(order.totalAmount),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      StatusChip(status: order.orderStatus),
                    ],
                  ),
                ],
              ),

              // Items preview
              if (order.items.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surfaceDark.withAlpha(120) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.cardBorderColor.withAlpha(100)),
                  ),
                  child: Column(
                    children: order.items.take(3).map((item) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Text(
                              '${item.quantity}x',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textPrimaryColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              currencyFormat.format(item.subtotal),
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (order.items.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      '+ ${order.items.length - 3} more items',
                      style: TextStyle(fontSize: 11, color: context.textMutedColor),
                    ),
                  ),
              ],

              // Order Notes
              if (order.notes != null && order.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.info_outline, size: 14, color: AppColors.statusPending),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.notes!,
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: context.textSecondaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 10),
              Divider(color: context.cardBorderColor, height: 1),
              const SizedBox(height: 8),

              // Bottom Actions: Waiter assignment info & Reassign button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.badge, size: 14, color: context.textMutedColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            order.waiterName != null ? 'Waiter: ${order.waiterName}' : 'Unassigned',
                            style: TextStyle(fontSize: 12, color: context.textMutedColor),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onReassignWaiter != null)
                    TextButton.icon(
                      onPressed: onReassignWaiter,
                      icon: Icon(order.waiterName != null ? Icons.swap_horiz : Icons.person_add_alt_1, size: 15),
                      label: Text(order.waiterName != null ? 'Reassign' : 'Assign'),
                      style: TextButton.styleFrom(
                        foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),

              // Unaccepted Orders: Full-width Accept / Decline thumb-friendly buttons
              if (isUnaccepted) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: onDecline,
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: Color(0xFFF59E0B),
                          ),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Decline',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF59E0B),
                            backgroundColor: const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 25),
                            side: const BorderSide(
                              color: Color(0xFFF59E0B),
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: onAccept,
                          icon: const Icon(Icons.check_circle_outline, size: 17),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Accept', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            elevation: 1,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (!isUnaccepted && order.isServed && !order.isPaid && onMarkPaymentCompleted != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton.icon(
                    onPressed: isPaymentProcessing ? null : onMarkPaymentCompleted,
                    icon: isPaymentProcessing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.verified_outlined, size: 17),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isPaymentProcessing ? 'Processing...' : 'Mark Payment as Completed',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
