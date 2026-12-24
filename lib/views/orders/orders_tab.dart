import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/live_operations_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/tables_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/order_card.dart';
import 'order_details_dialog.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  final Set<int> _processingPaymentOrderIds = {};

  void _claimOrder(BuildContext context, OrderModel order) async {
    final myWaiterId = StorageService.instance.waiterUser?.id ?? context.read<AuthProvider>().currentWaiter?.id;
    if (myWaiterId == null) return;
    final provider = context.read<OrdersProvider>();
    final success = await provider.updateOrderWaiter(order.id, myWaiterId);
    if (context.mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Order #${order.orderNumber} claimed!'),
          backgroundColor: const Color(0xFF059669),
        ),
      );
    }
  }

  Future<void> _markOrderPaymentCompleted(BuildContext context, OrderModel order) async {
    if (_processingPaymentOrderIds.contains(order.id)) return;
    setState(() => _processingPaymentOrderIds.add(order.id));
    final tablesProv = context.read<TablesProvider>();
    final ordersProv = context.read<OrdersProvider>();

    try {
      final ok = await tablesProv.markPaymentCompleted(order.id);
      if (!context.mounted) return;
      if (ok) {
        ordersProv.optimisticUpdateOrderStatus(
          order.id,
          orderStatus: 'completed',
          paymentStatus: 'paid',
        );
        ordersProv.fetchOrders(isSilent: true);
        try {
          context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
        } catch (_) {}
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Payment marked as completed for ${order.orderNumber}!'),
            backgroundColor: const Color(0xFF059669),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tablesProv.lastErrorMessage ?? 'Failed to mark payment as completed.'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingPaymentOrderIds.remove(order.id));
      }
    }
  }

  void _showOrderDetails(BuildContext context, OrderModel order) {
    final provider = context.read<OrdersProvider>();
    showDialog(
      context: context,
      builder: (_) => OrderDetailsDialog(
        order: order,
        onAccept: () => provider.acceptOrder(order.uuid),
        onDecline: () => provider.declineOrder(order.uuid),
        onClaim: order.waiterId == null ? () => _claimOrder(context, order) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<OrdersProvider>(
      builder: (context, provider, child) {
        final isDark = context.isDarkMode;
        final orders = provider.filteredOrders;
        final unaccepted = provider.unacceptedAssignedCount;
        final readyCount = provider.readyToServeCount;

        return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: Column(
            children: [
              // Filter Tabs Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _OrderFilterChip(
                        label: 'Assigned To Me',
                        isSelected: provider.tabFilter == OrderTabFilter.assignedToMe,
                        onTap: () => provider.setTabFilter(OrderTabFilter.assignedToMe),
                      ),
                      const SizedBox(width: 8),
                      _OrderFilterChip(
                        label: 'Needs Acceptance',
                        count: unaccepted,
                        badgeColor: AppColors.statusPending,
                        isSelected: provider.tabFilter == OrderTabFilter.pendingAcceptance,
                        onTap: () => provider.setTabFilter(OrderTabFilter.pendingAcceptance),
                      ),
                      const SizedBox(width: 8),
                      _OrderFilterChip(
                        label: 'Ready To Serve',
                        count: readyCount,
                        badgeColor: const Color(0xFF0D9488),
                        isSelected: provider.tabFilter == OrderTabFilter.readyToServe,
                        onTap: () => provider.setTabFilter(OrderTabFilter.readyToServe),
                      ),
                      const SizedBox(width: 8),
                      _OrderFilterChip(
                        label: 'All Active',
                        isSelected: provider.tabFilter == OrderTabFilter.allActive,
                        onTap: () => provider.setTabFilter(OrderTabFilter.allActive),
                      ),
                      const SizedBox(width: 8),
                      _OrderFilterChip(
                        label: 'History',
                        isSelected: provider.tabFilter == OrderTabFilter.history,
                        onTap: () => provider.setTabFilter(OrderTabFilter.history),
                      ),
                    ],
                  ),
                ),
              ),

              // Orders List
              Expanded(
                child: RefreshIndicator(
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  onRefresh: () => provider.fetchOrders(isSilent: false),
                  child: provider.isLoading && orders.isEmpty
                      ? Center(child: CircularProgressIndicator(color: isDark ? AppColors.brandBase : AppColors.brandPrimary))
                      : orders.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.receipt_long,
                              title: 'No Orders Found',
                              description: 'No dining orders match your selected filter.',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: orders.length,
                              itemBuilder: (context, index) {
                                final ord = orders[index];
                                return OrderCard(
                                  order: ord,
                                  onTap: () => _showOrderDetails(context, ord),
                                  onAccept: () => provider.acceptOrder(ord.uuid),
                                  onDecline: () => provider.declineOrder(ord.uuid),
                                  onReassignWaiter: ord.waiterId == null ? () => _claimOrder(context, ord) : null,
                                  onMarkPaymentCompleted: (ord.isServed && !ord.isPaid)
                                      ? () => _markOrderPaymentCompleted(context, ord)
                                      : null,
                                  isPaymentProcessing: _processingPaymentOrderIds.contains(ord.id),
                                );
                              },
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OrderFilterChip extends StatelessWidget {
  final String label;
  final int? count;
  final bool isSelected;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _OrderFilterChip({
    required this.label,
    this.count,
    required this.isSelected,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final activeBg = isSelected
        ? (badgeColor ?? (isDark ? AppColors.brandBase : AppColors.brandPrimary))
        : context.cardColor;
    final activeFg = isSelected
        ? ((activeBg == AppColors.brandBase) ? const Color(0xFF1E1B4B) : Colors.white)
        : context.textPrimaryColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: activeBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeBg : context.cardBorderColor,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeBg.withAlpha(isDark ? 70 : 45),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: activeFg,
              ),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (activeBg == AppColors.brandBase ? const Color(0xFF1E1B4B).withAlpha(40) : Colors.black38)
                      : (badgeColor ?? (isDark ? AppColors.brandBase : AppColors.brandPrimary)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isSelected && activeBg == AppColors.brandBase ? const Color(0xFF1E1B4B) : Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
