import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../models/pending_confirmation_model.dart';
import '../../models/order_model.dart';
import '../../providers/live_operations_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/tables_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/pulsing_badge.dart';
import '../../widgets/confirm_kot_sheet.dart';
import '../orders/bill_screen.dart';

enum LiveOpFilter { all, readyToServe, confirmOrder, waiterCalls, billRequests, history }

enum ActionQueueType { foodReady, confirmOrder, waiterCall, billRequest }

class PriorityActionItem {
  final String id;
  final ActionQueueType type;
  final String tableCode;
  final int? tableId;
  final int? orderId;
  final int? kotId;
  final int? requestId;
  final String title;
  final String subtitle;
  final String? note;
  final DateTime createdAt;
  final List<PendingConfirmationItem>? pendingItems;
  final List<String>? readyItems;
  final String? guestNotes;
  final dynamic raw;

  PriorityActionItem({
    required this.id,
    required this.type,
    required this.tableCode,
    this.tableId,
    this.orderId,
    this.kotId,
    this.requestId,
    required this.title,
    required this.subtitle,
    this.note,
    required this.createdAt,
    this.pendingItems,
    this.readyItems,
    this.guestNotes,
    this.raw,
  });

  Duration get waitingDuration => DateTime.now().difference(createdAt);

  String get timeAgoDisplay {
    final diff = waitingDuration;
    if (diff.inSeconds < 45) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }
    return '${diff.inDays}d ago';
  }
}

class LiveOperationsScreen extends StatefulWidget {
  final bool isEmbeddedTab;
  final LiveOpFilter initialFilter;

  const LiveOperationsScreen({
    super.key,
    this.isEmbeddedTab = false,
    this.initialFilter = LiveOpFilter.all,
  });

  @override
  State<LiveOperationsScreen> createState() => _LiveOperationsScreenState();
}

class _LiveOperationsScreenState extends State<LiveOperationsScreen> {
  late LiveOpFilter _selectedFilter;
  Timer? _liveTicker;
  List<PendingConfirmationModel> _pendingConfirmations = [];
  final Map<String, bool> _expandedItemCards = {};
  final Set<String> _servingActionKeys = {};

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.initialFilter;
    _liveTicker = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadPendingConfirmations();
      if (!widget.isEmbeddedTab) {
        try {
          context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
        } catch (_) {}
      }
    });
  }

  @override
  void dispose() {
    _liveTicker?.cancel();
    _liveTicker = null;
    super.dispose();
  }

  Future<void> _loadPendingConfirmations() async {
    try {
      final list = await context.read<TablesProvider>().getPendingConfirmations();
      if (mounted) {
        setState(() {
          _pendingConfirmations = list;
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    final futures = <Future>[];
    futures.add(_loadPendingConfirmations());
    try {
      futures.add(context.read<LiveOperationsProvider>().fetchSummary(isSilent: false));
    } catch (_) {}
    try {
      futures.add(context.read<WaiterRequestsProvider>().fetchRequests(isSilent: false));
    } catch (_) {}
    try {
      futures.add(context.read<TablesProvider>().fetchTables());
    } catch (_) {}
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  List<PriorityActionItem> _buildPriorityQueue({
    required LiveOperationsProvider liveOps,
    required WaiterRequestsProvider reqProvider,
    required List<OrderModel> orders,
  }) {
    final items = <PriorityActionItem>[];
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);

    // 1. Food Ready Items (scoped strictly to logged-in waiter or unassigned floor rounds if waiter has none assigned)
    for (final r in liveOps.readyToServeList) {
      if (myWaiterId != null &&
          !ApiClient.isOrderBelongingToWaiter(r.orderId, myWaiterId, tableId: r.tableId, allowUnassigned: !hasAssigned)) {
        continue;
      }

      // Find ready items summary from matching order
      List<String>? readyItemSummaries;
      final matchedOrder = orders.cast<OrderModel?>().firstWhere(
            (o) => o?.id == r.orderId,
            orElse: () => null,
          );
      if (matchedOrder != null && matchedOrder.items.isNotEmpty) {
        readyItemSummaries = matchedOrder.items.map((i) => '${i.quantity}x ${i.name}').toList();
      }

      items.add(
        PriorityActionItem(
          id: 'ready_${r.kotId}',
          type: ActionQueueType.foodReady,
          tableCode: r.tableCode,
          tableId: r.tableId,
          orderId: r.orderId,
          kotId: r.kotId,
          title: 'Food Ready to Serve',
          subtitle: 'KOT #${r.kotId} • Order #${r.orderId} • Prepared by kitchen',
          createdAt: r.receivedAt,
          readyItems: readyItemSummaries,
          raw: r,
        ),
      );
    }

    final addedKotIds = items.map((i) => i.kotId).whereType<int>().toSet();
    final addedOrderIds = items.map((i) => i.orderId).whereType<int>().toSet();

    // 1b. Additional Food Ready Items from orders
    for (final ord in orders.where((o) => o.isReadyToServe)) {
      if (addedOrderIds.contains(ord.id)) continue;
      if (myWaiterId != null) {
        if (ord.waiterId != null && ord.waiterId != myWaiterId) continue;
        if (ord.waiterId == null &&
            !ApiClient.isOrderBelongingToWaiter(ord.id, myWaiterId, tableId: ord.tableId, allowUnassigned: !hasAssigned)) {
          continue;
        }
      }
      items.add(
        PriorityActionItem(
          id: 'ready_ord_${ord.id}',
          type: ActionQueueType.foodReady,
          tableCode: ord.tableNumber,
          tableId: ord.tableId,
          orderId: ord.id,
          title: 'Food Ready to Serve',
          subtitle: '${ord.orderNumber} • Prepared by kitchen',
          createdAt: ord.createdAt,
          readyItems: ord.items.map((i) => '${i.quantity}x ${i.name}').toList(),
          raw: ord,
        ),
      );
      addedOrderIds.add(ord.id);
    }

    // 2. Needs Confirmation Items (scoped strictly to logged-in waiter or unassigned table rounds)
    for (final c in liveOps.needsConfirmationList) {
      final tableUnassigned = c.tableId > 0 &&
          ApiClient.getWaiterForTable(c.tableId) == null &&
          ApiClient.getBackupWaiterForTable(c.tableId) == null;
      if (myWaiterId != null &&
          !ApiClient.isOrderBelongingToWaiter(c.orderId, myWaiterId, tableId: c.tableId, allowUnassigned: !hasAssigned || tableUnassigned)) {
        continue;
      }

      // Find matching rich confirmation details
      final matchedPending = _pendingConfirmations.cast<PendingConfirmationModel?>().firstWhere(
            (p) => p?.kotId == c.kotId || p?.orderId == c.orderId || p?.id == c.kotId,
            orElse: () => null,
          );

      List<PendingConfirmationItem>? pendingItems = matchedPending?.items;
      if (pendingItems == null || pendingItems.isEmpty) {
        final matchedOrder = orders.cast<OrderModel?>().firstWhere(
              (o) => o?.id == c.orderId,
              orElse: () => null,
            );
        if (matchedOrder != null && matchedOrder.items.isNotEmpty) {
          pendingItems = matchedOrder.items
              .map((i) => PendingConfirmationItem(
                    id: i.id,
                    name: i.name,
                    quantity: i.quantity,
                    price: i.price,
                    notes: i.notes,
                    variation: i.variation,
                    modifiers: i.modifiers,
                  ))
              .toList();
        }
      }

      items.add(
        PriorityActionItem(
          id: 'conf_${c.kotId}',
          type: ActionQueueType.confirmOrder,
          tableCode: c.tableCode,
          tableId: c.tableId,
          orderId: c.orderId,
          kotId: c.kotId,
          title: 'Guest Order Round Confirmation',
          subtitle: 'KOT #${c.kotId} • Order #${c.orderId} • Placed via table QR',
          createdAt: c.receivedAt.subtract(Duration(seconds: c.waitingSeconds)),
          pendingItems: pendingItems,
          guestNotes: matchedPending?.guestNotes,
          raw: c,
        ),
      );
      addedKotIds.add(c.kotId);
      if (c.orderId > 0) addedOrderIds.add(c.orderId);
    }

    // 2b. Pending Confirmations from direct endpoint
    for (final p in _pendingConfirmations.where((p) => p.isWaitingConfirmation)) {
      final pKotId = p.kotId > 0 ? p.kotId : p.id;
      if (addedKotIds.contains(pKotId) || (p.orderId > 0 && addedOrderIds.contains(p.orderId))) {
        continue;
      }
      final tableUnassigned = p.tableId > 0 &&
          ApiClient.getWaiterForTable(p.tableId) == null &&
          ApiClient.getBackupWaiterForTable(p.tableId) == null;
      if (myWaiterId != null &&
          !ApiClient.isOrderBelongingToWaiter(p.orderId, myWaiterId, tableId: p.tableId, allowUnassigned: !hasAssigned || tableUnassigned)) {
        continue;
      }

      items.add(
        PriorityActionItem(
          id: 'conf_p_$pKotId',
          type: ActionQueueType.confirmOrder,
          tableCode: p.tableNumber,
          tableId: p.tableId,
          orderId: p.orderId,
          kotId: pKotId,
          title: 'Guest Order Round Confirmation',
          subtitle: '${p.kotNumber} • ${p.orderNumber} • Placed via table QR',
          createdAt: p.createdAt,
          pendingItems: p.items,
          guestNotes: p.guestNotes,
          raw: p,
        ),
      );
      addedKotIds.add(pKotId);
      if (p.orderId > 0) addedOrderIds.add(p.orderId);
    }

    // 2c. Additional orders waiting for confirmation from ordersProvider
    for (final ord in orders.where((o) => o.isWaitingConfirmation)) {
      if (addedOrderIds.contains(ord.id)) continue;
      if (myWaiterId != null) {
        if (ord.waiterId != null && ord.waiterId != myWaiterId) continue;
        if (ord.waiterId == null &&
            !ApiClient.isOrderBelongingToWaiter(ord.id, myWaiterId, tableId: ord.tableId, allowUnassigned: !hasAssigned)) {
          continue;
        }
      }
      items.add(
        PriorityActionItem(
          id: 'conf_ord_${ord.id}',
          type: ActionQueueType.confirmOrder,
          tableCode: ord.tableNumber,
          tableId: ord.tableId,
          orderId: ord.id,
          title: 'Guest Order Confirmation',
          subtitle: '${ord.orderNumber} • Placed by guest • Needs confirmation',
          createdAt: ord.createdAt,
          pendingItems: ord.items
              .map((i) => PendingConfirmationItem(
                    id: i.id,
                    name: i.name,
                    quantity: i.quantity,
                    price: i.price,
                    notes: i.notes,
                    variation: i.variation,
                    modifiers: i.modifiers,
                  ))
              .toList(),
          guestNotes: ord.notes,
          raw: ord,
        ),
      );
      addedOrderIds.add(ord.id);
    }

    // 2d. New orders needing waiter acceptance
    for (final ord in orders.where((o) => o.isPendingAcceptance)) {
      if (addedOrderIds.contains(ord.id)) continue;
      if (myWaiterId != null) {
        if (ord.waiterId != null && ord.waiterId != myWaiterId) continue;
        if (ord.waiterId == null &&
            !ApiClient.isOrderBelongingToWaiter(ord.id, myWaiterId, tableId: ord.tableId, allowUnassigned: !hasAssigned)) {
          continue;
        }
      }
      items.add(
        PriorityActionItem(
          id: 'assign_ord_${ord.id}',
          type: ActionQueueType.confirmOrder,
          tableCode: ord.tableNumber,
          tableId: ord.tableId,
          orderId: ord.id,
          title: 'New Order Assignment',
          subtitle: '${ord.orderNumber} • ${ord.guestCount} Guests • Needs Acceptance',
          createdAt: ord.createdAt,
          pendingItems: ord.items
              .map((i) => PendingConfirmationItem(
                    id: i.id,
                    name: i.name,
                    quantity: i.quantity,
                    price: i.price,
                    notes: i.notes,
                    variation: i.variation,
                    modifiers: i.modifiers,
                  ))
              .toList(),
          guestNotes: ord.notes,
          raw: ord,
        ),
      );
      addedOrderIds.add(ord.id);
    }

    // 3. Pending Waiter Assistance & Bill Requests (scoped to this waiter's assigned tables or unassigned if none assigned)
    for (final req in reqProvider.requests.where((r) => r.isPending)) {
      if (myWaiterId != null) {
        if (req.waiterId != null && req.waiterId != myWaiterId) continue;
        final tblWid = ApiClient.getWaiterForTable(req.tableId);
        final tblBwid = ApiClient.getBackupWaiterForTable(req.tableId);
        if (tblWid != null && tblWid != myWaiterId && tblBwid != myWaiterId) continue;
        if (tblWid == null && hasAssigned) continue;
      }

      if (req.type.toLowerCase() == 'bill') {
        items.add(
          PriorityActionItem(
            id: 'bill_${req.id}',
            type: ActionQueueType.billRequest,
            tableCode: req.tableNumber,
            tableId: req.tableId,
            requestId: req.id,
            title: 'Bill Requested',
            subtitle: req.note?.isNotEmpty == true
                ? req.note!
                : 'Guest requested bill settlement at Table ${req.tableNumber}',
            note: req.note,
            createdAt: req.createdAt,
            raw: req,
          ),
        );
      } else {
        items.add(
          PriorityActionItem(
            id: 'call_${req.id}',
            type: ActionQueueType.waiterCall,
            tableCode: req.tableNumber,
            tableId: req.tableId,
            requestId: req.id,
            title: req.typeLabel,
            subtitle: req.note?.isNotEmpty == true
                ? req.note!
                : 'Customer requested assistance at Table ${req.tableNumber}',
            note: req.note,
            createdAt: req.createdAt,
            raw: req,
          ),
        );
      }
    }

    // Sort: Longest-waiting first (oldest createdAt first)
    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    LiveOperationsProvider liveOps;
    try {
      liveOps = context.watch<LiveOperationsProvider>();
    } catch (_) {
      liveOps = LiveOperationsProvider(autoLoad: false);
    }

    WaiterRequestsProvider reqProvider;
    try {
      reqProvider = context.watch<WaiterRequestsProvider>();
    } catch (_) {
      reqProvider = WaiterRequestsProvider(autoLoad: false);
    }
    OrdersProvider ordersProvider;
    try {
      ordersProvider = context.watch<OrdersProvider>();
    } catch (_) {
      ordersProvider = OrdersProvider(autoLoad: false);
    }
    final isDark = context.isDarkMode;

    final allPriorityItems = _buildPriorityQueue(
      liveOps: liveOps,
      reqProvider: reqProvider,
      orders: ordersProvider.orders,
    );
    final foodReadyItems = allPriorityItems.where((i) => i.type == ActionQueueType.foodReady).toList();
    final confirmOrderItems = allPriorityItems.where((i) => i.type == ActionQueueType.confirmOrder).toList();
    final waiterCallItems = allPriorityItems.where((i) => i.type == ActionQueueType.waiterCall).toList();
    final billRequestItems = allPriorityItems.where((i) => i.type == ActionQueueType.billRequest).toList();
    final notifHistory = liveOps.notifications;

    final content = Column(
      children: [
        // KPI Metric Cards Row (Matches Bhojify Web Live Operations Bar)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            border: Border(bottom: BorderSide(color: context.cardBorderColor)),
          ),
          child: Row(
            children: [
              _buildKpiCard(
                context: context,
                label: 'Food Ready',
                count: foodReadyItems.length,
                icon: Icons.room_service,
                color: const Color(0xFF0D9488),
                isSelected: _selectedFilter == LiveOpFilter.readyToServe,
                onTap: () => setState(() => _selectedFilter = LiveOpFilter.readyToServe),
              ),
              const SizedBox(width: 8),
              _buildKpiCard(
                context: context,
                label: 'Confirm KOT',
                count: confirmOrderItems.length,
                icon: Icons.flash_on,
                color: const Color(0xFFF59E0B),
                isSelected: _selectedFilter == LiveOpFilter.confirmOrder,
                onTap: () => setState(() => _selectedFilter = LiveOpFilter.confirmOrder),
              ),
              const SizedBox(width: 8),
              _buildKpiCard(
                context: context,
                label: 'Table Calls',
                count: waiterCallItems.length,
                icon: Icons.notifications_active,
                color: AppColors.statusCalling,
                isSelected: _selectedFilter == LiveOpFilter.waiterCalls,
                onTap: () => setState(() => _selectedFilter = LiveOpFilter.waiterCalls),
              ),
              const SizedBox(width: 8),
              _buildKpiCard(
                context: context,
                label: 'Bill Due',
                count: billRequestItems.length,
                icon: Icons.receipt_long,
                color: const Color(0xFFEAB308),
                isSelected: _selectedFilter == LiveOpFilter.billRequests,
                onTap: () => setState(() => _selectedFilter = LiveOpFilter.billRequests),
              ),
            ],
          ),
        ),

        // Filter Pills Row
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: context.surfaceColor,
            border: Border(bottom: BorderSide(color: context.cardBorderColor)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                _buildFilterChip(
                  context: context,
                  label: 'All (${allPriorityItems.length})',
                  isSelected: _selectedFilter == LiveOpFilter.all,
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.all),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context: context,
                  label: 'Food Ready (${foodReadyItems.length})',
                  isSelected: _selectedFilter == LiveOpFilter.readyToServe,
                  badgeColor: const Color(0xFF0D9488),
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.readyToServe),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context: context,
                  label: 'Confirm Order (${confirmOrderItems.length})',
                  isSelected: _selectedFilter == LiveOpFilter.confirmOrder,
                  badgeColor: const Color(0xFFF59E0B),
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.confirmOrder),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context: context,
                  label: 'Waiter Calls (${waiterCallItems.length})',
                  isSelected: _selectedFilter == LiveOpFilter.waiterCalls,
                  badgeColor: AppColors.statusCalling,
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.waiterCalls),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context: context,
                  label: 'Bill Requests (${billRequestItems.length})',
                  isSelected: _selectedFilter == LiveOpFilter.billRequests,
                  badgeColor: const Color(0xFFEAB308),
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.billRequests),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context: context,
                  label: 'History (${notifHistory.length})',
                  isSelected: _selectedFilter == LiveOpFilter.history,
                  onTap: () => setState(() => _selectedFilter = LiveOpFilter.history),
                ),
              ],
            ),
          ),
        ),

        // Main Queue List
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshAll,
            child: _buildQueueBody(
              context: context,
              liveOps: liveOps,
              reqProvider: reqProvider,
              allPriorityItems: allPriorityItems,
              foodReadyItems: foodReadyItems,
              confirmOrderItems: confirmOrderItems,
              waiterCallItems: waiterCallItems,
              billRequestItems: billRequestItems,
              notifHistory: notifHistory,
            ),
          ),
        ),
      ],
    );

    if (widget.isEmbeddedTab) {
      return Scaffold(
        backgroundColor: context.scaffoldBg,
        body: content,
      );
    }

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: context.cardBorderColor, height: 1),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF0D9488).withAlpha(120)),
              ),
              child: const Icon(Icons.bolt, color: Color(0xFF0D9488), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live Operations',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  Text(
                    'Alerts & priority action queue',
                    style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: liveOps.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, size: 20),
            tooltip: 'Refresh Operations',
            onPressed: _refreshAll,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (val) {
              if (val == 'mark_read') {
                liveOps.markAllRead();
              } else if (val == 'clear_completed') {
                liveOps.clearAllCompleted();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'mark_read', child: Text('Mark all as read')),
              const PopupMenuItem(value: 'clear_completed', child: Text('Clear completed alerts')),
            ],
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildQueueBody({
    required BuildContext context,
    required LiveOperationsProvider liveOps,
    required WaiterRequestsProvider reqProvider,
    required List<PriorityActionItem> allPriorityItems,
    required List<PriorityActionItem> foodReadyItems,
    required List<PriorityActionItem> confirmOrderItems,
    required List<PriorityActionItem> waiterCallItems,
    required List<PriorityActionItem> billRequestItems,
    required List<LiveOpNotification> notifHistory,
  }) {
    switch (_selectedFilter) {
      case LiveOpFilter.readyToServe:
        if (foodReadyItems.isEmpty) {
          return const EmptyStateView(
            icon: Icons.room_service,
            title: 'No Food Ready to Serve',
            description: 'All prepared kitchen rounds have been served to guests.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: foodReadyItems.length,
          itemBuilder: (context, idx) => _buildPriorityCard(context, foodReadyItems[idx], liveOps, reqProvider),
        );

      case LiveOpFilter.confirmOrder:
        if (confirmOrderItems.isEmpty) {
          return const EmptyStateView(
            icon: Icons.flash_on,
            title: 'No Pending Confirmations',
            description: 'All guest order rounds have been confirmed or rejected.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: confirmOrderItems.length,
          itemBuilder: (context, idx) => _buildPriorityCard(context, confirmOrderItems[idx], liveOps, reqProvider),
        );

      case LiveOpFilter.waiterCalls:
        if (waiterCallItems.isEmpty) {
          return const EmptyStateView(
            icon: Icons.notifications_none,
            title: 'No Active Waiter Calls',
            description: 'No tables currently requesting assistance.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: waiterCallItems.length,
          itemBuilder: (context, idx) => _buildPriorityCard(context, waiterCallItems[idx], liveOps, reqProvider),
        );

      case LiveOpFilter.billRequests:
        if (billRequestItems.isEmpty) {
          return const EmptyStateView(
            icon: Icons.receipt_long,
            title: 'No Bill Requests',
            description: 'No tables currently requesting bill settlement.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: billRequestItems.length,
          itemBuilder: (context, idx) => _buildPriorityCard(context, billRequestItems[idx], liveOps, reqProvider),
        );

      case LiveOpFilter.history:
        if (notifHistory.isEmpty) {
          return const EmptyStateView(
            icon: Icons.notifications_none,
            title: 'No Notification History',
            description: 'Incoming live notifications will appear here for easy reference.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: notifHistory.length,
          itemBuilder: (context, idx) => _buildNotificationHistoryCard(context, notifHistory[idx], liveOps),
        );

      case LiveOpFilter.all:
        if (allPriorityItems.isEmpty) {
          return const EmptyStateView(
            icon: Icons.done_all,
            title: 'Action Queue Clear!',
            description: 'No pending food ready, order confirmations, waiter calls, or bills.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          itemCount: allPriorityItems.length,
          itemBuilder: (context, idx) => _buildPriorityCard(context, allPriorityItems[idx], liveOps, reqProvider),
        );
    }
  }

  /// Unified Priority Card for Action Queue
  Widget _buildPriorityCard(
    BuildContext context,
    PriorityActionItem item,
    LiveOperationsProvider liveOps,
    WaiterRequestsProvider reqProvider,
  ) {
    final isDark = context.isDarkMode;

    Color accentColor;
    String badgeText;
    IconData icon;

    final isOrderAssignment = item.raw is OrderModel && (item.raw as OrderModel).isPendingAcceptance;

    switch (item.type) {
      case ActionQueueType.foodReady:
        accentColor = const Color(0xFF0D9488);
        badgeText = 'FOOD READY';
        icon = Icons.room_service;
        break;
      case ActionQueueType.confirmOrder:
        accentColor = const Color(0xFFF59E0B);
        badgeText = isOrderAssignment ? 'NEW ORDER' : 'CONFIRM KOT';
        icon = isOrderAssignment ? Icons.assignment_outlined : Icons.flash_on;
        break;
      case ActionQueueType.waiterCall:
        accentColor = AppColors.statusCalling;
        badgeText = 'WAITER CALL';
        icon = Icons.notifications_active;
        break;
      case ActionQueueType.billRequest:
        accentColor = const Color(0xFFEAB308);
        badgeText = 'BILL DUE';
        icon = Icons.receipt_long;
        break;
    }

    final isUrgent = item.waitingDuration.inMinutes >= 5;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withAlpha(isDark ? 160 : 120),
          width: isUrgent ? 2.0 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withAlpha(isDark ? 30 : 15),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Table Code + Type Badge + Elapsed Timer
            Row(
              children: [
                PulsingBadge(
                  isPulsing: item.type == ActionQueueType.foodReady ||
                      item.type == ActionQueueType.waiterCall ||
                      isOrderAssignment,
                  pulseColor: accentColor,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: accentColor.withAlpha(isDark ? 40 : 25),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: accentColor),
                    ),
                    child: Text(
                      item.tableCode.isNotEmpty ? item.tableCode : 'Table',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: accentColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: accentColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(icon, size: 10, color: Colors.white),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      badgeText,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.3,
                                        color: Colors.white,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Live Elapsed Time Card (Same colour as table number card)
                          _buildTimeCard(item, accentColor, isDark),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        item.subtitle,
                        style: TextStyle(fontSize: 11.5, color: context.textSecondaryColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Content Details: Ready items, Round items, or Request notes
            if (item.type == ActionQueueType.foodReady && item.readyItems != null && item.readyItems!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildReadyItemsSection(context, item, isDark),
            ],

            if (item.type == ActionQueueType.confirmOrder && item.pendingItems != null && item.pendingItems!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildOrderItemsSection(context, item, isOrderAssignment, isDark),
            ],

            if ((item.type == ActionQueueType.waiterCall || item.type == ActionQueueType.billRequest) &&
                item.note != null &&
                item.note!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? context.surfaceColor : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.cardBorderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.notes, size: 13, color: context.textSecondaryColor),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.note!,
                        style: TextStyle(fontSize: 11, color: context.textPrimaryColor, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            Divider(color: context.cardBorderColor, height: 1),
            const SizedBox(height: 10),

            // Action Buttons Row Tailored to Each Type
            _buildActionButtons(context, item, accentColor, liveOps, reqProvider),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeCard(PriorityActionItem item, Color tableCardColor, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: tableCardColor.withAlpha(isDark ? 40 : 25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tableCardColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 11.5, color: tableCardColor),
          const SizedBox(width: 3.5),
          Text(
            item.timeAgoDisplay,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: tableCardColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadyItemsSection(BuildContext context, PriorityActionItem item, bool isDark) {
    final isExpanded = _expandedItemCards[item.id] ?? true;
    const accentColor = Color(0xFF0D9488);
    final count = item.readyItems!.length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: accentColor.withAlpha(isDark ? 30 : 15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _expandedItemCards[item.id] = !isExpanded;
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.room_service, size: 13, color: accentColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'READY KOT ITEMS ($count)',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                        color: accentColor,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: accentColor.withAlpha(isDark ? 50 : 25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accentColor.withAlpha(90)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isExpanded ? 'Hide' : 'Show',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accentColor),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          size: 14,
                          color: accentColor,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.only(left: 10, right: 10, bottom: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: item.readyItems!.map((it) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF134E4A) : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: accentColor.withAlpha(120)),
                  ),
                  child: Text(
                    it,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF0F766E),
                    ),
                  ),
                )).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOrderItemsSection(
    BuildContext context,
    PriorityActionItem item,
    bool isOrderAssignment,
    bool isDark,
  ) {
    final isExpanded = _expandedItemCards[item.id] ?? true;
    final itemsCount = item.pendingItems!.length;

    // Light Purple Theme matching the translucent light card style of all other cards on screen
    const purpleColor = Color(0xFF8B5CF6); // Soft light purple / violet
    final purpleText = isDark ? const Color(0xFFDDD6FE) : const Color(0xFF7C3AED);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: purpleColor.withAlpha(isDark ? 30 : 15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: purpleColor.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toggle Header Row
          InkWell(
            onTap: () {
              setState(() {
                _expandedItemCards[item.id] = !isExpanded;
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.receipt_long, size: 14, color: purpleText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isOrderAssignment
                          ? 'ORDER ITEMS ($itemsCount)'
                          : 'ROUND ITEMS ($itemsCount)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                        color: purpleText,
                      ),
                    ),
                  ),
                  // Toggle Button Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: purpleColor.withAlpha(isDark ? 50 : 25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: purpleColor.withAlpha(90)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isExpanded ? 'Hide' : 'Show',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: purpleText,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          size: 14,
                          color: purpleText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Items List (Expanded) or Summary (Collapsed)
          if (!isExpanded)
            Padding(
              padding: const EdgeInsets.only(left: 10, right: 10, bottom: 8),
              child: Text(
                '${item.pendingItems!.map((e) => "${e.quantity}x ${e.name}").take(3).join(", ")}${itemsCount > 3 ? " +${itemsCount - 3} more" : ""}',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: purpleText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          else ...[
            Divider(height: 1, indent: 10, endIndent: 10, color: purpleColor.withAlpha(isDark ? 60 : 40)),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...item.pendingItems!.map((pi) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: purpleColor.withAlpha(isDark ? 50 : 25),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${pi.quantity}x',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: purpleText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      pi.name,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                  ),
                                  if (pi.variation != null && pi.variation!.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF3B0764) : Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: purpleColor.withAlpha(isDark ? 90 : 60)),
                                      ),
                                      child: Text(
                                        pi.variation!,
                                        style: TextStyle(fontSize: 10.5, color: purpleText, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (pi.modifiers.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 2,
                                  children: pi.modifiers.map((m) => Text(
                                    '+ $m',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: purpleText,
                                    ),
                                  )).toList(),
                                ),
                              ],
                              if (pi.notes != null && pi.notes!.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Item note: ${pi.notes}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: purpleText,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  )),
                  if (item.guestNotes != null && item.guestNotes!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF27273A) : Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: purpleColor.withAlpha(isDark ? 100 : 70)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.mode_comment_outlined, size: 12, color: purpleText),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              isOrderAssignment
                                  ? 'Special instructions: "${item.guestNotes}"'
                                  : 'Guest note: "${item.guestNotes}"',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: purpleText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context,
    PriorityActionItem item,
    Color accentColor,
    LiveOperationsProvider liveOps,
    WaiterRequestsProvider reqProvider,
  ) {
    final isDark = context.isDarkMode;

    switch (item.type) {
      case ActionQueueType.foodReady:
        final isServing = _servingActionKeys.contains(item.id) ||
            (item.kotId != null && item.kotId! > 0 && liveOps.isServingKot(item.kotId!));
        return SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            onPressed: isServing
                ? null
                : () async {
                    final kotId = item.kotId ?? 0;
                    final orderId = item.orderId ?? item.tableId ?? 0;
                    setState(() => _servingActionKeys.add(item.id));
                    final ordersProv = context.read<OrdersProvider>();
                    final tablesProv = context.read<TablesProvider>();
                    if (orderId > 0) {
                      ordersProv.optimisticUpdateOrderStatus(orderId, orderStatus: 'served');
                    }
                    bool ok = false;
                    try {
                      if (kotId > 0 && orderId > 0) {
                        ok = await liveOps.markServed(kotId: kotId, orderId: orderId);
                      } else if (orderId > 0) {
                        ok = await tablesProv.markOrderServed(orderId, tableId: item.tableId);
                        if (ok) {
                          liveOps.optimisticMarkServed(orderId: orderId, tableId: item.tableId);
                        }
                      }
                      if (context.mounted) {
                        if (ok) {
                          tablesProv.loadTables(isSilent: true);
                          ordersProv.fetchOrders(isSilent: true);
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('✅ Table ${item.tableCode} food marked as served!'),
                              backgroundColor: const Color(0xFF059669),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        } else {
                          ordersProv.fetchOrders(isSilent: true);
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
                    } finally {
                      if (mounted) {
                        setState(() => _servingActionKeys.remove(item.id));
                      }
                    }
                  },
            icon: isServing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_circle_outline, size: 18),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isServing ? 'Marking Served...' : 'Mark Served to Table',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              elevation: 1,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
        );

      case ActionQueueType.confirmOrder:
        final isOrderAssignment = item.raw is OrderModel && (item.raw as OrderModel).isPendingAcceptance;
        // Same colour as table number card (accentColor)
        final declineTextColor = accentColor;
        final declineBgColor = accentColor.withAlpha(isDark ? 40 : 25);
        final declineBorderColor = accentColor;

        if (isOrderAssignment) {
          final ord = item.raw as OrderModel;
          return Row(
            children: [
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await context.read<OrdersProvider>().declineOrder(ord.uuid);
                      if (context.mounted) {
                        context.read<OrdersProvider>().fetchOrders(isSilent: true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Order ${ord.orderNumber} declined'),
                            backgroundColor: accentColor,
                          ),
                        );
                      }
                    },
                    icon: Icon(Icons.close_rounded, size: 16, color: declineTextColor),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Decline',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: declineTextColor),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: declineTextColor,
                      backgroundColor: declineBgColor,
                      side: BorderSide(color: declineBorderColor, width: 1.5),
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
                    onPressed: () async {
                      final ok = await context.read<OrdersProvider>().acceptOrder(ord.uuid);
                      if (context.mounted && ok) {
                        context.read<OrdersProvider>().fetchOrders(isSilent: true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('✅ Order ${ord.orderNumber} accepted!'),
                            backgroundColor: const Color(0xFF059669),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Accept Order',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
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
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () => _showRejectDialog(item, accentColor),
                  icon: Icon(Icons.close_rounded, size: 16, color: declineTextColor),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Decline',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: declineTextColor),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: declineTextColor,
                    backgroundColor: declineBgColor,
                    side: BorderSide(color: declineBorderColor, width: 1.5),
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
                  onPressed: () async {
                    final tablesProv = context.read<TablesProvider>();
                    bool ok = false;
                    final kotId = item.kotId ?? 0;
                    if (kotId > 0) {
                      ok = await tablesProv.confirmKot(kotId, orderId: item.orderId);
                    } else if (item.tableId != null) {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => ConfirmKotSheet(specificTableId: item.tableId),
                      );
                      return;
                    }
                    if (context.mounted && ok) {
                      liveOps.fetchSummary(isSilent: true);
                      tablesProv.fetchTables();
                      _loadPendingConfirmations();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('✅ Round confirmed for Table ${item.tableCode}! Sent to kitchen.'),
                          backgroundColor: const Color(0xFF059669),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 17),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Accept Order',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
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
            ),
          ],
        );

      case ActionQueueType.waiterCall:
        return SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton.icon(
            onPressed: () async {
              if (item.requestId != null) {
                await reqProvider.markAttended(item.requestId!);
                if (context.mounted) {
                  context.read<TablesProvider>().fetchTables();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('✅ Table ${item.tableCode} assistance marked as attended!'),
                      backgroundColor: const Color(0xFF059669),
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.check_circle_outline, size: 17),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Mark Attended / Done',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.statusCalling,
              foregroundColor: Colors.white,
              elevation: 1,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
        );

      case ActionQueueType.billRequest:
        return Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    if (item.requestId != null) {
                      await reqProvider.markAttended(item.requestId!);
                      if (context.mounted) {
                        context.read<TablesProvider>().fetchTables();
                      }
                    }
                  },
                  icon: const Icon(Icons.check, size: 16),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Mark Done',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.textSecondaryColor,
                    side: BorderSide(color: context.cardBorderColor),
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
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BillScreen(orderId: item.orderId ?? item.tableId ?? 0),
                      ),
                    );
                  },
                  icon: const Icon(Icons.receipt_long, size: 16),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Settle Bill',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEAB308),
                    foregroundColor: Colors.black,
                    elevation: 1,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  Future<void> _showRejectDialog(PriorityActionItem item, [Color? accentColor]) async {
    final reasonController = TextEditingController();
    final isDark = context.isDarkMode;
    final rejectColor = accentColor ?? const Color(0xFFF59E0B);

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: ctx.surfaceColor,
          title: Text('Decline Order: ${item.tableCode}', style: TextStyle(color: ctx.textPrimaryColor)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.kotId != null && item.kotId! > 0
                      ? 'Declining round KOT #${item.kotId}. Please specify reason for kitchen and guest:'
                      : 'Declining order for ${item.tableCode}. Please specify reason for guest:',
                  style: TextStyle(fontSize: 13, color: ctx.textSecondaryColor),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  autofocus: true,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'e.g., Item out of stock, Customer cancelled...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF27273A) : Colors.grey.shade100,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    'Out of stock',
                    'Kitchen closing',
                    'Customer changed mind',
                    'Duplicate order',
                  ].map((chip) {
                    return ActionChip(
                      label: Text(chip, style: const TextStyle(fontSize: 11)),
                      onPressed: () => reasonController.text = chip,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: rejectColor,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final text = reasonController.text.trim();
                Navigator.pop(ctx, text.isNotEmpty ? text : 'Declined by waiter');
              },
              child: const Text('Decline Order', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );

    if (reason != null && mounted) {
      final tablesProv = context.read<TablesProvider>();
      final liveProv = context.read<LiveOperationsProvider>();
      final messenger = ScaffoldMessenger.of(context);
      final kotId = item.kotId ?? item.orderId ?? 0;
      final ok = await tablesProv.rejectKot(kotId, orderId: item.orderId, reason: reason);
      if (mounted && ok) {
        liveProv.fetchSummary(isSilent: true);
        tablesProv.fetchTables();
        messenger.showSnackBar(
          SnackBar(
            content: Text('❌ Table ${item.tableCode} order declined ($reason)'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  /// History / Notification Log Card
  Widget _buildNotificationHistoryCard(BuildContext context, LiveOpNotification notif, LiveOperationsProvider liveOps) {
    final isDark = context.isDarkMode;

    Color badgeColor;
    IconData icon;
    switch (notif.type) {
      case LiveOpType.foodReady:
        badgeColor = const Color(0xFF0D9488);
        icon = Icons.room_service;
        break;
      case LiveOpType.needsConfirmation:
        badgeColor = const Color(0xFFF59E0B);
        icon = Icons.flash_on;
        break;
      case LiveOpType.callWaiter:
        badgeColor = AppColors.statusCalling;
        icon = Icons.notifications_active;
        break;
      case LiveOpType.requestBill:
        badgeColor = const Color(0xFFEAB308);
        icon = Icons.receipt_long;
        break;
    }

    return Dismissible(
      key: ValueKey(notif.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => liveOps.clearNotification(notif.id),
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: Colors.red.withAlpha(180),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white, size: 20),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: notif.isCompleted
              ? (isDark ? context.surfaceColor.withAlpha(120) : const Color(0xFFF8FAFC))
              : context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: notif.isRead ? context.cardBorderColor : badgeColor.withAlpha(isDark ? 160 : 100),
            width: notif.isRead ? 1 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: badgeColor.withAlpha(isDark ? 40 : 25),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: badgeColor, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notif.title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: notif.isCompleted ? context.textSecondaryColor : context.textPrimaryColor,
                            decoration: notif.isCompleted ? TextDecoration.lineThrough : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (notif.isCompleted)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16A34A).withAlpha(isDark ? 40 : 25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('DONE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF16A34A))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notif.subtitle,
                    style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!notif.isCompleted && notif.type == LiveOpType.foodReady && notif.kotId != null && notif.orderId != null) ...[
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: liveOps.isServingKot(notif.kotId!)
                    ? null
                    : () async {
                        final ordersProv = context.read<OrdersProvider>();
                        final tablesProv = context.read<TablesProvider>();
                        ordersProv.optimisticUpdateOrderStatus(notif.orderId!, orderStatus: 'served');
                        final ok = await liveOps.markServed(kotId: notif.kotId!, orderId: notif.orderId!);
                        if (context.mounted) {
                          if (ok) {
                            tablesProv.loadTables(isSilent: true);
                          }
                          ordersProv.fetchOrders(isSilent: true);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: Text(
                  liveOps.isServingKot(notif.kotId!) ? '...' : 'Serve',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required BuildContext context,
    required String label,
    required int count,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isDark = context.isDarkMode;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withAlpha(isDark ? 45 : 30)
                : context.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : context.cardBorderColor,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 12, color: color),
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: context.textSecondaryColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required BuildContext context,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    Color? badgeColor,
  }) {
    final isDark = context.isDarkMode;
    final primary = isDark ? AppColors.brandBase : AppColors.brandPrimary;
    final activeColor = badgeColor ?? primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withAlpha(isDark ? 55 : 30)
              : (isDark ? context.surfaceColor : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? activeColor : context.cardBorderColor,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badgeColor != null) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? (isDark ? Colors.white : activeColor)
                    : context.textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
