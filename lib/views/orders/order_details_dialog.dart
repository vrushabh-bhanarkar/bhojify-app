import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../models/order_model.dart';
import '../../providers/live_operations_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/tables_provider.dart';
import '../../widgets/status_chip.dart';
import 'bill_screen.dart';

class OrderDetailsDialog extends StatelessWidget {
  final OrderModel order;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onReassign;
  final VoidCallback? onClaim;

  const OrderDetailsDialog({
    super.key,
    required this.order,
    this.onAccept,
    this.onDecline,
    this.onReassign,
    this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);
    final isDark = context.isDarkMode;

    return Dialog(
      backgroundColor: context.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: context.cardBorderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.orderNumber,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${order.tableId > 0 ? 'Table ${order.tableNumber}' : order.tableNumber} • ${order.guestCount} Guests • ${formatIndianTime(order.createdAt)}',
                          style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: order.orderStatus),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.cardBorderColor),
                    ),
                    child: Text(
                      'Waiter: ${order.waiterResponse.toUpperCase()}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(color: context.cardBorderColor),
              const SizedBox(height: 12),

              // Items
              Text(
                'Order Items',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor,
                ),
              ),
              const SizedBox(height: 8),

              ...order.items.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.brandPrimary.withAlpha(isDark ? 40 : 20),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${item.quantity}x',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            if (item.notes != null && item.notes!.isNotEmpty)
                              Text(
                                'Note: ${item.notes}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.statusPending,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        currencyFormat.format(item.subtotal),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 14),
              Divider(color: context.cardBorderColor),
              const SizedBox(height: 12),

              // Total
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Total Amount',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    currencyFormat.format(order.totalAmount),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    ),
                  ),
                ],
              ),

              if (order.notes != null && order.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: context.cardBorderColor),
                  ),
                  child: Text(
                    'Kitchen Notes: ${order.notes}',
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Actions
              if (order.waiterId != null && order.isPendingAcceptance) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          if (onDecline != null) onDecline!();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.statusDeclined,
                          side: const BorderSide(color: AppColors.statusDeclined),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Decline', style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          if (onAccept != null) onAccept!();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? AppColors.statusCompleted : const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Accept Assignment', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      if (order.isReadyToServe) ...[
                        ElevatedButton.icon(
                          onPressed: () async {
                            final tablesProv = context.read<TablesProvider>();
                            Navigator.pop(context);
                            final ok = await tablesProv.markOrderServed(
                              order.id,
                              tableId: order.tableId > 0 ? order.tableId : null,
                            );
                            if (context.mounted && ok) {
                              try {
                                context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
                              } catch (_) {}
                              try {
                                context.read<OrdersProvider>().fetchOrders(isSilent: true);
                              } catch (_) {}
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('✅ ${order.orderNumber} marked as served!'),
                                  backgroundColor: const Color(0xFF059669),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: const Text('Mark Food as Served'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0D9488),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (order.isServed) ...[
                        ElevatedButton.icon(
                          onPressed: () async {
                            final tablesProv = context.read<TablesProvider>();
                            final targetTable = tablesProv.tables
                                .cast<dynamic>()
                                .firstWhere((t) => t?.id == order.tableId, orElse: () => null);
                            Navigator.pop(context);
                            bool ok = false;
                            if (targetTable != null) {
                              ok = await tablesProv.completeTableOrder(
                                targetTable,
                                specificOrderId: order.id,
                              );
                            } else {
                              ok = await tablesProv.markPaymentCompleted(order.id);
                            }
                            if (context.mounted && ok) {
                              try {
                                context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
                              } catch (_) {}
                              try {
                                context.read<OrdersProvider>().fetchOrders(isSilent: true);
                              } catch (_) {}
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('✅ ${order.orderNumber} completed! Table is now Available.'),
                                  backgroundColor: const Color(0xFF059669),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.task_alt, size: 16),
                          label: const Text('Complete Table Order'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (order.waiterId == null && (onClaim != null || onReassign != null)) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            if (onClaim != null) {
                              onClaim!();
                            } else if (onReassign != null) {
                              onReassign!();
                            }
                          },
                          icon: const Icon(Icons.person_add_alt_1, size: 16),
                          label: const Text('Claim Order (Assign to Me)'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            side: BorderSide(color: context.cardBorderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (!order.isPaid && order.orderStatus.toLowerCase() != 'cancelled') ...[
                        ElevatedButton.icon(
                          onPressed: () async {
                            final tablesProv = context.read<TablesProvider>();
                            OrdersProvider? ordersProv;
                            LiveOperationsProvider? liveOpsProv;
                            try {
                              ordersProv = context.read<OrdersProvider>();
                            } catch (_) {}
                            try {
                              liveOpsProv = context.read<LiveOperationsProvider>();
                            } catch (_) {}
                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.pop(context);
                            final ok = await tablesProv.markPaymentCompleted(order.id);
                            if (ok) {
                              try {
                                liveOpsProv?.fetchSummary(isSilent: true);
                              } catch (_) {}
                              try {
                                ordersProv?.fetchOrders(isSilent: true);
                              } catch (_) {}
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('✅ Payment marked as completed for ${order.orderNumber}!'),
                                  backgroundColor: const Color(0xFF059669),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.verified_outlined, size: 16),
                          label: const Text('Mark Payment as Completed'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => BillScreen(orderId: order.id)),
                          );
                        },
                        icon: const Icon(Icons.receipt_long, size: 16),
                        label: const Text('Settle Bill / View Bill'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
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
