import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/table_model.dart';
import '../../models/order_model.dart';
import '../../core/services/storage_service.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/tables_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../providers/live_operations_provider.dart';
import '../../widgets/pulsing_badge.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/confirm_kot_sheet.dart';
import '../orders/bill_screen.dart';
import 'layout/table_layout_model.dart';
import 'layout/floor_area_canvas.dart';
import 'layout/floor_legend_bar.dart';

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

  void _openReviewSheet(BuildContext context, DiningTableModel table) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ConfirmKotSheet(specificTableId: table.id, table: table),
    );
  }

  Future<void> _handleAttendTable(
    BuildContext context,
    DiningTableModel table, {
    VoidCallback? onSuccess,
  }) async {
    final tablesProv = context.read<TablesProvider>();
    final reqIds = <int>[];
    WaiterRequestsProvider? reqProv;
    try {
      reqProv = context.read<WaiterRequestsProvider>();
      for (final r in reqProv.requests) {
        if (r.tableId == table.id && !r.isCompleted) {
          reqIds.add(r.id);
        }
      }
    } catch (_) {}

    final ok = await tablesProv.attendTableCalls(table, requestIds: reqIds);
    if (!context.mounted) return;

    if (ok) {
      try {
        reqProv?.fetchRequests(isSilent: true);
      } catch (_) {}
      try {
        context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
      } catch (_) {}
      onSuccess?.call();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Table ${table.tableCode} request marked as attended'),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to mark request as attended. Please try again.'),
          backgroundColor: Color(0xFFDC2626),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleServeTable(
    BuildContext context,
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) async {
    final tablesProv = context.read<TablesProvider>();
    final kotIds = <int>[];
    try {
      final liveOps = context.read<LiveOperationsProvider>();
      for (final item in liveOps.readyToServeList) {
        if (item.tableId == table.id ||
            (specificOrderId != null && item.orderId == specificOrderId)) {
          if (item.kotId > 0) kotIds.add(item.kotId);
        }
      }
    } catch (_) {}

    final ok = await tablesProv.markTableFoodServed(
      table,
      specificOrderId: specificOrderId,
      kotIds: kotIds,
    );
    if (!context.mounted) return;

    if (ok) {
      final targetOrderId = specificOrderId ?? table.activeOrderId;
      try {
        context.read<LiveOperationsProvider>()
          ..optimisticMarkServed(orderId: targetOrderId, tableId: table.id)
          ..fetchSummary(isSilent: true);
      } catch (_) {}
      try {
        final ordersProv = context.read<OrdersProvider>();
        if (targetOrderId != null) {
          ordersProv.optimisticUpdateOrderStatus(targetOrderId, orderStatus: 'served');
        }
        ordersProv.fetchOrders(isSilent: true);
      } catch (_) {}
      onSuccess?.call();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${successSubject ?? 'Table ${table.tableCode}'} marked as served!'),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to mark food as served. Please try again.'),
          backgroundColor: Color(0xFFDC2626),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleCompleteTable(
    BuildContext context,
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) async {
    final tablesProv = context.read<TablesProvider>();
    final ok = await tablesProv.completeTableOrder(
      table,
      specificOrderId: specificOrderId,
    );
    if (!context.mounted) return;

    if (ok) {
      try {
        context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
      } catch (_) {}
      try {
        context.read<OrdersProvider>().fetchOrders(isSilent: true);
      } catch (_) {}
      onSuccess?.call();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${successSubject ?? 'Table ${table.tableCode}'} completed and is now Available!'),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to complete table. Please try again.'),
          backgroundColor: Color(0xFFDC2626),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleMarkTablePaymentCompleted(
    BuildContext context,
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) async {
    final tablesProv = context.read<TablesProvider>();
    final ok = await tablesProv.markTablePaymentCompleted(
      table,
      specificOrderId: specificOrderId,
    );
    if (!context.mounted) return;

    if (ok) {
      final targetOrderId = specificOrderId ?? table.activeOrderId;
      try {
        context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
      } catch (_) {}
      try {
        final ordersProv = context.read<OrdersProvider>();
        if (targetOrderId != null) {
          ordersProv.optimisticUpdateOrderStatus(
            targetOrderId,
            orderStatus: 'completed',
            paymentStatus: 'paid',
          );
        }
        ordersProv.fetchOrders(isSilent: true);
      } catch (_) {}
      onSuccess?.call();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Payment marked as completed for ${successSubject ?? 'Table ${table.tableCode}'}!'),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tablesProv.lastErrorMessage ?? 'Failed to mark payment as completed. Please try again.'),
          backgroundColor: const Color(0xFFDC2626),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showTableOrdersSheet(BuildContext context, DiningTableModel table) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _TableOrdersSheet(
        initialTable: table,
        parentContext: context,
        onStartOrder: (t, {int? specificOrderId}) =>
            _startOrderForTable(context, t, specificOrderId: specificOrderId),
        onOpenReview: (t) => _openReviewSheet(context, t),
        onAttendTable: (t, {VoidCallback? onSuccess}) =>
            _handleAttendTable(context, t, onSuccess: onSuccess),
        onServeTable: (t, {int? specificOrderId, String? successSubject, VoidCallback? onSuccess}) =>
            _handleServeTable(
              context,
              t,
              specificOrderId: specificOrderId,
              successSubject: successSubject,
              onSuccess: onSuccess,
            ),
        onCompleteTable: (t, {int? specificOrderId, String? successSubject, VoidCallback? onSuccess}) =>
            _handleCompleteTable(
              context,
              t,
              specificOrderId: specificOrderId,
              successSubject: successSubject,
              onSuccess: onSuccess,
            ),
        onMarkPaymentCompleted: (t, {int? specificOrderId, String? successSubject, VoidCallback? onSuccess}) =>
            _handleMarkTablePaymentCompleted(
              context,
              t,
              specificOrderId: specificOrderId,
              successSubject: successSubject,
              onSuccess: onSuccess,
            ),
      ),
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
          body: Column(
            children: [
              // 1. TOP BAR: My Tables toggle + List/Grid/Layout View Switcher
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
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
                        // My Tables filter toggle
                        Flexible(
                          child: InkWell(
                            onTap: () => provider.toggleMyTablesOnly(),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: provider.myTablesOnly
                                    ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                    : context.cardColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: provider.myTablesOnly
                                      ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                      : context.cardBorderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_outline,
                                    size: 15,
                                    color: provider.myTablesOnly
                                        ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                        : context.textSecondaryColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      'My Tables',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: provider.myTablesOnly ? FontWeight.w700 : FontWeight.w600,
                                        color: provider.myTablesOnly
                                            ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                            : context.textPrimaryColor,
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

                        // 3-Way View Switcher (List, Grid, Layout)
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

                    // 2. SINGLE STATUS FILTER CHIPS WITH LIVE COUNTS
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildStatusFilterChip(
                            context: context,
                            label: 'All',
                            count: provider.totalCount,
                            isSelected: provider.statusFilter == 'all',
                            activeColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            onTap: () => provider.setStatusFilter('all'),
                          ),
                          if (provider.callingCount > 0 || provider.statusFilter == 'calling') ...[
                            const SizedBox(width: 8),
                            _buildStatusFilterChip(
                              context: context,
                              label: 'Calling',
                              count: provider.callingCount,
                              dotColor: AppColors.statusCalling,
                              isSelected: provider.statusFilter == 'calling',
                              activeColor: AppColors.statusCalling,
                              onTap: () => provider.setStatusFilter(
                                provider.statusFilter == 'calling' ? 'all' : 'calling',
                              ),
                            ),
                          ],
                          const SizedBox(width: 8),
                          _buildStatusFilterChip(
                            context: context,
                            label: 'Available',
                            count: provider.availableCount,
                            dotColor: const Color(0xFF22C55E),
                            isSelected: provider.statusFilter == 'available',
                            activeColor: const Color(0xFF16A34A),
                            onTap: () => provider.setStatusFilter(
                              provider.statusFilter == 'available' ? 'all' : 'available',
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusFilterChip(
                            context: context,
                            label: 'Running',
                            count: provider.runningCount,
                            dotColor: const Color(0xFF3B82F6),
                            isSelected: provider.statusFilter == 'running',
                            activeColor: const Color(0xFF2563EB),
                            onTap: () => provider.setStatusFilter(
                              provider.statusFilter == 'running' ? 'all' : 'running',
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusFilterChip(
                            context: context,
                            label: 'Reserved',
                            count: provider.reservedCount,
                            dotColor: const Color(0xFFEF4444),
                            isSelected: provider.statusFilter == 'reserved',
                            activeColor: const Color(0xFFDC2626),
                            onTap: () => provider.setStatusFilter(
                              provider.statusFilter == 'reserved' ? 'all' : 'reserved',
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Reserved tables quick-jump row (compact, only when reserved tables exist)
                    if (provider.reservedTableCodes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_seat,
                              size: 13,
                              color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Reserved Tables:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ...provider.reservedTableCodes.map((code) {
                              final matched = provider.tables.cast<DiningTableModel?>().firstWhere(
                                    (t) => t?.tableCode.trim().toLowerCase() == code.toLowerCase(),
                                    orElse: () => null,
                                  );
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: InkWell(
                                  onTap: matched != null
                                      ? () => _showTableOrdersSheet(context, matched)
                                      : () => provider.setStatusFilter('reserved'),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF7F1D1D).withAlpha(110)
                                          : const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isDark
                                            ? const Color(0xFFEF4444)
                                            : const Color(0xFFFCA5A5),
                                      ),
                                    ),
                                    child: Text(
                                      code,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? const Color(0xFFF87171)
                                            : const Color(0xFFB91C1C),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 3. AREA TABS (All Areas, Main Hall, Rooftop, etc.)
              if (areas.length > 1)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: areas.map((area) {
                        final isSelected = provider.selectedArea == area;
                        final activeColor = isDark ? AppColors.brandBase : AppColors.brandPrimary;

                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => provider.setSelectedArea(area),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected ? activeColor.withAlpha(isDark ? 45 : 22) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected
                                    ? Border.all(color: activeColor.withAlpha(120))
                                    : null,
                              ),
                              child: Text(
                                area == 'All' ? 'All Areas' : area,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? activeColor : context.textSecondaryColor,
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
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: 300,
                                  child: Center(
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
                                  ),
                                ),
                              ],
                            )
                          : _buildTablesContent(context, provider, tables),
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
  // AREA GROUPING & HEADERS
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
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        children: [
          Text(
            areaName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.textPrimaryColor,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: context.chipBgColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: context.cardBorderColor),
            ),
            child: Text(
              '$tableCount ${tableCount == 1 ? 'Table' : 'Tables'}',
              style: TextStyle(
                fontSize: 11.5,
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
  // VIEW 1: CLEAN LIST VIEW
  // =============================================================
  Widget _buildListView(BuildContext context, List<DiningTableModel> tables) {
    final grouped = _groupByArea(tables);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: grouped.entries.map((entry) {
        final areaName = entry.key;
        final areaTables = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAreaHeader(context, areaName, areaTables.length),
            ...areaTables.map((table) => _buildListCard(context, table)),
            const SizedBox(height: 6),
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
    if (table.isReserved) return const Color(0xFFEF4444);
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 32 : 18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(isDark ? 140 : 110), width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              buttonLabel,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListCard(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;
    final displayStatus = table.effectiveStatus;
    final accentColor = _getTableAccentColor(table);
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final isAssignedToMe = table.isAssignedTo(myWaiterId);

    final hasActionBanner = isCalling ||
        table.hasNewOrder ||
        table.hasReadyFood ||
        (table.hasServedOrder && !table.hasNewOrder && !table.hasReadyFood) ||
        table.hasBillRequested;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: context.cardColor,
      elevation: isCalling ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isCalling
              ? AppColors.statusCalling
              : isAssignedToMe
                  ? const Color(0xFF16A34A).withAlpha(180)
                  : context.cardBorderColor,
          width: isCalling ? 1.8 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Subtle left status strip
              Container(width: 4, color: accentColor),

              // Card body
              Expanded(
                child: InkWell(
                  onTap: () {
                    if (table.isOccupied ||
                        table.isCalling ||
                        table.hasNewOrder ||
                        table.hasReadyFood ||
                        table.hasBillRequested ||
                        table.isReserved) {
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
                        // Top Row: Table Code + Info & Status Chip
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PulsingBadge(
                              isPulsing: isCalling,
                              pulseColor: AppColors.statusCalling,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 52),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _getStatusBgColor(displayStatus, isDark),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _getStatusBorderColor(displayStatus, isDark),
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  table.tableCode,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: _getStatusTextColor(displayStatus, isDark),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),

                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${table.capacity} Seats • ${table.isOccupied ? '${table.occupiedPaxTotal} Guests' : (table.isReserved ? 'Reserved' : 'Vacant')}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: context.textPrimaryColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        StatusChip(status: displayStatus, showDot: true),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline,
                                        size: 12,
                                        color: isAssignedToMe
                                            ? const Color(0xFF16A34A)
                                            : context.textMutedColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          isAssignedToMe
                                              ? 'Assigned to you'
                                              : (table.waiterName ?? 'Unassigned'),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: isAssignedToMe ? FontWeight.w600 : FontWeight.normal,
                                            color: isAssignedToMe
                                                ? const Color(0xFF16A34A)
                                                : context.textSecondaryColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (table.isLocked) ...[
                                        const SizedBox(width: 6),
                                        Icon(
                                          Icons.lock_outline,
                                          size: 12,
                                          color: table.isLockedByMe
                                              ? const Color(0xFF3B82F6)
                                              : const Color(0xFFF97316),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Reservation detail line (only when reserved)
                        if (table.isReserved) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withAlpha(isDark ? 32 : 16),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFEF4444).withAlpha(110)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.event_seat,
                                  size: 12,
                                  color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _formatReservationLabel(table),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Urgent Waiter Action Banners (Attend / Review / Serve / Complete / Settle)
                        if (isCalling)
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.notifications_active,
                            title: table.activeWaiterRequestsCount > 1
                                ? 'Customer Calling (${table.activeWaiterRequestsCount})'
                                : 'Customer Calling',
                            subtitle: 'Guest requested assistance at this table',
                            color: AppColors.statusCalling,
                            buttonLabel: 'Attend',
                            onAction: () => _handleAttendTable(context, table),
                          ),

                        if (table.hasNewOrder)
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.flash_on,
                            title: table.pendingConfirmationsCount > 0
                                ? 'New Order Round (${table.pendingConfirmationsCount})'
                                : 'New Order Round',
                            subtitle: 'Needs KOT kitchen confirmation',
                            color: const Color(0xFFF59E0B),
                            buttonLabel: 'Review',
                            onAction: () => _openReviewSheet(context, table),
                          ),

                        if (table.hasReadyFood)
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.check_circle_outline,
                            title: table.readyRoundsCount > 0
                                ? 'Food Ready (${table.readyRoundsCount} round${table.readyRoundsCount > 1 ? 's' : ''})'
                                : 'Food Ready to Serve',
                            subtitle: 'Kitchen prepared • Ready to serve',
                            color: const Color(0xFF0D9488),
                            buttonLabel: 'Serve',
                            onAction: () => _handleServeTable(context, table),
                          ),

                        if (table.hasServedOrder && !table.hasNewOrder && !table.hasReadyFood)
                          _buildFlowAlertBanner(
                            context: context,
                            icon: Icons.task_alt,
                            title: 'Order Served',
                            subtitle: 'Mark payment completed or tap Complete to free table',
                            color: const Color(0xFF059669),
                            buttonLabel: 'Complete',
                            onAction: () => _handleCompleteTable(context, table),
                          ),

                        if (table.hasBillRequested)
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

                        // Compact Running Orders Strip
                        if (table.runningOrders.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: table.runningOrders.map((ord) {
                              final ordNo = ord is Map ? (ord['order_number'] ?? '#${ord['id']}') : '#Order';
                              final pax = ord is Map ? (ord['pax'] ?? ord['number_of_pax'] ?? 0) : 0;
                              final isWaitingPayment =
                                  ord is Map && (ord['status'] == 'billed' || ord['status'] == 'payment_due');

                              return InkWell(
                                onTap: () => _showTableOrdersSheet(context, table),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: isWaitingPayment
                                        ? (isDark ? const Color(0xFF78350F).withAlpha(110) : const Color(0xFFFEF3C7))
                                        : context.chipBgColor,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isWaitingPayment
                                          ? (isDark ? const Color(0xFFB45309) : const Color(0xFFFCD34D))
                                          : context.cardBorderColor,
                                    ),
                                  ),
                                  child: Text(
                                    '$ordNo · ${pax}P',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isWaitingPayment
                                          ? (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
                                          : context.textPrimaryColor,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],

                        // Clean Bottom Action Row
                        const SizedBox(height: 10),
                        Divider(color: context.cardBorderColor.withAlpha(140), height: 1),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (table.isOccupied) ...[
                                    if (table.hasServedOrder && !table.hasNewOrder && !table.hasReadyFood)
                                      OutlinedButton.icon(
                                        onPressed: () => _handleMarkTablePaymentCompleted(context, table),
                                        icon: const Icon(Icons.verified_outlined, size: 14),
                                        label: const Text('Mark Paid', style: TextStyle(fontSize: 12)),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF059669),
                                          side: const BorderSide(color: Color(0xFF059669)),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    if (table.canCompleteTable && !table.hasServedOrder && !hasActionBanner)
                                      OutlinedButton.icon(
                                        onPressed: () => _handleCompleteTable(context, table),
                                        icon: const Icon(Icons.task_alt, size: 14),
                                        label: const Text('Complete', style: TextStyle(fontSize: 12)),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF059669),
                                          side: const BorderSide(color: Color(0xFF059669)),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: const Size(0, 32),
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    OutlinedButton.icon(
                                      onPressed: () => _showTableOrdersSheet(context, table),
                                      icon: const Icon(Icons.visibility_outlined, size: 14),
                                      label: const Text('View', style: TextStyle(fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: context.textPrimaryColor,
                                        side: BorderSide(color: context.cardBorderColor),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: const Size(0, 32),
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.receipt_long, size: 14),
                                      label: const Text('Bill', style: TextStyle(fontSize: 12)),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        side: BorderSide(color: context.cardBorderColor),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: const Size(0, 32),
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                    ),
                                  ],
                                  ElevatedButton.icon(
                                    onPressed: () => _startOrderForTable(context, table),
                                    icon: Icon(table.isOccupied ? Icons.add : Icons.restaurant_menu, size: 14),
                                    label: Text(
                                      table.isOccupied ? '+ KOT' : 'Order',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                      foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                      minimumSize: const Size(0, 32),
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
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
      ),
    );
  }

  // =============================================================
  // VIEW 2: CLEAN, BALANCED GRID VIEW
  // =============================================================
  Widget _buildGridView(BuildContext context, List<DiningTableModel> tables) {
    final grouped = _groupByArea(tables);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 176,
              ),
              itemCount: areaTables.length,
              itemBuilder: (context, idx) => _buildGridCard(context, areaTables[idx]),
            ),
            const SizedBox(height: 8),
          ],
        );
      }).toList(),
    );
  }

  static String _formatReservationLabel(DiningTableModel table) {
    final parts = <String>['Reserved • ${table.tableCode}'];
    if (table.reservationCustomer != null && table.reservationCustomer!.trim().isNotEmpty) {
      parts.add(table.reservationCustomer!.trim());
    }
    if (table.reservationPartySize != null && table.reservationPartySize! > 0) {
      parts.add('${table.reservationPartySize}P');
    }
    if (table.reservationTime != null && table.reservationTime!.trim().isNotEmpty) {
      parts.add(table.reservationTime!.trim());
    }
    return parts.join(' · ');
  }

  String _gridPrimaryStatusLabel(DiningTableModel table) {
    if (table.isCalling) return 'Calling';
    if (table.hasNewOrder) return 'New Order';
    if (table.hasReadyFood) return 'Ready';
    if (table.hasBillRequested) return 'Bill Due';
    if (table.isReserved) return 'Reserved';
    if (table.isOccupied) return 'Running';
    return 'Available';
  }

  Widget _buildGridCard(BuildContext context, DiningTableModel table) {
    final isDark = context.isDarkMode;
    final isCalling = table.isCalling;
    final accentColor = _getTableAccentColor(table);
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final isAssignedToMe = table.isAssignedTo(myWaiterId);
    final statusLabel = _gridPrimaryStatusLabel(table);

    // Primary bottom button config
    String btnLabel = table.isOccupied ? '+ KOT' : 'Order';
    IconData btnIcon = table.isOccupied ? Icons.add : Icons.restaurant_menu;
    Color btnColor = isDark ? AppColors.brandBase : AppColors.brandPrimary;
    Color btnFg = isDark ? const Color(0xFF1E1B4B) : Colors.white;

    if (isCalling) {
      btnLabel = 'Attend';
      btnIcon = Icons.notifications_active;
      btnColor = AppColors.statusCalling;
      btnFg = Colors.white;
    } else if (table.hasNewOrder) {
      btnLabel = 'Review';
      btnIcon = Icons.flash_on;
      btnColor = const Color(0xFFF59E0B);
      btnFg = Colors.white;
    } else if (table.hasReadyFood) {
      btnLabel = 'Serve';
      btnIcon = Icons.check_circle_outline;
      btnColor = const Color(0xFF0D9488);
      btnFg = Colors.white;
    } else if (table.hasBillRequested) {
      btnLabel = 'Settle';
      btnIcon = Icons.receipt_long;
      btnColor = const Color(0xFFEAB308);
      btnFg = Colors.black;
    }

    return Card(
      margin: EdgeInsets.zero,
      color: context.cardColor,
      elevation: isCalling ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isCalling
              ? AppColors.statusCalling
              : isAssignedToMe
                  ? const Color(0xFF16A34A).withAlpha(180)
                  : context.cardBorderColor,
          width: isCalling ? 1.8 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 3.5, color: accentColor),
            Expanded(
              child: InkWell(
                onTap: () {
                  if (table.isOccupied ||
                      table.isCalling ||
                      table.hasNewOrder ||
                      table.hasReadyFood ||
                      table.hasBillRequested ||
                      table.isReserved) {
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
                      // Top Row: Table Code + Single Status Pill
                      Row(
                        children: [
                          Text(
                            table.tableCode,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          if (table.isLocked) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.lock_outline,
                              size: 13,
                              color: table.isLockedByMe
                                  ? const Color(0xFF3B82F6)
                                  : const Color(0xFFF97316),
                            ),
                          ],
                          const Spacer(),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: accentColor.withAlpha(isDark ? 40 : 22),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: accentColor.withAlpha(120)),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: accentColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Seats / Guests line
                      Row(
                        children: [
                          Icon(Icons.people_outline, size: 13, color: context.textSecondaryColor),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              table.isOccupied
                                  ? '${table.occupiedPaxTotal}/${table.capacity} Guests'
                                  : '${table.capacity} Seats',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.textPrimaryColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Waiter line
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline,
                            size: 13,
                            color: isAssignedToMe ? const Color(0xFF16A34A) : context.textMutedColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              isAssignedToMe ? 'You' : (table.waiterName ?? 'Unassigned'),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isAssignedToMe ? FontWeight.w600 : FontWeight.normal,
                                color: isAssignedToMe ? const Color(0xFF16A34A) : context.textSecondaryColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),

                      // Optional single-line context (order count or reservation time)
                      if (table.runningOrders.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${table.runningOrders.length} active ${table.runningOrders.length == 1 ? 'order' : 'orders'}',
                          style: TextStyle(fontSize: 11, color: context.textMutedColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else if (table.isReserved && table.reservationTime != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'At ${table.reservationTime}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      const Spacer(),

                      // Clean single primary action button
                      SizedBox(
                        height: 32,
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (isCalling) {
                              await _handleAttendTable(context, table);
                            } else if (table.hasNewOrder) {
                              _openReviewSheet(context, table);
                            } else if (table.hasReadyFood) {
                              await _handleServeTable(context, table);
                            } else if (table.hasBillRequested) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => BillScreen(orderId: table.activeOrderId ?? table.id),
                                ),
                              );
                            } else {
                              _startOrderForTable(context, table);
                            }
                          },
                          icon: Icon(btnIcon, size: 13),
                          label: Text(
                            btnLabel,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: btnColor,
                            foregroundColor: btnFg,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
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
  // VIEW 3: FLOOR LAYOUT VIEW (Real Filtered Tables, Theme-Aware)
  // =============================================================
  Widget _buildLayoutView(BuildContext context, List<DiningTableModel> tables) {
    final isDark = context.isDarkMode;
    final Map<String, List<RestaurantTableData>> areaCanvases = {};

    final grouped = _groupByArea(tables);
    for (final entry in grouped.entries) {
      final nodes = TableLayoutMockData.fromDiningTables(tables, entry.key);
      if (nodes.isNotEmpty) {
        areaCanvases[entry.key] = nodes;
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ...areaCanvases.entries.map((entry) {
          final firstTable = entry.value.firstOrNull?.diningTable;
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: FloorAreaCanvas(
              areaName: entry.key,
              tables: entry.value,
              canvasWidth: firstTable?.canvasWidth ?? 760,
              canvasHeight: firstTable?.canvasHeight ?? 420,
              darkMode: isDark,
              onTableTap: (node) {
                final target = node.diningTable ??
                    DiningTableModel(
                      id: node.id,
                      tableNumber: node.tableCode,
                      tableCode: node.tableCode,
                      capacity: node.capacity,
                      area: node.area,
                      status: node.status == TableLayoutStatus.vacant ? 'available' : 'running',
                    );
                if (target.isOccupied ||
                    target.isCalling ||
                    target.hasNewOrder ||
                    target.hasReadyFood ||
                    target.hasBillRequested ||
                    target.isReserved) {
                  _showTableOrdersSheet(context, target);
                } else {
                  _startOrderForTable(context, target);
                }
              },
            ),
          );
        }),
        const SizedBox(height: 4),
        FloorLegendBar(darkMode: isDark),
      ],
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
              size: 14,
              color: isSelected ? activeFg : context.textSecondaryColor,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? activeFg : context.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChip({
    required BuildContext context,
    required String label,
    required int count,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
    Color? dotColor,
  }) {
    final isDark = context.isDarkMode;
    final selectedFg = (isDark && activeColor == AppColors.brandBase)
        ? const Color(0xFF1E1B4B)
        : Colors.white;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : context.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : context.cardBorderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null && !isSelected) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              '$label ($count)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? selectedFg : context.textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableOrdersSheet extends StatefulWidget {
  final DiningTableModel initialTable;
  final BuildContext parentContext;
  final void Function(DiningTableModel table, {int? specificOrderId}) onStartOrder;
  final void Function(DiningTableModel table) onOpenReview;
  final Future<void> Function(DiningTableModel table, {VoidCallback? onSuccess}) onAttendTable;
  final Future<void> Function(
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) onServeTable;
  final Future<void> Function(
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) onCompleteTable;
  final Future<void> Function(
    DiningTableModel table, {
    int? specificOrderId,
    String? successSubject,
    VoidCallback? onSuccess,
  }) onMarkPaymentCompleted;

  const _TableOrdersSheet({
    required this.initialTable,
    required this.parentContext,
    required this.onStartOrder,
    required this.onOpenReview,
    required this.onAttendTable,
    required this.onServeTable,
    required this.onCompleteTable,
    required this.onMarkPaymentCompleted,
  });

  @override
  State<_TableOrdersSheet> createState() => _TableOrdersSheetState();
}

class _TableOrdersSheetState extends State<_TableOrdersSheet> {
  late Future<List<OrderModel>> _ordersFuture;
  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _ordersFuture = context.read<TablesProvider>().getTableOrders(widget.initialTable.id);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Consumer<TablesProvider>(
      builder: (context, provider, _) {
        final liveTable = provider.tables.cast<DiningTableModel?>().firstWhere(
              (t) => t?.id == widget.initialTable.id,
              orElse: () => widget.initialTable,
            ) ??
            widget.initialTable;

        return FutureBuilder<List<OrderModel>>(
          future: _ordersFuture,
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
                              color: TablesFloorScreen._getStatusBgColor(liveTable.effectiveStatus, isDark),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: TablesFloorScreen._getStatusBorderColor(liveTable.effectiveStatus, isDark),
                              ),
                            ),
                            child: Text(
                              liveTable.tableCode,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: TablesFloorScreen._getStatusTextColor(liveTable.effectiveStatus, isDark),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${liveTable.area} • ${liveTable.capacity} Seats',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  liveTable.waiterName != null
                                      ? 'Assigned: ${liveTable.waiterName}'
                                      : 'No waiter assigned',
                                  style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Reserved Table Banner in Sheet
                      if (liveTable.isReserved) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withAlpha(isDark ? 35 : 20),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEF4444).withAlpha(150)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444).withAlpha(isDark ? 55 : 35),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.event_seat, color: Color(0xFFEF4444), size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Table ${liveTable.tableCode} Reserved',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFEF4444),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        if (liveTable.reservationCustomer != null &&
                                            liveTable.reservationCustomer!.trim().isNotEmpty)
                                          liveTable.reservationCustomer!.trim(),
                                        if (liveTable.reservationPartySize != null &&
                                            liveTable.reservationPartySize! > 0)
                                          '${liveTable.reservationPartySize} Guests',
                                        if (liveTable.reservationTime != null &&
                                            liveTable.reservationTime!.trim().isNotEmpty)
                                          liveTable.reservationTime!.trim(),
                                      ].isNotEmpty
                                          ? [
                                              if (liveTable.reservationCustomer != null &&
                                                  liveTable.reservationCustomer!.trim().isNotEmpty)
                                                liveTable.reservationCustomer!.trim(),
                                              if (liveTable.reservationPartySize != null &&
                                                  liveTable.reservationPartySize! > 0)
                                                '${liveTable.reservationPartySize} Guests',
                                              if (liveTable.reservationTime != null &&
                                                  liveTable.reservationTime!.trim().isNotEmpty)
                                                liveTable.reservationTime!.trim(),
                                            ].join(' • ')
                                          : 'Active reservation for this table',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Active Waiter Call Alert if calling
                      if (liveTable.isCalling) ...[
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
                                      liveTable.activeWaiterRequestsCount > 0
                                          ? 'Customer Calling (${liveTable.activeWaiterRequestsCount})'
                                          : 'Customer Calling',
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
                                onPressed: _isActionInProgress
                                    ? null
                                    : () async {
                                        setState(() => _isActionInProgress = true);
                                        await widget.onAttendTable(
                                          liveTable,
                                          onSuccess: () {
                                            if (mounted && Navigator.canPop(context)) {
                                              Navigator.pop(context);
                                            }
                                          },
                                        );
                                        if (mounted) {
                                          setState(() => _isActionInProgress = false);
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
                      if (liveTable.hasReadyFood) ...[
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
                                      liveTable.readyRoundsCount > 0
                                          ? 'Food Ready to Serve (${liveTable.readyRoundsCount} round${liveTable.readyRoundsCount > 1 ? 's' : ''})'
                                          : 'Food Ready to Serve',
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
                                onPressed: _isActionInProgress
                                    ? null
                                    : () async {
                                        setState(() => _isActionInProgress = true);
                                        await widget.onServeTable(
                                          liveTable,
                                          onSuccess: () {
                                            if (mounted && Navigator.canPop(context)) {
                                              Navigator.pop(context);
                                            }
                                          },
                                        );
                                        if (mounted) {
                                          setState(() => _isActionInProgress = false);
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
                      if (liveTable.hasNewOrder) ...[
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
                                      liveTable.pendingConfirmationsCount > 0
                                          ? 'New Order Round (${liveTable.pendingConfirmationsCount})'
                                          : 'New Order Round',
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
                                  Navigator.pop(context);
                                  widget.onOpenReview(liveTable);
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
                      if (liveTable.hasBillRequested) ...[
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
                                  Navigator.pop(context);
                                  Navigator.push(
                                    widget.parentContext,
                                    MaterialPageRoute(
                                      builder: (_) => BillScreen(orderId: liveTable.activeOrderId ?? liveTable.id),
                                    ),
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

                      // Quick Action Button Row (Add KOT + Complete Table + Mark Payment Completed)
                      if (liveTable.canCompleteTable)
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      widget.onStartOrder(liveTable);
                                    },
                                    icon: const Icon(Icons.add_shopping_cart, size: 17),
                                    label: const Text('+ Add KOT'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                      foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 13),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _isActionInProgress
                                        ? null
                                        : () async {
                                            setState(() => _isActionInProgress = true);
                                            await widget.onCompleteTable(
                                              liveTable,
                                              onSuccess: () {
                                                if (mounted && Navigator.canPop(context)) {
                                                  Navigator.pop(context);
                                                }
                                              },
                                            );
                                            if (mounted) {
                                              setState(() => _isActionInProgress = false);
                                            }
                                          },
                                    icon: const Icon(Icons.task_alt, size: 17),
                                    label: const Text('Complete'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 13),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _isActionInProgress
                                    ? null
                                    : () async {
                                        setState(() => _isActionInProgress = true);
                                        await widget.onMarkPaymentCompleted(
                                          liveTable,
                                          onSuccess: () {
                                            if (mounted && Navigator.canPop(context)) {
                                              Navigator.pop(context);
                                            }
                                          },
                                        );
                                        if (mounted) {
                                          setState(() => _isActionInProgress = false);
                                        }
                                      },
                                icon: const Icon(Icons.verified_outlined, size: 17),
                                label: const Text('Mark Payment as Completed'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF059669),
                                  side: const BorderSide(color: Color(0xFF059669), width: 1.5),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              widget.onStartOrder(liveTable);
                            },
                            icon: const Icon(Icons.add_shopping_cart, size: 18),
                            label: Text(liveTable.isOccupied ? '+ Add KOT' : 'Start Order'),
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
                                          Text(
                                            '${StorageService.instance.currencySymbol}${it.subtotal.toStringAsFixed(2)}',
                                            style: TextStyle(fontSize: 13, color: context.textSecondaryColor),
                                          ),
                                        ],
                                      ),
                                    )),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.end,
                                  children: [
                                    if (ord.isWaitingConfirmation || ord.isPendingAcceptance)
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          widget.onOpenReview(liveTable);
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
                                        onPressed: _isActionInProgress
                                            ? null
                                            : () async {
                                                setState(() => _isActionInProgress = true);
                                                await widget.onServeTable(
                                                  liveTable,
                                                  specificOrderId: ord.id,
                                                  successSubject: 'Order ${ord.orderNumber}',
                                                  onSuccess: () {
                                                    if (mounted && Navigator.canPop(context)) {
                                                      Navigator.pop(context);
                                                    }
                                                  },
                                                );
                                                if (mounted) {
                                                  setState(() => _isActionInProgress = false);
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
                                      )
                                    else if (ord.isServed) ...[
                                      if (!ord.isPaid)
                                        ElevatedButton.icon(
                                          onPressed: _isActionInProgress
                                              ? null
                                              : () async {
                                                  setState(() => _isActionInProgress = true);
                                                  await widget.onMarkPaymentCompleted(
                                                    liveTable,
                                                    specificOrderId: ord.id,
                                                    successSubject: 'Order ${ord.orderNumber}',
                                                    onSuccess: () {
                                                      if (mounted && Navigator.canPop(context)) {
                                                        Navigator.pop(context);
                                                      }
                                                    },
                                                  );
                                                  if (mounted) {
                                                    setState(() => _isActionInProgress = false);
                                                  }
                                                },
                                          icon: const Icon(Icons.verified_outlined, size: 14),
                                          label: const Text('Mark Paid', style: TextStyle(fontSize: 12)),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF059669),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                        ),
                                      ElevatedButton.icon(
                                        onPressed: _isActionInProgress
                                            ? null
                                            : () async {
                                                setState(() => _isActionInProgress = true);
                                                await widget.onCompleteTable(
                                                  liveTable,
                                                  specificOrderId: ord.id,
                                                  successSubject: 'Order ${ord.orderNumber}',
                                                  onSuccess: () {
                                                    if (mounted && Navigator.canPop(context)) {
                                                      Navigator.pop(context);
                                                    }
                                                  },
                                                );
                                                if (mounted) {
                                                  setState(() => _isActionInProgress = false);
                                                }
                                              },
                                        icon: const Icon(Icons.task_alt, size: 14),
                                        label: const Text('Complete', style: TextStyle(fontSize: 12)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF059669),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                      ),
                                    ],
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.pop(context);
                                        Navigator.push(
                                          widget.parentContext,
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
                                        Navigator.pop(context);
                                        widget.onStartOrder(liveTable, specificOrderId: ord.id);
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
}
