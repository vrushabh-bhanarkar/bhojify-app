import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api/api_client.dart';
import '../core/constants/app_colors.dart';
import '../core/services/storage_service.dart';
import '../models/bill_model.dart';
import '../models/order_model.dart';
import '../models/pending_confirmation_model.dart';
import '../models/table_model.dart';
import '../providers/live_operations_provider.dart';
import '../providers/orders_provider.dart';
import '../providers/tables_provider.dart';
import '../views/orders/bill_screen.dart';
import '../widgets/status_chip.dart';

class _ReviewSheetData {
  final List<PendingConfirmationModel> pendingRounds;
  final List<OrderModel> tableOrders;
  final Map<int, BillModel> orderBills;

  const _ReviewSheetData({
    required this.pendingRounds,
    required this.tableOrders,
    required this.orderBills,
  });

  bool get isEmpty => pendingRounds.isEmpty && tableOrders.isEmpty;
}

class ConfirmKotSheet extends StatefulWidget {
  final int? specificTableId;
  final DiningTableModel? table;
  const ConfirmKotSheet({super.key, this.specificTableId, this.table});

  @override
  State<ConfirmKotSheet> createState() => _ConfirmKotSheetState();
}

class _ConfirmKotSheetState extends State<ConfirmKotSheet> {
  late Future<_ReviewSheetData> _reviewFuture;
  bool _isProcessing = false;
  final Map<int, String> _orderUuidsByOrderId = {};
  final Set<int> _acceptanceOrderIds = {};
  int _lastLoadedPendingCount = 0;

  static const _reviewableStatuses = {
    'waiting_for_confirmation',
    'waiting confirmation',
    'pending_confirmation',
    'pending confirmation',
    'new_order',
    'placed',
    'pending',
    'submitted',
    'ordered',
  };

  @override
  void initState() {
    super.initState();
    _loadPending();
  }

  DiningTableModel? _resolveTable(TablesProvider provider) {
    final fromProvider = widget.specificTableId != null
        ? provider.tables.cast<DiningTableModel?>().firstWhere(
              (t) => t?.id == widget.specificTableId,
              orElse: () => null,
            )
        : null;
    return fromProvider ?? widget.table;
  }

  PendingConfirmationModel _fromOrder(OrderModel ord, {DiningTableModel? table, int kotId = 0}) {
    if (ord.uuid.isNotEmpty) {
      _orderUuidsByOrderId[ord.id] = ord.uuid;
    }
    if (ord.isPendingAcceptance) {
      _acceptanceOrderIds.add(ord.id);
    }
    final items = ord.items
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
    final total = ord.totalAmount > 0
        ? ord.totalAmount
        : items.fold<double>(0.0, (sum, i) => sum + i.subtotal);
    return PendingConfirmationModel(
      id: kotId,
      orderId: ord.id,
      orderNumber: ord.orderNumber,
      tableId: ord.tableId > 0 ? ord.tableId : (widget.specificTableId ?? 0),
      tableNumber: ord.tableNumber.isNotEmpty ? ord.tableNumber : (table?.tableCode ?? 'Table'),
      kotId: kotId,
      kotNumber: kotId > 0 ? 'KOT-$kotId' : (ord.isPendingAcceptance ? 'Order Assignment' : 'Order Round'),
      status: ord.orderStatus,
      guestNotes: ord.notes,
      guestCount: ord.guestCount,
      total: total,
      items: items,
      createdAt: ord.createdAt,
    );
  }

  void _loadPending() {
    _orderUuidsByOrderId.clear();
    _acceptanceOrderIds.clear();
    final provider = context.read<TablesProvider>();
    final myWaiterId = StorageService.instance.waiterUser?.id;
    LiveOperationsProvider? liveOps;
    try {
      liveOps = context.read<LiveOperationsProvider>();
    } catch (_) {}
    OrdersProvider? ordersProv;
    try {
      ordersProv = context.read<OrdersProvider>();
    } catch (_) {}

    _reviewFuture = _fetchMergedData(provider, liveOps, ordersProv, myWaiterId);
  }

  Future<_ReviewSheetData> _fetchMergedData(
    TablesProvider provider,
    LiveOperationsProvider? liveOps,
    OrdersProvider? ordersProv,
    int? myWaiterId,
  ) async {
    final rawList = await provider.getPendingConfirmations();
    final resolvedTable = _resolveTable(provider);
    final results = <PendingConfirmationModel>[];
    final seenKotIds = <int>{};
    final seenOrderIds = <int>{};

    for (final p in rawList) {
      if (widget.specificTableId != null) {
        final matchesId = p.tableId == widget.specificTableId;
        final matchesCode = p.tableId == 0 &&
            resolvedTable != null &&
            p.tableNumber.trim().toLowerCase() == resolvedTable.tableCode.trim().toLowerCase();
        if (!matchesId && !matchesCode) {
          continue;
        }
      }
      if (widget.specificTableId == null && myWaiterId != null) {
        if (!ApiClient.isOrderBelongingToWaiter(p.orderId, myWaiterId, tableId: p.tableId, allowUnassigned: true)) {
          continue;
        }
      }
      results.add(p);
      if (p.kotId > 0) seenKotIds.add(p.kotId);
      if (p.orderId > 0) seenOrderIds.add(p.orderId);
    }

    final tableOrders = <OrderModel>[];
    final orderBills = <int, BillModel>{};

    if (widget.specificTableId != null) {
      final tableId = widget.specificTableId!;

      // 1. Fetch table orders endpoint
      try {
        tableOrders.addAll(await provider.getTableOrders(tableId));
      } catch (_) {}

      // 2. Supplement from OrdersProvider
      if (ordersProv != null) {
        for (final o in ordersProv.allRestaurantOrders.where((o) => o.tableId == tableId)) {
          if (!tableOrders.any((existing) => existing.id == o.id)) {
            tableOrders.add(o);
          }
        }
      }

      // 3. Supplement from table card's embedded runningOrders / activeOrder or getTableDetail
      void extractEmbeddedOrders(DiningTableModel? tbl) {
        if (tbl == null) return;
        for (final ro in tbl.runningOrders) {
          if (ro is Map) {
            final copy = Map<String, dynamic>.from(ro);
            copy['table_id'] ??= tbl.id;
            copy['table_number'] ??= tbl.tableCode;
            final ord = OrderModel.fromJson(copy);
            if (ord.id > 0 && !tableOrders.any((e) => e.id == ord.id)) {
              tableOrders.add(ord);
            }
          }
        }
        if (tbl.activeOrder != null) {
          final copy = Map<String, dynamic>.from(tbl.activeOrder!);
          copy['table_id'] ??= tbl.id;
          copy['table_number'] ??= tbl.tableCode;
          final ord = OrderModel.fromJson(copy);
          if (ord.id > 0 && !tableOrders.any((e) => e.id == ord.id)) {
            tableOrders.add(ord);
          }
        }
      }

      extractEmbeddedOrders(resolvedTable);
      if (tableOrders.isEmpty && results.isEmpty) {
        try {
          final detailTable = await ApiClient().getTableDetail(tableId);
          extractEmbeddedOrders(detailTable);
        } catch (_) {}
      }

      // Add any order IDs referenced only by pending confirmations or activeOrderId
      final candidateIds = <int>{
        ...tableOrders.map((o) => o.id).where((id) => id > 0),
        ...results.map((r) => r.orderId).where((id) => id > 0),
        if (resolvedTable?.activeOrderId != null && resolvedTable!.activeOrderId! > 0)
          resolvedTable.activeOrderId!,
      };

      // Enrich orders with full items & bill summaries
      for (final ordId in candidateIds) {
        final existingIdx = tableOrders.indexWhere((o) => o.id == ordId);
        if (existingIdx == -1 || tableOrders[existingIdx].items.isEmpty) {
          try {
            final detailed = await ApiClient().getPosOrderDetail(ordId);
            if (detailed != null) {
              if (existingIdx == -1) {
                tableOrders.add(detailed);
              } else {
                tableOrders[existingIdx] = detailed;
              }
            }
          } catch (_) {}
        }
        try {
          final bill = await provider.getOrderBill(ordId);
          if (bill != null) {
            orderBills[ordId] = bill;
          }
        } catch (_) {}
      }

      // Remove completed/cancelled/declined orders from active table review summary
      tableOrders.removeWhere((o) {
        final st = o.orderStatus.toLowerCase();
        return st == 'completed' || st == 'cancelled' || st == 'canceled' || o.isDeclined || o.isPaid;
      });

      // Enrich existing pending confirmations that arrived without item rows or totals
      for (int i = 0; i < results.length; i++) {
        final p = results[i];
        final matchedOrd = tableOrders.cast<OrderModel?>().firstWhere(
              (o) => o?.id == p.orderId,
              orElse: () => null,
            );
        final matchedBill = orderBills[p.orderId];
        List<PendingConfirmationItem> items = p.items;
        if (items.isEmpty && matchedOrd != null && matchedOrd.items.isNotEmpty) {
          items = matchedOrd.items
              .map((it) => PendingConfirmationItem(
                    id: it.id,
                    name: it.name,
                    quantity: it.quantity,
                    price: it.price,
                    notes: it.notes,
                    variation: it.variation,
                    modifiers: it.modifiers,
                  ))
              .toList();
        } else if (items.isEmpty && matchedBill != null && matchedBill.items.isNotEmpty) {
          items = matchedBill.items
              .map((it) => PendingConfirmationItem(
                    id: it.id,
                    name: it.name,
                    quantity: it.quantity,
                    price: it.price,
                    notes: it.notes,
                    variation: it.variation,
                    modifiers: it.modifiers,
                  ))
              .toList();
        }
        final total = p.total > 0
            ? p.total
            : (matchedBill != null && matchedBill.total > 0
                ? matchedBill.total
                : (matchedOrd != null && matchedOrd.totalAmount > 0
                    ? matchedOrd.totalAmount
                    : items.fold<double>(0.0, (s, it) => s + it.subtotal)));
        if (items.length != p.items.length || total != p.total) {
          results[i] = PendingConfirmationModel(
            id: p.id,
            orderId: p.orderId,
            orderNumber: p.orderNumber,
            tableId: p.tableId,
            tableNumber: p.tableNumber,
            kotId: p.kotId,
            kotNumber: p.kotNumber,
            status: p.status,
            guestNotes: p.guestNotes ?? matchedOrd?.notes,
            guestCount: p.guestCount,
            total: total,
            items: items,
            createdAt: p.createdAt,
          );
        }
      }

      // Merge LiveOperations needsConfirmation items for this table
      if (liveOps != null) {
        for (final nc in liveOps.needsConfirmationList.where((c) => c.tableId == tableId)) {
          if ((nc.kotId > 0 && seenKotIds.contains(nc.kotId)) ||
              (nc.orderId > 0 && seenOrderIds.contains(nc.orderId))) {
            continue;
          }
          final matchedOrd = tableOrders.cast<OrderModel?>().firstWhere(
                (o) => o?.id == nc.orderId,
                orElse: () => null,
              );
          final matchedBill = orderBills[nc.orderId];
          final items = matchedOrd != null && matchedOrd.items.isNotEmpty
              ? matchedOrd.items
                  .map((i) => PendingConfirmationItem(
                        id: i.id,
                        name: i.name,
                        quantity: i.quantity,
                        price: i.price,
                        notes: i.notes,
                        variation: i.variation,
                        modifiers: i.modifiers,
                      ))
                  .toList()
              : (matchedBill?.items
                      .map((i) => PendingConfirmationItem(
                            id: i.id,
                            name: i.name,
                            quantity: i.quantity,
                            price: i.price,
                            notes: i.notes,
                            variation: i.variation,
                            modifiers: i.modifiers,
                          ))
                      .toList() ??
                  const <PendingConfirmationItem>[]);
          final total = matchedBill != null && matchedBill.total > 0
              ? matchedBill.total
              : (matchedOrd != null && matchedOrd.totalAmount > 0
                  ? matchedOrd.totalAmount
                  : items.fold<double>(0.0, (s, i) => s + i.subtotal));
          results.add(
            PendingConfirmationModel(
              id: nc.kotId,
              orderId: nc.orderId,
              orderNumber: matchedOrd?.orderNumber ?? 'ORD-#${nc.orderId}',
              tableId: nc.tableId,
              tableNumber: nc.tableCode,
              kotId: nc.kotId,
              kotNumber: 'KOT-${nc.kotId}',
              status: 'waiting_for_confirmation',
              guestNotes: matchedOrd?.notes,
              guestCount: matchedOrd?.guestCount ?? 1,
              total: total,
              items: items,
              createdAt: nc.receivedAt,
            ),
          );
          if (nc.kotId > 0) seenKotIds.add(nc.kotId);
          if (nc.orderId > 0) seenOrderIds.add(nc.orderId);
        }
      }

      // Surface genuinely pending orders (do NOT mark already preparing/ready/served orders as pending confirmation)
      for (final ord in tableOrders) {
        if (seenOrderIds.contains(ord.id)) continue;
        final st = ord.orderStatus.toLowerCase();
        final isAlreadyInProgress = st == 'preparing' ||
            st == 'in_kitchen' ||
            st == 'in kitchen' ||
            ord.isReadyToServe ||
            ord.isServed ||
            ord.isBilled;
        if (!isAlreadyInProgress &&
            (ord.isWaitingConfirmation || _reviewableStatuses.contains(st) || ord.isPendingAcceptance)) {
          results.add(_fromOrder(ord, table: resolvedTable));
          seenOrderIds.add(ord.id);
        }
      }
    }

    _lastLoadedPendingCount = results.length;
    return _ReviewSheetData(
      pendingRounds: results,
      tableOrders: tableOrders,
      orderBills: orderBills,
    );
  }

  void _syncRelatedProviders() {
    try {
      context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
    } catch (_) {}
    try {
      context.read<OrdersProvider>().fetchOrders(isSilent: true);
    } catch (_) {}
  }

  Future<void> _handleConfirm(PendingConfirmationModel item) async {
    setState(() => _isProcessing = true);
    final provider = context.read<TablesProvider>();
    OrdersProvider? ordersProv;
    try {
      ordersProv = context.read<OrdersProvider>();
    } catch (_) {}
    final tableId = item.tableId > 0 ? item.tableId : widget.specificTableId;

    bool ok = await provider.confirmKot(
      item.kotId > 0 ? item.kotId : item.id,
      orderId: item.orderId,
      tableId: tableId,
    );

    if (ordersProv != null && _acceptanceOrderIds.contains(item.orderId)) {
      try {
        final accepted = await ordersProv.acceptOrder(_orderUuidsByOrderId[item.orderId] ?? '${item.orderId}');
        ok = ok || accepted;
      } catch (_) {}
    }

    if (ok) {
      await provider.loadTables(isSilent: true);
    }
    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (ok) {
      _syncRelatedProviders();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Round confirmed for Table ${item.tableNumber}! Sent to kitchen.'),
          backgroundColor: const Color(0xFF059669),
          duration: const Duration(seconds: 3),
        ),
      );
      if (widget.specificTableId != null && _lastLoadedPendingCount <= 1) {
        setState(() {
          _loadPending();
        });
        return;
      }
      setState(() {
        _loadPending();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to confirm round. Please try again.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _showRejectDialog(PendingConfirmationModel item) async {
    final reasonController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E1E2D) : Colors.white,
          title: Text('Reject Order Round', style: TextStyle(color: isDark ? Colors.white : Colors.black)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rejecting round for Table ${item.tableNumber}. Please specify reason:',
                style: TextStyle(fontSize: 13, color: isDark ? Colors.grey.shade400 : Colors.grey.shade700),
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
                  'Kitchen busy',
                  'Customer requested',
                ].map((preset) => InkWell(
                      onTap: () => reasonController.text = preset,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(preset, style: const TextStyle(fontSize: 11)),
                      ),
                    )).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final r = reasonController.text.trim();
                Navigator.pop(ctx, r.isNotEmpty ? r : 'Cancelled by waiter');
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
              child: const Text('Reject Round'),
            ),
          ],
        );
      },
    );

    if (reason != null && mounted) {
      setState(() => _isProcessing = true);
      final provider = context.read<TablesProvider>();
      OrdersProvider? ordersProv;
      try {
        ordersProv = context.read<OrdersProvider>();
      } catch (_) {}
      final tableId = item.tableId > 0 ? item.tableId : widget.specificTableId;

      bool ok = await provider.rejectKot(
        item.kotId > 0 ? item.kotId : item.id,
        orderId: item.orderId,
        tableId: tableId,
        reason: reason,
      );

      if (!ok && ordersProv != null && _acceptanceOrderIds.contains(item.orderId)) {
        try {
          ok = await ordersProv.declineOrder(
            _orderUuidsByOrderId[item.orderId] ?? '${item.orderId}',
            reason: reason,
          );
        } catch (_) {}
      }

      if (ok) {
        await provider.loadTables(isSilent: true);
      }
      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (ok) {
        _syncRelatedProviders();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Round rejected for Table ${item.tableNumber}: $reason'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
        setState(() {
          _loadPending();
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to reject round. Please try again.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Widget _buildItemRow({
    required BuildContext context,
    required bool isDark,
    required String currency,
    required String name,
    required int quantity,
    required double subtotal,
    String? notes,
    String? variation,
    List<String> modifiers = const [],
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
              '${quantity}x',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  variation != null && variation.isNotEmpty ? '$name ($variation)' : name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                if (notes != null && notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withAlpha(isDark ? 30 : 15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Note: $notes',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFFF59E0B),
                          fontWeight: FontWeight.w500,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ),
                if (modifiers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: modifiers
                          .map((mod) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (isDark ? Colors.white : Colors.black).withAlpha(15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '+ $mod',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '$currency${subtotal.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingCard(PendingConfirmationModel item, bool isDark, String currency) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: isDark ? const Color(0xFF222234) : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFFF59E0B).withAlpha(isDark ? 160 : 120),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withAlpha(isDark ? 50 : 25),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFF59E0B).withAlpha(120)),
                        ),
                        child: Text(
                          item.tableNumber,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.orderNumber,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${item.kotNumber} • ${item.guestCount} Guest${item.guestCount == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(status: item.status),
              ],
            ),
            if (item.guestNotes != null && item.guestNotes!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withAlpha(isDark ? 30 : 15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF59E0B).withAlpha(80)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.notes, size: 16, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Guest Notes: ${item.guestNotes}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              'ITEMS IN ROUND (${item.items.length})',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 6),
            ...item.items.map((it) => _buildItemRow(
                  context: context,
                  isDark: isDark,
                  currency: currency,
                  name: it.name,
                  quantity: it.quantity,
                  subtotal: it.subtotal,
                  notes: it.notes,
                  variation: it.variation,
                  modifiers: it.modifiers,
                )),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Round Total',
                        style: TextStyle(fontSize: 11, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                      ),
                      Text(
                        '$currency${item.total.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _isProcessing ? null : () => _showRejectDialog(item),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFDC2626)),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                      ElevatedButton.icon(
                        onPressed: _isProcessing ? null : () => _handleConfirm(item),
                        icon: const Icon(Icons.check, size: 16),
                        label: const Text('Confirm Round', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableOrderSummarySection({
    required BuildContext context,
    required _ReviewSheetData data,
    required DiningTableModel? resolvedTable,
    required bool isDark,
    required String currency,
  }) {
    final orders = data.tableOrders;
    final bills = data.orderBills;

    double totalSubtotal = 0.0;
    double totalDiscount = 0.0;
    double totalTax = 0.0;
    double totalPaid = 0.0;
    double totalBillingAmount = 0.0;

    for (final ord in orders) {
      final bill = bills[ord.id];
      if (bill != null) {
        totalSubtotal += bill.subtotal;
        totalDiscount += bill.discount;
        totalTax += bill.tax;
        totalPaid += bill.paidAmount;
        totalBillingAmount += bill.total;
      } else {
        final fallbackSubtotal = ord.items.fold<double>(0.0, (s, i) => s + i.subtotal);
        final ordTotal = ord.totalAmount > 0 ? ord.totalAmount : fallbackSubtotal;
        totalSubtotal += fallbackSubtotal > 0 ? fallbackSubtotal : ordTotal;
        totalBillingAmount += ordTotal;
      }
    }

    if (totalBillingAmount <= 0 && data.pendingRounds.isNotEmpty) {
      totalBillingAmount = data.pendingRounds.fold<double>(0.0, (s, r) => s + r.total);
    }

    final primaryOrderId = orders.isNotEmpty
        ? orders.first.id
        : (data.pendingRounds.isNotEmpty ? data.pendingRounds.first.orderId : (resolvedTable?.activeOrderId ?? widget.specificTableId ?? 0));

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: isDark ? const Color(0xFF222234) : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(110),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'TABLE ORDER SUMMARY (${orders.length})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  ),
                ),
                Text(
                  resolvedTable?.tableCode ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...orders.map((ord) {
              final bill = bills[ord.id];
              final itemsToShow = ord.items.isNotEmpty
                  ? ord.items
                  : (bill?.items
                          .map((bi) => OrderItemModel(
                                id: bi.id,
                                name: bi.name,
                                quantity: bi.quantity,
                                price: bi.price,
                                notes: bi.notes,
                                variation: bi.variation,
                                modifiers: bi.modifiers,
                              ))
                          .toList() ??
                      const <OrderItemModel>[]);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1A1A28) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? Colors.white.withAlpha(20) : Colors.grey.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ord.orderNumber,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${ord.guestCount} Guest${ord.guestCount == 1 ? '' : 's'}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusChip(status: ord.orderStatus),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (itemsToShow.isEmpty)
                      Text(
                        '${ord.itemsCount} item(s) ordered',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      )
                    else
                      ...itemsToShow.map((it) => _buildItemRow(
                            context: context,
                            isDark: isDark,
                            currency: currency,
                            name: it.name,
                            quantity: it.quantity,
                            subtotal: it.subtotal,
                            notes: it.notes,
                            variation: it.variation,
                            modifiers: it.modifiers,
                          )),
                  ],
                ),
              );
            }),

            // Billing Breakdown Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(isDark ? 30 : 12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(70),
                ),
              ),
              child: Column(
                children: [
                  if (totalSubtotal > 0)
                    _buildSummaryMoneyRow('Subtotal', '$currency${totalSubtotal.toStringAsFixed(2)}', isDark),
                  if (totalDiscount > 0)
                    _buildSummaryMoneyRow('Discount', '-$currency${totalDiscount.toStringAsFixed(2)}', isDark),
                  if (totalTax > 0)
                    _buildSummaryMoneyRow('Taxes & Charges', '$currency${totalTax.toStringAsFixed(2)}', isDark),
                  if (totalPaid > 0)
                    _buildSummaryMoneyRow('Paid', '$currency${totalPaid.toStringAsFixed(2)}', isDark),
                  const Divider(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Billing Amount',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      Text(
                        '$currency${totalBillingAmount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (primaryOrderId > 0) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => BillScreen(orderId: primaryOrderId)),
                      );
                    },
                    icon: const Icon(Icons.receipt_long, size: 15),
                    label: const Text('View / Settle Bill', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      side: BorderSide(color: isDark ? AppColors.brandBase : AppColors.brandPrimary),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  if (resolvedTable != null && resolvedTable.hasReadyFood)
                    ElevatedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () async {
                              setState(() => _isProcessing = true);
                              final tablesProv = context.read<TablesProvider>();
                              final ok = await tablesProv.markTableFoodServed(resolvedTable);
                              if (!context.mounted) return;
                              setState(() => _isProcessing = false);
                              if (ok) {
                                _syncRelatedProviders();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('✅ Table ${resolvedTable.tableCode} marked as served!'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                                setState(() => _loadPending());
                              }
                            },
                      icon: const Icon(Icons.check_circle_outline, size: 15),
                      label: const Text('Serve', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    )
                  else if (resolvedTable != null &&
                      resolvedTable.canCompleteTable &&
                      data.pendingRounds.isEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () async {
                              setState(() => _isProcessing = true);
                              final tablesProv = context.read<TablesProvider>();
                              final ok = await tablesProv.markTablePaymentCompleted(resolvedTable);
                              if (!context.mounted) return;
                              setState(() => _isProcessing = false);
                              if (ok) {
                                _syncRelatedProviders();
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('✅ Payment marked as completed for Table ${resolvedTable.tableCode}!'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.verified_outlined, size: 15),
                      label: const Text('Mark Paid', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF059669),
                        side: const BorderSide(color: Color(0xFF059669)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isProcessing
                          ? null
                          : () async {
                              setState(() => _isProcessing = true);
                              final tablesProv = context.read<TablesProvider>();
                              final ok = await tablesProv.completeTableOrder(resolvedTable);
                              if (!context.mounted) return;
                              setState(() => _isProcessing = false);
                              if (ok) {
                                _syncRelatedProviders();
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('✅ Table ${resolvedTable.tableCode} completed and is now Available!'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                              }
                            },
                      icon: const Icon(Icons.task_alt, size: 15),
                      label: const Text('Complete', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryMoneyRow(String label, String amount, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: isDark ? Colors.grey.shade400 : Colors.grey.shade700),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currency = StorageService.instance.currencySymbol;
    final resolvedTable = _resolveTable(context.read<TablesProvider>());
    final tableTitleSuffix = resolvedTable != null ? ' • ${resolvedTable.tableCode}' : '';

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF181824) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withAlpha(100),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withAlpha(isDark ? 50 : 25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.receipt_long, color: Color(0xFFF59E0B), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Guest Order Rounds',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Order summary, billing & round confirmation$tableTitleSuffix',
                              style: TextStyle(fontSize: 12, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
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
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<_ReviewSheetData>(
              future: _reviewFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error loading order summary: ${snapshot.error}'));
                }
                final data = snapshot.data ??
                    const _ReviewSheetData(
                      pendingRounds: [],
                      tableOrders: [],
                      orderBills: {},
                    );

                if (data.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle_outline, size: 56, color: Colors.green.shade400),
                          const SizedBox(height: 16),
                          Text(
                            'All Caught Up!',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            resolvedTable != null
                                ? 'No active orders or pending rounds left for Table ${resolvedTable.tableCode}.'
                                : 'No guest order rounds currently waiting for waiter confirmation.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () {
                              setState(() {
                                _loadPending();
                              });
                            },
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Refresh'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (data.pendingRounds.isNotEmpty) ...[
                      Text(
                        'PENDING ROUND CONFIRMATIONS (${data.pendingRounds.length})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...data.pendingRounds.map((item) => _buildPendingCard(item, isDark, currency)),
                    ],
                    if (widget.specificTableId != null && data.tableOrders.isNotEmpty)
                      _buildTableOrderSummarySection(
                        context: context,
                        data: data,
                        resolvedTable: resolvedTable,
                        isDark: isDark,
                        currency: currency,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
