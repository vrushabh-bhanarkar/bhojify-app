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
import 'assign_table_waiter_dialog.dart';

class TablesFloorScreen extends StatelessWidget {
  final Function(int tabIndex)? onNavigateTab;

  const TablesFloorScreen({super.key, this.onNavigateTab});

  void _showAssignDialog(BuildContext context, DiningTableModel table) {
    showDialog(
      context: context,
      builder: (_) => AssignTableWaiterDialog(table: table),
    );
  }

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

                      // Quick Action Buttons
                      Row(
                        children: [
                          Expanded(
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
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _showAssignDialog(context, table);
                            },
                            icon: const Icon(Icons.person_add_outlined, size: 18),
                            label: const Text('Assign Waiter'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              side: BorderSide(color: context.cardBorderColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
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
        final areaCounts = provider.areaTableCounts;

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
                            Text(
                              'Table View',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimaryColor,
                              ),
                            ),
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
                                    icon: Icons.layers_outlined,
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                              decoration: BoxDecoration(
                                color: context.cardColor,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: context.cardBorderColor),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: provider.statusFilter,
                                  dropdownColor: context.surfaceColor,
                                  icon: const Icon(Icons.arrow_drop_down, size: 20),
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
                            const Spacer(),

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

                  // 3. AREA TABS (Rooftop, sofa seating, All Areas)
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
                          final count = areaCounts[area] ?? 0;

                          final isDarkArea = context.isDarkMode;
                          final activeAreaFg = isDarkArea ? const Color(0xFF1E1B4B) : Colors.white;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    area == 'All' ? 'All Areas' : area,
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                      fontSize: 12,
                                      color: isSelected ? activeAreaFg : context.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: isSelected ? (isDarkArea ? const Color(0xFF1E1B4B).withAlpha(40) : Colors.white.withAlpha(50)) : context.cardBorderColor,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected ? activeAreaFg : context.textSecondaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              selected: isSelected,
                              selectedColor: isDarkArea ? AppColors.brandBase : AppColors.brandPrimary,
                              backgroundColor: context.cardColor,
                              side: BorderSide(
                                color: isSelected ? (isDarkArea ? AppColors.brandBase : AppColors.brandPrimary) : context.cardBorderColor,
                              ),
                              onSelected: (val) {
                                if (val) provider.setSelectedArea(area);
                              },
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
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      child: Row(
        children: [
          Text(
            areaName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: context.textPrimaryColor,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: context.cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.cardBorderColor),
            ),
            child: Text(
              '$tableCount Table${tableCount == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.textSecondaryColor,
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

                            // Lock & Status Indicators
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isAssignedToMe) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    margin: const EdgeInsets.only(right: 6),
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
                                    padding: const EdgeInsets.all(5),
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: table.isLockedByMe
                                          ? const Color(0xFF3B82F6).withAlpha(30)
                                          : const Color(0xFFF97316).withAlpha(30),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Icon(
                                      Icons.lock,
                                      size: 14,
                                      color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                    ),
                                  ),
                                ],
                                if (isCalling) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    margin: const EdgeInsets.only(right: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusCalling.withAlpha(isDark ? 40 : 25),
                                      borderRadius: BorderRadius.circular(8),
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
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.statusCalling,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                StatusChip(
                                  status: isCalling ? 'calling' : table.availableStatus,
                                  showDot: true,
                                ),
                              ],
                            ),
                          ],
                        ),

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

                        // Bottom Action Row: Waiter + Order / KOT Actions
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Assigned Waiter Chip
                            InkWell(
                              onTap: () => _showAssignDialog(context, table),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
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
                                      table.waiterName ?? 'Assign Waiter',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: table.waiterName != null ? const Color(0xFF16A34A) : context.textSecondaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Order Actions
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isCalling) ...[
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
                                  const SizedBox(width: 6),
                                ],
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
                                  const SizedBox(width: 6),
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
                                  const SizedBox(width: 6),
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

    return ListView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 80),
      children: grouped.entries.map((entry) {
        final areaName = entry.key;
        final areaTables = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAreaHeader(context, areaName, areaTables.length),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.63,
              ),
              itemCount: areaTables.length,
              itemBuilder: (context, idx) => _buildGridCard(context, areaTables[idx]),
            ),
            const SizedBox(height: 10),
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
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Code Box + Status
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getStatusBgColor(table.availableStatus, isDark),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _getStatusBorderColor(table.availableStatus, isDark)),
                            ),
                            child: Text(
                              table.tableCode,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: _getStatusTextColor(table.availableStatus, isDark),
                              ),
                            ),
                          ),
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
                                  size: 13,
                                  color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                ),
                                const SizedBox(width: 4),
                              ],
                              StatusChip(status: isCalling ? 'calling' : table.availableStatus, showDot: false),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Area & Seats
                      Text(
                        table.area,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: context.textPrimaryColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.people_outline, size: 12, color: context.textSecondaryColor),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${table.capacity} Seats • ${table.isOccupied ? '${table.occupiedPaxTotal} Pax' : 'Vacant'}',
                              style: TextStyle(
                                fontSize: 11,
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
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: table.runningOrders.take(2).map((ord) {
                            final ordNo = ord is Map ? (ord['order_number'] ?? '#${ord['id']}') : '#Ord';
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withAlpha(isDark ? 40 : 20),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF2563EB).withAlpha(80)),
                              ),
                              child: Text(
                                '$ordNo',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      // Table status badges (Uncluttered, high-contrast, non-exclusive)
                      Builder(builder: (context) {
                        final statusBadges = <Widget>[];

                        if (isCalling) {
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: AppColors.statusCalling.withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.statusCalling, width: 1.2),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.notifications_active, size: 11, color: AppColors.statusCalling),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.activeWaiterRequestsCount > 1
                                        ? 'Call waiter (${table.activeWaiterRequestsCount})'
                                        : 'Call waiter',
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.statusCalling,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasBillRequested) {
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAB308).withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFEAB308), width: 1.2),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.receipt_long, size: 11, color: Color(0xFFEAB308)),
                                  SizedBox(width: 3),
                                  Text(
                                    'Get my bill',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFEAB308),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasNewOrder) {
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B).withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.flash_on, size: 11, color: Color(0xFFF59E0B)),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.pendingConfirmationsCount > 1
                                        ? 'New Order (${table.pendingConfirmationsCount})'
                                        : 'New Order',
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFF59E0B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (table.hasReadyFood) {
                          statusBadges.add(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488).withAlpha(isDark ? 50 : 25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF0D9488), width: 1.2),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.room_service, size: 11, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 3),
                                  Text(
                                    table.readyRoundsCount > 1
                                        ? 'Ready (${table.readyRoundsCount})'
                                        : 'Ready',
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0D9488),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        if (statusBadges.isEmpty) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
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
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: context.surfaceColor,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: context.cardBorderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 12,
                              color: isAssignedToMe ? const Color(0xFF16A34A) : (table.waiterName != null ? const Color(0xFF16A34A) : context.textSecondaryColor),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                isAssignedToMe ? '⭐ You (Assigned)' : (table.waiterName ?? 'Unassigned'),
                                style: TextStyle(
                                  fontSize: 11,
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
                      const SizedBox(height: 8),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 32,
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
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            height: 32,
                            width: 32,
                            child: IconButton(
                              onPressed: () => _showAssignDialog(context, table),
                              icon: const Icon(Icons.person_add_outlined, size: 15),
                              tooltip: 'Assign Staff',
                              style: IconButton.styleFrom(
                                backgroundColor: context.surfaceColor,
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(color: context.cardBorderColor),
                                ),
                              ),
                            ),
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
    );
  }

  // =============================================================
  // VIEW 3: WEB-STYLE LAYOUT VIEW (Floor Plan Tiles Grouped by Area)
  // =============================================================
  Widget _buildLayoutView(BuildContext context, List<DiningTableModel> tables) {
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
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.0,
              ),
              itemCount: areaTables.length,
              itemBuilder: (context, idx) => _buildLayoutTile(context, areaTables[idx]),
            ),
            const SizedBox(height: 10),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildLayoutTile(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;

    return InkWell(
      onTap: () {
        if (table.isOccupied) {
          _showTableOrdersSheet(context, table);
        } else {
          _startOrderForTable(context, table);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: _getStatusBgColor(table.availableStatus, isDark),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCalling ? AppColors.statusCalling : _getStatusBorderColor(table.availableStatus, isDark),
            width: isCalling ? 2.5 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 40 : 10),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Centered Table Code & Seats
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    table.tableCode,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: _getStatusTextColor(table.availableStatus, isDark),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${table.capacity} Seats',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _getStatusTextColor(table.availableStatus, isDark).withAlpha(180),
                    ),
                  ),
                  if (table.isOccupied)
                    Text(
                      'Running (${table.occupiedPaxTotal}p)',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
                      ),
                    ),
                ],
              ),
            ),

            // Lock icon overlay
            if (table.isLocked)
              Positioned(
                top: 6,
                right: 6,
                child: Icon(
                  Icons.lock,
                  size: 13,
                  color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                ),
              ),

            // Call notification indicator
            if (isCalling)
              const Positioned(
                top: 6,
                left: 6,
                child: Icon(
                  Icons.notifications_active,
                  size: 14,
                  color: AppColors.statusCalling,
                ),
              )
            else if (table.hasNewOrder)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.flash_on, size: 10, color: Colors.white),
                ),
              )
            else if (table.hasReadyFood)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFF0D9488),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 10, color: Colors.white),
                ),
              )
            else if (table.hasBillRequested)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAB308),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.receipt_long, size: 10, color: Colors.white),
                ),
              ),
          ],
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
