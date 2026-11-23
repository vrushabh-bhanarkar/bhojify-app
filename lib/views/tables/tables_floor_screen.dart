import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/table_model.dart';
import '../../models/order_model.dart';
import '../../core/services/storage_service.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/tables_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../providers/live_operations_provider.dart';
import '../../widgets/pulsing_badge.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/confirm_kot_sheet.dart';
import '../orders/bill_screen.dart';

class TablesFloorScreen extends StatelessWidget {
  final Function(int tabIndex)? onNavigateTab;

  const TablesFloorScreen({super.key, this.onNavigateTab});

  void _startOrderForTable(BuildContext context, DiningTableModel table, {int? specificOrderId}) {
    if (table.isLocked && !table.isLockedByMe) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.lock_outline, color: AppColors.statusPending),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Table ${table.tableCode} is Locked',
                  style: TextStyle(color: context.textPrimaryColor, fontSize: 18),
                ),
              ),
            ],
          ),
          content: Text(
            'This table is currently locked${table.lockedBy != null ? ' by ${table.lockedBy}' : ''} to prevent POS concurrency conflicts. Do you want to force unlock it?',
            style: TextStyle(color: context.textSecondaryColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: context.textSecondaryColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.isDarkMode ? AppColors.brandBase : AppColors.brandPrimary,
                foregroundColor: context.isDarkMode ? const Color(0xFF1E1B4B) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await context.read<TablesProvider>().forceUnlockTable(table.id);
                if (context.mounted) {
                  final target = specificOrderId != null ? table.copyWith(activeOrderId: specificOrderId) : table;
                  context.read<PosMenuProvider>().setSelectedTable(target);
                  if (onNavigateTab != null) onNavigateTab!(2);
                }
              },
              child: const Text('Force Unlock & Order'),
            ),
          ],
        ),
      );
      return;
    }

    final target = specificOrderId != null ? table.copyWith(activeOrderId: specificOrderId) : table;
    context.read<PosMenuProvider>().setSelectedTable(target);
    if (onNavigateTab != null) {
      onNavigateTab!(2); // Switch to POS Order Taking tab
    }
  }

  void _showTableOrdersSheet(BuildContext context, DiningTableModel table) async {
    final provider = context.read<TablesProvider>();
    final isDark = context.isDarkMode;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return FutureBuilder<List<OrderModel>>(
          future: provider.getTableOrders(table.id),
          builder: (context, snapshot) {
            final allOrders = snapshot.data ?? [];
            final myWaiterId = StorageService.instance.waiterUser?.id;
            final orders = myWaiterId == null
                ? allOrders
                : allOrders.where((o) => o.waiterId == null || o.waiterId == myWaiterId).toList();
            final loading = snapshot.connectionState == ConnectionState.waiting;

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.9,
              minChildSize: 0.4,
              builder: (context, scrollController) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      // Handle bar
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: context.cardBorderColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Header
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _getStatusBgColor(table.availableStatus, isDark),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _getStatusBorderColor(table.availableStatus, isDark)),
                            ),
                            child: Text(
                              table.tableCode,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: _getStatusTextColor(table.availableStatus, isDark),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${table.area} • ${table.capacity} Seats',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  table.waiterName != null ? 'Assigned: ${table.waiterName}' : 'No waiter assigned',
                                  style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Active Waiter Call Alert if calling
                      if (table.isCalling) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.statusCalling.withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.statusCalling.withAlpha(160)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: AppColors.statusCalling.withAlpha(isDark ? 60 : 40),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.notifications_active, color: AppColors.statusCalling, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Customer Calling (${table.activeWaiterRequestsCount})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.statusCalling,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Guest requested assistance at this table',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () async {
                                  final reqProv = context.read<WaiterRequestsProvider>();
                                  final tblProv = context.read<TablesProvider>();
                                  if (table.activeWaiterRequestId != null) {
                                    await reqProv.markAttended(table.activeWaiterRequestId!);
                                  }
                                  await tblProv.fetchTables();
                                  if (context.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('✅ Table request marked as attended'),
                                        backgroundColor: Color(0xFF059669),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.statusCalling,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Attend', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Food Ready to Serve Alert Banner in Sheet
                      if (table.hasReadyFood) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF0D9488).withAlpha(160)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0D9488).withAlpha(isDark ? 60 : 40),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.room_service, color: Color(0xFF0D9488), size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Food Ready to Serve (${table.readyRoundsCount} round${table.readyRoundsCount > 1 ? 's' : ''})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D9488),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Prepared by kitchen • Deliver to guest table',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final orderId = table.activeOrderId ?? table.id;
                                  final ok = await context.read<TablesProvider>().markOrderServed(orderId);
                                  if (context.mounted) {
                                    try {
                                      context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
                                    } catch (_) {}
                                    Navigator.pop(ctx);
                                    if (ok) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('✅ Table ${table.tableCode} marked as served!'),
                                          backgroundColor: const Color(0xFF059669),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  }
                                },
                                icon: const Icon(Icons.check_circle_outline, size: 14),
                                label: const Text('Mark Served', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // New Guest Order Round Alert Banner in Sheet
                      if (table.hasNewOrder) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF59E0B).withAlpha(160)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withAlpha(isDark ? 60 : 40),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.flash_on, color: Color(0xFFF59E0B), size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'New Order Round (${table.pendingConfirmationsCount})',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFF59E0B),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Requires waiter confirmation to send to kitchen',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    builder: (_) => ConfirmKotSheet(specificTableId: table.id),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF59E0B),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Review', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Bill Requested Alert Banner in Sheet
                      if (table.hasBillRequested) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAB308).withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEAB308).withAlpha(160)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAB308).withAlpha(isDark ? 60 : 40),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.receipt_long, color: Color(0xFFEAB308), size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Bill Requested by Guest',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFEAB308),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Guest requested checkout settlement',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id)),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEAB308),
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Settle', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Quick Action Button (Full width)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _startOrderForTable(context, table);
                          },
                          icon: const Icon(Icons.add_shopping_cart, size: 18),
                          label: Text(table.isOccupied ? '+ Add KOT' : 'Start Order'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Section Title
                      Text(
                        'RUNNING ORDERS (${orders.length})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: context.textSecondaryColor,
                        ),
                      ),
                      const SizedBox(height: 10),

                      if (loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24.0),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (orders.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.cardBorderColor),
                          ),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 36, color: context.textMutedColor),
                                const SizedBox(height: 8),
                                Text(
                                  'No active orders for this table',
                                  style: TextStyle(color: context.textSecondaryColor, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...orders.map((ord) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: context.cardBorderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      ord.orderNumber,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                    StatusChip(status: ord.orderStatus),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Total: ${StorageService.instance.currencySymbol}${ord.totalAmount.toStringAsFixed(2)} • ${ord.items.length} items',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                  ),
                                ),
                                const Divider(height: 16),
                                ...ord.items.map((it) => Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 2),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${it.quantity}x ${it.name}',
                                              style: TextStyle(fontSize: 13, color: context.textPrimaryColor),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text('${StorageService.instance.currencySymbol}${it.subtotal.toStringAsFixed(2)}',
                                              style: TextStyle(fontSize: 13, color: context.textSecondaryColor)),
                                        ],
                                      ),
                                    )),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    if (ord.isWaitingConfirmation)
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.pop(ctx);
                                          showModalBottomSheet(
                                            context: context,
                                            isScrollControlled: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (_) => ConfirmKotSheet(specificTableId: table.id),
                                          );
                                        },
                                        icon: const Icon(Icons.flash_on, size: 14),
                                        label: const Text('Review Round', style: TextStyle(fontSize: 12)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFFF59E0B),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    if (ord.isReadyToServe)
                                      ElevatedButton.icon(
                                        onPressed: () async {
                                          Navigator.pop(ctx);
                                          final ok = await provider.markOrderServed(ord.id);
                                          if (context.mounted && ok) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('✅ Order #${ord.orderNumber} marked as served!'),
                                                backgroundColor: const Color(0xFF059669),
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.check_circle_outline, size: 14),
                                        label: const Text('Mark Served', style: TextStyle(fontSize: 12)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF0D9488),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => BillScreen(orderId: ord.id)),
                                        );
                                      },
                                      icon: const Icon(Icons.receipt_long, size: 14),
                                      label: const Text('Settle Bill', style: TextStyle(fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        side: BorderSide(color: context.cardBorderColor),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        _startOrderForTable(context, table, specificOrderId: ord.id);
                                      },
                                      icon: const Icon(Icons.add, size: 14),
                                      label: const Text('+KOT', style: TextStyle(fontSize: 12)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2563EB),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  static Color _getStatusBgColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF064E3B).withAlpha(120) : const Color(0xFFDCFCE7);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF1E3A8A).withAlpha(120) : const Color(0xFFDBEAFE);
      case 'reserved':
        return isDark ? const Color(0xFF7F1D1D).withAlpha(120) : const Color(0xFFFEE2E2);
      case 'calling':
        return isDark ? const Color(0xFF7F1D1D).withAlpha(140) : const Color(0xFFFEE2E2);
      default:
        return isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5);
    }
  }

  static Color _getStatusBorderColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF059669) : const Color(0xFF86EFAC);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF3B82F6) : const Color(0xFF93C5FD);
      case 'reserved':
        return isDark ? const Color(0xFFEF4444) : const Color(0xFFFCA5A5);
      case 'calling':
        return isDark ? const Color(0xFFEF4444) : const Color(0xFFF87171);
      default:
        return Colors.grey.withAlpha(100);
    }
  }

  static Color _getStatusTextColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF15803D);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
      case 'reserved':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
      case 'calling':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
      default:
        return isDark ? Colors.white70 : Colors.black87;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Consumer<TablesProvider>(
      builder: (context, provider, child) {
        final tables = provider.filteredTables;
        final areas = provider.areas;

        return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: Stack(
            children: [
              Column(
                children: [
                  // 1. TOP CONTROL BAR: View Mode Switcher + Status Filter Dropdown
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Table View',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimaryColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            // 3-Way View Switcher (List, Grid, Layout) matching web
                            Container(
                              decoration: BoxDecoration(
                                color: context.cardColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: context.cardBorderColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildViewBtn(
                                    context: context,
                                    icon: Icons.format_list_bulleted,
                                    label: 'List',
                                    isSelected: provider.viewType == TableViewType.list,
                                    onTap: () => provider.setViewType(TableViewType.list),
                                    isFirst: true,
                                  ),
                                  _buildViewBtn(
                                    context: context,
                                    icon: Icons.grid_view,
                                    label: 'Grid',
                                    isSelected: provider.viewType == TableViewType.grid,
                                    onTap: () => provider.setViewType(TableViewType.grid),
                                  ),
                                  _buildViewBtn(
                                    context: context,
                                    icon: Icons.table_restaurant,
                                    label: 'Layout',
                                    isSelected: provider.viewType == TableViewType.layout,
                                    onTap: () => provider.setViewType(TableViewType.layout),
                                    isLast: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Status Filter Dropdown & My Tables Toggle
                        Row(
                          children: [
                            // Status Filter Dropdown
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                decoration: BoxDecoration(
                                  color: context.cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: context.cardBorderColor),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: ['all', 'available', 'running', 'reserved'].contains(provider.statusFilter)
                                        ? provider.statusFilter
                                        : 'all',
                                    dropdownColor: context.surfaceColor,
                                    icon: const Icon(Icons.arrow_drop_down, size: 20),
                                    isDense: true,
                                    isExpanded: true,
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'all',
                                        child: Text('All Status'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'available',
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Color(0xFF22C55E),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Text('Available'),
                                          ],
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'running',
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Color(0xFF3B82F6),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Text('Running'),
                                          ],
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'reserved',
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: Color(0xFFEF4444),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Text('Reserved'),
                                          ],
                                        ),
                                      ),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) provider.setStatusFilter(val);
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // My Tables filter toggle
                            FilterChip(
                              avatar: Icon(
                                Icons.person,
                                size: 15,
                                color: provider.myTablesOnly
                                    ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                    : context.textSecondaryColor,
                              ),
                              label: Text(
                                'My Tables',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: provider.myTablesOnly
                                      ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                      : context.textPrimaryColor,
                                  fontWeight: provider.myTablesOnly ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              selected: provider.myTablesOnly,
                              selectedColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              backgroundColor: context.cardColor,
                              side: BorderSide(
                                color: provider.myTablesOnly
                                    ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                    : context.cardBorderColor,
                              ),
                              onSelected: (_) => provider.toggleMyTablesOnly(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // 2. FLOOR SUMMARY STATS BAR
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      border: Border(bottom: BorderSide(color: context.cardBorderColor.withAlpha(100))),
                    ),
                    child: Row(
                      children: [
                        _buildStatPill(
                          label: 'Total',
                          count: provider.totalCount,
                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          context: context,
                        ),
                        const SizedBox(width: 8),
                        _buildStatPill(
                          label: 'Running',
                          count: provider.runningCount,
                          color: const Color(0xFF3B82F6),
                          context: context,
                        ),
                        const SizedBox(width: 8),
                        _buildStatPill(
                          label: 'Available',
                          count: provider.availableCount,
                          color: const Color(0xFF22C55E),
                          context: context,
                        ),
                        const SizedBox(width: 8),
                        _buildStatPill(
                          label: 'Reserved',
                          count: provider.reservedCount,
                          color: const Color(0xFFEF4444),
                          context: context,
                        ),
                        if (provider.callingCount > 0) ...[
                          const SizedBox(width: 8),
                          _buildStatPill(
                            label: 'Calling',
                            count: provider.callingCount,
                            color: AppColors.statusCalling,
                            context: context,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 3. AREA TABS (All Areas, Rooftop, sofa seating - Matches Website)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: areas.map((area) {
                          final isSelected = provider.selectedArea == area;
                          final isDarkArea = context.isDarkMode;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () => provider.setSelectedArea(area),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (isDarkArea
                                          ? AppColors.brandBase.withAlpha(50)
                                          : AppColors.brandBase.withAlpha(35))
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  area == 'All' ? 'All Areas' : area,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    color: isSelected
                                        ? (isDarkArea ? AppColors.brandBase : const Color(0xFF059669))
                                        : (isDarkArea ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280)),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  // 4. MAIN TABLES CONTENT (List, Grid, or Layout View)
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.brandPrimary,
                      onRefresh: () => provider.loadTables(),
                      child: provider.isLoading && tables.isEmpty
                          ? const Center(child: CircularProgressIndicator(color: AppColors.brandPrimary))
                          : tables.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.table_restaurant_outlined, size: 48, color: context.textMutedColor),
                                      const SizedBox(height: 12),
                                      Text(
                                        'No tables found for this filter',
                                        style: TextStyle(color: context.textSecondaryColor, fontSize: 14),
                                      ),
                                    ],
                                  ),
                                )
                              : _buildTablesContent(context, provider, tables),
                    ),
                  ),
                ],
              ),

              // 5. FLOATING BOTTOM STATUS LEGEND (Matches Web)
              Positioned(
                bottom: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.surfaceColor.withAlpha(240),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.cardBorderColor),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(isDark ? 80 : 25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildLegendDot(const Color(0xFF22C55E), 'Available', context),
                      const SizedBox(width: 12),
                      _buildLegendDot(const Color(0xFF3B82F6), 'Running', context),
                      const SizedBox(width: 12),
                      _buildLegendDot(const Color(0xFFEF4444), 'Reserved', context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTablesContent(BuildContext context, TablesProvider provider, List<DiningTableModel> tables) {
    switch (provider.viewType) {
      case TableViewType.list:
        return _buildListView(context, tables);
      case TableViewType.grid:
        return _buildGridView(context, tables);
      case TableViewType.layout:
        return _buildLayoutView(context, tables);
    }
  }

  // =============================================================
  // AREA GROUPING & HEADERS (Exact Match to Web)
  // =============================================================
  Map<String, List<DiningTableModel>> _groupByArea(List<DiningTableModel> tables) {
    final Map<String, List<DiningTableModel>> grouped = {};
    for (final t in tables) {
      final area = t.area.trim().isEmpty ? 'Main Dining' : t.area.trim();
      grouped.putIfAbsent(area, () => []).add(t);
    }
    return grouped;
  }

  Widget _buildAreaHeader(BuildContext context, String areaName, int tableCount) {
    final isDark = context.isDarkMode;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Text(
            areaName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFE5E7EB) : const Color(0xFF111827),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF374151) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isDark ? const Color(0xFF4B5563) : const Color(0xFFCBD5E1),
              ),
            ),
            child: Text(
              '$tableCount Table',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? const Color(0xFFD1D5DB) : const Color(0xFF1F2937),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // VIEW 1: WEB-STYLE LIST VIEW (Rich Table Cards Grouped by Area)
  // =============================================================
  Widget _buildListView(BuildContext context, List<DiningTableModel> tables) {
    final grouped = _groupByArea(tables);

    return ListView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
      children: grouped.entries.map((entry) {
        final areaName = entry.key;
        final areaTables = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAreaHeader(context, areaName, areaTables.length),
            ...areaTables.map((table) => _buildListCard(context, table)),
            const SizedBox(height: 8),
          ],
        );
      }).toList(),
    );
  }

  static Color _getTableAccentColor(DiningTableModel table) {
    if (table.isCalling) return AppColors.statusCalling;
    if (table.hasNewOrder) return const Color(0xFFF59E0B);
    if (table.hasReadyFood) return const Color(0xFF0D9488);
    if (table.hasBillRequested) return const Color(0xFFEAB308);
    if (table.isOccupied) return const Color(0xFF3B82F6);
    return const Color(0xFF22C55E);
  }

  Widget _buildFlowAlertBanner({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required String buttonLabel,
    required VoidCallback onAction,
  }) {
    final isDark = context.isDarkMode;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 35 : 18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(isDark ? 160 : 130), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withAlpha(isDark ? 50 : 30),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textSecondaryColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onAction,
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            child: Text(
              buttonLabel,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListCard(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;
    final accentColor = _getTableAccentColor(table);
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final isAssignedToMe = table.isAssignedTo(myWaiterId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: context.cardColor,
      elevation: isCalling ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isCalling
              ? AppColors.statusCalling
              : isAssignedToMe
                  ? const Color(0xFF16A34A)
                  : table.isOccupied
                      ? const Color(0xFF3B82F6).withAlpha(isDark ? 100 : 150)
                      : context.cardBorderColor,
          width: isCalling ? 2 : (isAssignedToMe ? 1.6 : 1),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Vertical status accent strip
              Container(
                width: 5,
                color: accentColor,
              ),

              // Card content
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (table.isOccupied) {
                      _showTableOrdersSheet(context, table);
                    } else {
                      _startOrderForTable(context, table);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Row: Code Box + Status + Lock
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Prominent Table Code Box (Matches Web!)
                            PulsingBadge(
                              isPulsing: isCalling,
                              pulseColor: AppColors.statusCalling,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _getStatusBgColor(table.availableStatus, isDark),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _getStatusBorderColor(table.availableStatus, isDark),
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  table.tableCode,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: _getStatusTextColor(table.availableStatus, isDark),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),

                            // Area & Seating
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    table.area,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimaryColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.people_outline,
                                        size: 13,
                                        color: context.textSecondaryColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          '${table.capacity} Seats • ${table.isOccupied ? '${table.occupiedPaxTotal} Pax' : 'Vacant'}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: table.isOccupied ? (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8)) : context.textSecondaryColor,
                                            fontWeight: table.isOccupied ? FontWeight.w600 : FontWeight.normal,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Primary Status Chip
                            StatusChip(
                              status: isCalling ? 'calling' : table.availableStatus,
                              showDot: true,
                            ),
                          ],
                        ),

                        // Secondary Status Badges (Safely wrapped across full width, no overflow)
                        if (isAssignedToMe || table.isLocked || isCalling) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (isAssignedToMe) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A).withAlpha(isDark ? 40 : 25),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFF16A34A)),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.person, size: 11, color: Color(0xFF16A34A)),
                                      SizedBox(width: 3),
                                      Text(
                                        'My Table',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF16A34A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (table.isLocked) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: table.isLockedByMe
                                        ? const Color(0xFF3B82F6).withAlpha(30)
                                        : const Color(0xFFF97316).withAlpha(30),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.lock,
                                        size: 12,
                                        color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        table.isLockedByMe ? 'Locked by you' : 'Locked',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (isCalling) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.statusCalling.withAlpha(isDark ? 40 : 25),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppColors.statusCalling.withAlpha(160)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.notifications_active, size: 12, color: AppColors.statusCalling),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${table.activeWaiterRequestsCount} Call${table.activeWaiterRequestsCount > 1 ? 's' : ''}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.statusCalling,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],

                        // Step 4: New Guest Order Banner (Requires Waiter Confirmation)
                        if (table.hasNewOrder) ...[
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.flash_on,
                            title: 'New Order Round (${table.pendingConfirmationsCount})',
                            subtitle: 'Needs KOT kitchen confirmation',
                            color: const Color(0xFFF59E0B),
                            buttonLabel: 'Review',
                            onAction: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => ConfirmKotSheet(specificTableId: table.id),
                              );
                            },
                          ),
                        ],

                        // Step 6: Food Ready to Serve Banner
                        if (table.hasReadyFood) ...[
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.check_circle_outline,
                            title: 'Food Ready (${table.readyRoundsCount} round${table.readyRoundsCount > 1 ? 's' : ''})',
                            subtitle: 'Kitchen prepared • Ready to serve',
                            color: const Color(0xFF0D9488),
                            buttonLabel: 'Serve',
                            onAction: () async {
                              final ok = await context.read<TablesProvider>().markOrderServed(table.activeOrderId ?? table.id);
                              if (context.mounted && ok) {
                                try {
                                  context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
                                } catch (_) {}
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('✅ Table ${table.tableCode} items marked as served!'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                              }
                            },
                          ),
                        ],

                        // Step 8: Bill Requested Banner
                        if (table.hasBillRequested) ...[
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.receipt_long,
                            title: 'Guest Requested Bill',
                            subtitle: 'Settlement required before freeing table',
                            color: const Color(0xFFEAB308),
                            buttonLabel: 'Settle',
                            onAction: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id)),
                              );
                            },
                          ),
                        ],

                        // Running Orders List Pills (Matches Web)
                        if (table.runningOrders.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: table.runningOrders.map((ord) {
                              final ordNo = ord is Map ? (ord['order_number'] ?? '#${ord['id']}') : '#Order';
                              final pax = ord is Map ? (ord['pax'] ?? ord['number_of_pax'] ?? 0) : 0;
                              final isWaitingPayment = ord is Map && (ord['status'] == 'billed' || ord['status'] == 'payment_due');

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isWaitingPayment
                                      ? (isDark ? const Color(0xFF78350F).withAlpha(120) : const Color(0xFFFEF3C7))
                                      : (isDark ? context.surfaceColor : const Color(0xFFF1F5F9)),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isWaitingPayment
                                        ? (isDark ? const Color(0xFFB45309) : const Color(0xFFFCD34D))
                                        : context.cardBorderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () => _showTableOrdersSheet(context, table),
                                      child: Text(
                                        '$ordNo · P$pax',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isWaitingPayment
                                              ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                                              : context.textPrimaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    InkWell(
                                      onTap: () => _startOrderForTable(context, table, specificOrderId: ord is Map ? ord['id'] : null),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2563EB).withAlpha(isDark ? 50 : 25),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: const Color(0xFF2563EB).withAlpha(100)),
                                        ),
                                        child: const Text(
                                          '+KOT',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF2563EB),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        const SizedBox(height: 12),
                        Divider(color: context.cardBorderColor, height: 1),
                        const SizedBox(height: 10),

                        // Bottom Action Row: Waiter + Order / KOT Actions (Safe Wrap against narrow widths)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Assigned Waiter Chip (Informative, no reassignment)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: table.waiterName != null
                                    ? const Color(0xFF22C55E).withAlpha(isDark ? 40 : 20)
                                    : context.surfaceColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: table.waiterName != null
                                      ? const Color(0xFF22C55E).withAlpha(90)
                                      : context.cardBorderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_outline,
                                    size: 14,
                                    color: table.waiterName != null ? const Color(0xFF16A34A) : context.textSecondaryColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAssignedToMe ? '⭐ You (Assigned)' : (table.waiterName ?? 'Unassigned'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: table.waiterName != null ? const Color(0xFF16A34A) : context.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Order Actions
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.end,
                              children: [
                                if (isCalling)
                                  ElevatedButton.icon(
                                    onPressed: () => _showTableOrdersSheet(context, table),
                                    icon: const Icon(Icons.notifications_active, size: 13),
                                    label: const Text('Attend', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.statusCalling,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                if (table.isOccupied) ...[
                                  OutlinedButton.icon(
                                    onPressed: () => _showTableOrdersSheet(context, table),
                                    icon: const Icon(Icons.visibility_outlined, size: 13),
                                    label: const Text('View', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      side: BorderSide(color: context.cardBorderColor),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id)),
                                      );
                                    },
                                    icon: const Icon(Icons.receipt_long, size: 13),
                                    label: const Text('Bill', style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                      side: BorderSide(color: context.cardBorderColor),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                                ElevatedButton.icon(
                                  onPressed: () => _startOrderForTable(context, table),
                                  icon: Icon(table.isOccupied ? Icons.add : Icons.restaurant_menu, size: 14),
                                  label: Text(
                                    table.isOccupied ? '+KOT' : 'Order',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.brandPrimary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =============================================================
  // VIEW 2: WEB-STYLE GRID VIEW (Cards Grouped by Area)
  // =============================================================
  Widget _buildGridView(BuildContext context, List<DiningTableModel> tables) {
    final grouped = _groupByArea(tables);
    final isDark = context.isDarkMode;

    return ListView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
      children: grouped.entries.map((entry) {
        final areaName = entry.key;
        final areaTables = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAreaHeader(context, areaName, areaTables.length),
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1F2937) : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB),
                ),
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.55,
                ),
                itemCount: areaTables.length,
                itemBuilder: (context, idx) => _buildGridCard(context, areaTables[idx]),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildGridCard(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;
    final accentColor = _getTableAccentColor(table);
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final isAssignedToMe = table.isAssignedTo(myWaiterId);

    return Card(
      color: context.cardColor,
      elevation: isCalling ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isCalling
              ? AppColors.statusCalling
              : isAssignedToMe
                  ? const Color(0xFF16A34A)
                  : table.isOccupied
                      ? const Color(0xFF3B82F6).withAlpha(isDark ? 100 : 150)
                      : context.cardBorderColor,
          width: isCalling ? 2 : (isAssignedToMe ? 1.6 : 1),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Accent Line
            Container(
              height: 4,
              color: accentColor,
            ),
            Expanded(
              child: InkWell(
                onTap: () {
                  if (table.isOccupied) {
                    _showTableOrdersSheet(context, table);
                  } else {
                    _startOrderForTable(context, table);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Code Box + Status
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _getStatusBgColor(table.availableStatus, isDark),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: _getStatusBorderColor(table.availableStatus, isDark)),
                              ),
                              child: Text(
                                table.tableCode,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: _getStatusTextColor(table.availableStatus, isDark),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isAssignedToMe) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A).withAlpha(isDark ? 40 : 25),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFF16A34A)),
                                  ),
                                  child: const Text(
                                    'Mine',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ),
                              ],
                              if (table.isLocked) ...[
                                Icon(
                                  Icons.lock,
                                  size: 12,
                                  color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                ),
                                const SizedBox(width: 3),
                              ],
                              StatusChip(status: isCalling ? 'calling' : table.availableStatus, showDot: false),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Area & Seats
                      Text(
                        table.area,
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.people_outline, size: 12, color: context.textSecondaryColor),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              '${table.capacity} Seats • ${table.isOccupied ? '${table.occupiedPaxTotal} Pax' : 'Vacant'}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: table.isOccupied ? (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8)) : context.textSecondaryColor,
                                fontWeight: table.isOccupied ? FontWeight.w600 : FontWeight.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                      // Running order pills on grid card (Matches Web)
                      if (table.runningOrders.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: table.runningOrders.take(2).map((ord) {
                            final ordNo = ord is Map ? (ord['order_number'] ?? '#${ord['id']}') : '#Ord';
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withAlpha(isDark ? 40 : 20),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: const Color(0xFF2563EB).withAlpha(80)),
                              ),
                              child: Text(
                                '$ordNo',
                                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      // Table status badges (Uncluttered, compact, non-exclusive)
                      Builder(builder: (context) {
                        final statusBadges = <Widget>[];

                        if (isCalling) {
                          final callColor = isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: callColor.withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: callColor, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.notifications_active, size: 10, color: callColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.activeWaiterRequestsCount > 1
                                        ? 'Call (${table.activeWaiterRequestsCount})'
                                        : 'Call waiter',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: callColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasBillRequested) {
                          final billColor = isDark ? const Color(0xFFFDE047) : const Color(0xFF854D0E);
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: billColor.withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: billColor, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.receipt_long, size: 10, color: billColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    'Get my bill',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: billColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasNewOrder) {
                          final orderColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: orderColor.withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: orderColor, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.flash_on, size: 10, color: orderColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.pendingConfirmationsCount > 1
                                        ? 'New (${table.pendingConfirmationsCount})'
                                        : 'New Order',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: orderColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasReadyFood) {
                          final readyColor = isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: readyColor.withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: readyColor, width: 1),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.room_service, size: 10, color: readyColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.readyRoundsCount > 1
                                        ? 'Ready (${table.readyRoundsCount})'
                                        : 'Ready',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: readyColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (statusBadges.isEmpty) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: statusBadges,
                          ),
                        );
                      }),

                      const Spacer(),

                      // Waiter info
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: context.cardBorderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 11,
                              color: isAssignedToMe ? const Color(0xFF16A34A) : (table.waiterName != null ? const Color(0xFF16A34A) : context.textSecondaryColor),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                isAssignedToMe ? '⭐ You (Assigned)' : (table.waiterName ?? 'Unassigned'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isAssignedToMe
                                      ? const Color(0xFF16A34A)
                                      : (table.waiterName != null ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D)) : context.textSecondaryColor),
                                  fontWeight: (isAssignedToMe || table.waiterName != null) ? FontWeight.bold : FontWeight.normal,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Action Button (Full width, no staff assignment)
                      SizedBox(
                        height: 32,
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (table.isCalling) {
                              _showTableOrdersSheet(context, table);
                            } else if (table.hasNewOrder) {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) => ConfirmKotSheet(specificTableId: table.id),
                              );
                            } else if (table.hasReadyFood) {
                              final ok = await context.read<TablesProvider>().markOrderServed(table.activeOrderId ?? table.id);
                              if (context.mounted && ok) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('✅ Table ${table.tableCode} items marked as served!'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                              }
                            } else if (table.hasBillRequested) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id)),
                              );
                            } else {
                              _startOrderForTable(context, table);
                            }
                          },
                          icon: Icon(
                            table.isCalling
                                ? Icons.notifications_active
                                : (table.hasNewOrder
                                    ? Icons.flash_on
                                    : table.hasReadyFood
                                        ? Icons.check_circle_outline
                                        : table.hasBillRequested
                                            ? Icons.receipt_long
                                            : (table.isOccupied ? Icons.add : Icons.restaurant_menu)),
                            size: 13,
                          ),
                          label: Text(
                            table.isCalling
                                ? 'Attend'
                                : (table.hasNewOrder
                                    ? 'Review'
                                    : table.hasReadyFood
                                        ? 'Serve'
                                        : table.hasBillRequested
                                            ? 'Bill'
                                            : (table.isOccupied ? '+KOT' : 'Order')),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: table.isCalling
                                ? AppColors.statusCalling
                                : (table.hasNewOrder
                                    ? const Color(0xFFF59E0B)
                                    : table.hasReadyFood
                                        ? const Color(0xFF0D9488)
                                        : table.hasBillRequested
                                            ? const Color(0xFFEAB308)
                                            : AppColors.brandPrimary),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // VIEW 3: WEB-STYLE TABLE LAYOUT VIEW (Exact match to website)
  // =============================================================
  Widget _buildLayoutView(BuildContext context, List<DiningTableModel> tables) {
    final grouped = _groupByArea(tables);
    final isDark = context.isDarkMode;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Website responsive columns: grid-cols-3 sm:grid-cols-4 md:grid-cols-6 lg:grid-cols-8
        final crossAxisCount = constraints.maxWidth > 900
            ? 6
            : (constraints.maxWidth > 600 ? 4 : 3);
        // Website min-h-[4.5rem] (~72px): aspect ratio 1.35 gives ~74px height on mobile
        final childAspectRatio = constraints.maxWidth > 600 ? 1.4 : 1.35;

        return ListView(
          padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
          children: grouped.entries.map((entry) {
            final areaName = entry.key;
            final areaTables = entry.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAreaHeader(context, areaName, areaTables.length),
                // Website Area Box Container: rounded-lg border border-gray-200 bg-gray-50 dark:border-gray-700 dark:bg-gray-800 p-3
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1F2937) : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB),
                    ),
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: childAspectRatio,
                    ),
                    itemCount: areaTables.length,
                    itemBuilder: (context, idx) => _buildLayoutTile(context, areaTables[idx]),
                  ),
                ),
              ],
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildLayoutTile(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;
    final isLocked = table.isLocked;
    final isLockedByMe = table.isLockedByMe;

    Color bgColor;
    Color borderColor;
    Color textColor;

    // Website Tailwind color mappings:
    // Available: border-green-300 bg-green-100
    // Running: border-blue-300 bg-blue-100
    // Reserved: border-red-300 bg-red-100
    // Locked: border-orange-300 bg-orange-100 (or border-blue-300 bg-blue-100 opacity-90 if locked by me)
    if (isLocked) {
      if (isLockedByMe) {
        bgColor = isDark ? const Color(0xFF1E3A8A).withAlpha(140) : const Color(0xFFDBEAFE);
        borderColor = isDark ? const Color(0xFF3B82F6) : const Color(0xFF93C5FD);
        textColor = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
      } else {
        bgColor = isDark ? const Color(0xFF7C2D12).withAlpha(140) : const Color(0xFFFFEDD5);
        borderColor = isDark ? const Color(0xFFEA580C) : const Color(0xFFFDBA74);
        textColor = isDark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412);
      }
    } else if (table.isReserved) {
      bgColor = isDark ? const Color(0xFF7F1D1D).withAlpha(140) : const Color(0xFFFEE2E2);
      borderColor = isDark ? const Color(0xFFEF4444) : const Color(0xFFFCA5A5);
      textColor = isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);
    } else if (table.isRunning || table.isOccupied) {
      bgColor = isDark ? const Color(0xFF1E3A8A).withAlpha(140) : const Color(0xFFDBEAFE);
      borderColor = isDark ? const Color(0xFF3B82F6) : const Color(0xFF93C5FD);
      textColor = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
    } else {
      // Available
      bgColor = isDark ? const Color(0xFF064E3B).withAlpha(140) : const Color(0xFFDCFCE7);
      borderColor = isDark ? const Color(0xFF059669) : const Color(0xFF86EFAC);
      textColor = isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (table.isOccupied) {
            _showTableOrdersSheet(context, table);
          } else {
            _startOrderForTable(context, table);
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 2.0),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      table.tableCode,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${table.capacity} Seat(s)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: textColor.withAlpha(220),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Corner badges for live alert events (waiter app operational awareness)
              if (isCalling)
                Positioned(
                  top: 0,
                  right: 0,
                  child: PulsingBadge(
                    isPulsing: true,
                    pulseColor: AppColors.statusCalling,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: AppColors.statusCalling,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.notifications_active, size: 8, color: Colors.white),
                    ),
                  ),
                )
              else if (table.hasNewOrder)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF59E0B),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.flash_on, size: 8, color: Colors.white),
                  ),
                )
              else if (table.hasReadyFood)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFF0D9488),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, size: 8, color: Colors.white),
                  ),
                )
              else if (table.hasBillRequested)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAB308),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.receipt_long, size: 8, color: Colors.black87),
                  ),
                )
              else if (isLocked)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(
                    Icons.lock,
                    size: 10,
                    color: textColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewBtn({
    required BuildContext context,
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    bool isFirst = false,
    bool isLast = false,
  }) {
    final isDark = context.isDarkMode;
    final activeBg = isDark ? AppColors.brandBase : AppColors.brandPrimary;
    final activeFg = isDark ? const Color(0xFF1E1B4B) : Colors.white;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.horizontal(
        left: isFirst ? const Radius.circular(9) : Radius.zero,
        right: isLast ? const Radius.circular(9) : Radius.zero,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.horizontal(
            left: isFirst ? const Radius.circular(9) : Radius.zero,
            right: isLast ? const Radius.circular(9) : Radius.zero,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? activeFg : context.textSecondaryColor,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? activeFg : context.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatPill({
    required String label,
    required int count,
    required Color color,
    required BuildContext context,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(context.isDarkMode ? 35 : 20),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(context.isDarkMode ? 80 : 50)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: context.textSecondaryColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label, BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: context.textPrimaryColor,
          ),
        ),
      ],
    );
  }
}
