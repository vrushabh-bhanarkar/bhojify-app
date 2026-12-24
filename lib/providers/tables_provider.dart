import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';
import '../models/table_model.dart';
import '../models/order_model.dart';
import '../models/pending_confirmation_model.dart';
import '../models/table_assignment_model.dart';
import '../models/bill_model.dart';

enum TableViewType { list, grid, layout }

class TablesProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final AudioService _audio = AudioService();
  final StorageService _storage = StorageService.instance;

  List<DiningTableModel> _tables = [];
  List<Map<String, dynamic>> _todayReservations = [];
  bool _isLoading = false;
  String _selectedArea = 'All';
  String _statusFilter = 'all'; // 'all', 'available', 'running', 'reserved'
  TableViewType _viewType = TableViewType.list;
  bool _myTablesOnly = false;
  Timer? _pollingTimer;

  // Notified sets to avoid repeated alerts for the same event
  final Set<int> _notifiedCallingTableIds = {};
  final Set<int> _notifiedNewOrderTableIds = {};
  final Set<int> _notifiedReadyTableIds = {};
  final Set<int> _notifiedBillTableIds = {};

  void Function(DiningTableModel table, int count)? onNewOrderRound;
  void Function(DiningTableModel table)? onFoodReady;
  void Function(DiningTableModel table)? onBillRequested;

  bool get _canFetch =>
      _storage.isDemoMode ||
      (_storage.waiterUser != null &&
          _storage.token != null &&
          _storage.token!.isNotEmpty &&
          _storage.token != 'offline-fallback-token');

  TablesProvider({bool autoLoad = true}) {
    try {
      final saved = _storage.tableViewType;
      if (saved == 'grid') {
        _viewType = TableViewType.grid;
      } else if (saved == 'layout') {
        _viewType = TableViewType.layout;
      } else {
        _viewType = TableViewType.list;
      }
    } catch (_) {
      _viewType = TableViewType.list;
    }

    if (autoLoad && _canFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        loadTables();
      });
    }
  }

  List<DiningTableModel> get tables => _tables;
  List<Map<String, dynamic>> get todayReservations => List.unmodifiable(_todayReservations);
  bool get isLoading => _isLoading;
  String get selectedArea => _selectedArea;
  String get statusFilter => _statusFilter;
  TableViewType get viewType => _viewType;
  bool get myTablesOnly => _myTablesOnly;

  int get totalCount => _tables.length;
  int get availableCount => _tables.where((t) => t.isVacant).length;
  int get runningCount => _tables.where((t) => t.isOccupied).length;
  int get reservedCount => reservedTableCodes.length;
  int get callingCount => _tables.where((t) => t.isCalling).length;

  /// Table codes for all currently reserved tables (including active today reservations).
  List<String> get reservedTableCodes {
    final codes = <String>[];
    final seen = <String>{};
    for (final t in _tables) {
      if (t.isReserved) {
        final c = t.tableCode.trim();
        if (c.isNotEmpty && seen.add(c.toLowerCase())) {
          codes.add(c);
        }
      }
    }
    for (final res in _todayReservations) {
      if (!_isActiveReservation(res)) continue;
      final tblMap = res['table'] is Map ? res['table'] as Map : null;
      final code = (res['table_code'] ??
              res['table_number'] ??
              tblMap?['table_code'] ??
              tblMap?['table_number'])
          ?.toString()
          .trim();
      if (code != null && code.isNotEmpty && seen.add(code.toLowerCase())) {
        codes.add(code);
      }
    }
    return codes;
  }

  static bool _isActiveReservation(Map<String, dynamic> res) {
    final st = (res['reservation_status'] ?? res['status'] ?? '').toString().toLowerCase().trim();
    if (st.isEmpty) return true;
    return !const {
      'cancelled',
      'canceled',
      'no_show',
      'noshow',
      'completed',
      'finished',
      'checked_out',
      'declined',
    }.contains(st);
  }

  List<String> get areas {
    final set = {'All'};
    for (final t in _tables) {
      final a = t.area.trim();
      if (a.isNotEmpty) {
        set.add(a);
      }
    }
    return set.toList();
  }

  Map<String, int> get areaTableCounts {
    final map = <String, int>{'All': _tables.length};
    for (final t in _tables) {
      final a = t.area.trim();
      if (a.isNotEmpty) {
        map[a] = (map[a] ?? 0) + 1;
      }
    }
    return map;
  }

  List<DiningTableModel> get filteredTables {
    final myWaiterId = _storage.waiterUser?.id;

    return _tables.where((t) {
      // 1. Area filter
      if (_selectedArea != 'All' && t.area.trim() != _selectedArea.trim()) {
        return false;
      }

      // 2. Status filter ('all', 'available', 'running', 'reserved', 'calling')
      if (_statusFilter == 'available' && !t.isVacant) {
        return false;
      }
      if (_statusFilter == 'running' && !t.isOccupied) {
        return false;
      }
      if (_statusFilter == 'reserved' && !t.isReserved) {
        return false;
      }
      if (_statusFilter == 'calling' && !t.isCalling) {
        return false;
      }

      // 3. My tables only filter
      if (_myTablesOnly && myWaiterId != null) {
        return t.waiterId == myWaiterId || t.backupWaiterId == myWaiterId;
      }

      return true;
    }).toList();
  }

  void setSelectedArea(String area) {
    _selectedArea = area.trim();
    notifyListeners();
  }

  void setStatusFilter(String filter) {
    _statusFilter = filter;
    notifyListeners();
  }

  void setViewType(TableViewType type) {
    _viewType = type;
    try {
      _storage.setTableViewType(type.name);
    } catch (_) {}
    notifyListeners();
  }

  void toggleMyTablesOnly() {
    _myTablesOnly = !_myTablesOnly;
    notifyListeners();
    // Refresh with backend ?all= parameter
    loadTables();
  }

  void startPolling() {
    if (!_canFetch) return;
    _pollingTimer?.cancel();
    loadTables(isSilent: false);

    final interval = _storage.pollIntervalSeconds.clamp(4, 60);
    _pollingTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (!_canFetch) {
        stopPolling();
        return;
      }
      loadTables(isSilent: true);
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// GET /api/v1/waiter/tables (supports ?all=true)
  Future<void> fetchTables() => loadTables();
  Future<void> loadTables({bool isSilent = false}) async {
    if (!isSilent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final fetched = await _api.getTables(all: !_myTablesOnly);
      List<dynamic> rawReservations = const [];
      try {
        rawReservations = await _api.getTodayReservations();
      } catch (_) {}

      _todayReservations = rawReservations
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final tablesList = List<DiningTableModel>.from(fetched);
      if (_todayReservations.isNotEmpty) {
        for (int i = 0; i < tablesList.length; i++) {
          final t = tablesList[i];
          for (final res in _todayReservations) {
            if (!_isActiveReservation(res)) continue;
            final tblMap = res['table'] is Map ? res['table'] as Map : null;
            final resTableId = res['table_id'] is int
                ? res['table_id'] as int
                : int.tryParse((res['table_id'] ?? tblMap?['id'])?.toString() ?? '');
            final resTableCode = (res['table_code'] ??
                    res['table_number'] ??
                    tblMap?['table_code'] ??
                    tblMap?['table_number'])
                ?.toString()
                .trim()
                .toLowerCase();

            final matchesId = resTableId != null && resTableId > 0 && resTableId == t.id;
            final matchesCode = resTableCode != null &&
                resTableCode.isNotEmpty &&
                resTableCode == t.tableCode.trim().toLowerCase();

            if (matchesId || matchesCode) {
              final resTime = res['reservation_date_time']?.toString() ??
                  res['time_slot']?.toString() ??
                  res['slot_time']?.toString();
              final resCustomer = res['customer_name']?.toString() ??
                  (res['customer'] is Map ? res['customer']['name']?.toString() : null);
              final resParty = res['party_size'] is int
                  ? res['party_size'] as int
                  : int.tryParse((res['party_size'] ?? res['number_of_pax'])?.toString() ?? '');
              tablesList[i] = t.copyWith(
                isReservationActive: true,
                availableStatus: t.isOccupied ? t.availableStatus : 'reserved',
                status: t.isOccupied ? t.status : 'reserved',
                reservationTime: t.reservationTime ?? resTime,
                reservationCustomer: t.reservationCustomer ?? resCustomer,
                reservationPartySize: t.reservationPartySize ?? resParty,
              );
              break;
            }
          }
        }
      }
      _tables = tablesList;

      final myWaiterId = _storage.waiterUser?.id;

      // Real-time table alert triggers for Steps 4, 6, 8
      for (final t in fetched) {
        final isAssigned = myWaiterId == null ||
            t.waiterId == myWaiterId ||
            t.backupWaiterId == myWaiterId ||
            (t.waiterId == null && t.backupWaiterId == null);

        // Active waiter request on table: Customer Calling (Vibrate & Bell)
        if (t.isCalling && isAssigned) {
          if (!_notifiedCallingTableIds.contains(t.id)) {
            _notifiedCallingTableIds.add(t.id);
            _audio.playBell();
            _audio.vibrateWaiterRequest();
          }
        } else if (!t.isCalling) {
          _notifiedCallingTableIds.remove(t.id);
        }

        // 1. Step 4: Guest placed order via table QR (waiting for confirmation)
        if (t.hasNewOrder && isAssigned) {
          if (!_notifiedNewOrderTableIds.contains(t.id)) {
            _notifiedNewOrderTableIds.add(t.id);
            _audio.playOrderAlert();
            onNewOrderRound?.call(t, t.pendingConfirmationsCount > 0 ? t.pendingConfirmationsCount : 1);
          }
        } else if (!t.hasNewOrder) {
          _notifiedNewOrderTableIds.remove(t.id);
        }

        // 2. Step 6: Kitchen marked KOT Food ready
        if (t.hasReadyFood && isAssigned) {
          if (!_notifiedReadyTableIds.contains(t.id)) {
            _notifiedReadyTableIds.add(t.id);
            _audio.playBell();
            _audio.vibrateOrderAlert();
            onFoodReady?.call(t);
          }
        } else if (!t.hasReadyFood) {
          _notifiedReadyTableIds.remove(t.id);
        }

        // 3. Step 8: Guest requested bill
        if (t.hasBillRequested && isAssigned) {
          if (!_notifiedBillTableIds.contains(t.id)) {
            _notifiedBillTableIds.add(t.id);
            _audio.playBell();
            onBillRequested?.call(t);
          }
        } else if (!t.hasBillRequested) {
          _notifiedBillTableIds.remove(t.id);
        }
      }
    } catch (e) {
      debugPrint('Error loading tables: $e');
    } finally {
      if (!isSilent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  /// POST /api/v1/waiter/tables/{id}/lock
  Future<Map<String, dynamic>> lockTable(int tableId) async {
    final res = await _api.lockTable(tableId);
    final idx = _tables.indexWhere((t) => t.id == tableId);
    if (idx != -1) {
      _tables[idx] = _tables[idx].copyWith(isLocked: true);
      notifyListeners();
    }
    return res;
  }

  /// POST /api/v1/waiter/tables/{id}/unlock
  Future<bool> unlockTable(int tableId) async {
    final ok = await _api.unlockTable(tableId);
    if (ok) {
      final idx = _tables.indexWhere((t) => t.id == tableId);
      if (idx != -1) {
        _tables[idx] = _tables[idx].copyWith(isLocked: false);
        notifyListeners();
      }
    }
    return ok;
  }

  /// POST /api/v1/waiter/tables/{id}/force-unlock
  Future<bool> forceUnlockTable(int tableId) async {
    final ok = await _api.forceUnlockTable(tableId);
    if (ok) {
      final idx = _tables.indexWhere((t) => t.id == tableId);
      if (idx != -1) {
        _tables[idx] = _tables[idx].copyWith(isLocked: false);
        notifyListeners();
      }
    }
    return ok;
  }

  /// GET /api/v1/waiter/tables/{id}/orders
  Future<List<OrderModel>> getTableOrders(int tableId) async {
    return _api.getTableOrders(tableId);
  }

  Future<List<PendingConfirmationModel>> getPendingConfirmations() async {
    return _api.getPendingConfirmations();
  }

  Future<bool> attendTableCalls(
    DiningTableModel table, {
    List<int> requestIds = const [],
  }) async {
    final ids = <int>{
      ...requestIds,
      if (table.activeWaiterRequestId != null && table.activeWaiterRequestId! > 0)
        table.activeWaiterRequestId!,
    };

    final idx = _tables.indexWhere((t) => t.id == table.id);
    DiningTableModel? original;
    if (idx != -1) {
      original = _tables[idx];
      final restoredStatus = original.isOccupied ? 'occupied' : 'vacant';
      final restoredAvail = original.isOccupied ? 'running' : 'available';
      _tables[idx] = DiningTableModel(
        id: original.id,
        tableNumber: original.tableNumber,
        tableCode: original.tableCode,
        areaId: original.areaId,
        area: original.area,
        capacity: original.capacity,
        status: original.status == 'calling' ? restoredStatus : original.status,
        availableStatus: original.availableStatus == 'calling' ? restoredAvail : original.availableStatus,
        waiterId: original.waiterId,
        waiterName: original.waiterName,
        backupWaiterId: original.backupWaiterId,
        backupWaiterName: original.backupWaiterName,
        activeOrderId: original.activeOrderId,
        activeWaiterRequestId: null,
        guestCount: original.guestCount,
        occupiedPaxTotal: original.occupiedPaxTotal,
        seatsLeft: original.seatsLeft,
        isLocked: original.isLocked,
        isLockedByMe: original.isLockedByMe,
        lockedBy: original.lockedBy,
        lockedByUserId: original.lockedByUserId,
        lockedAt: original.lockedAt,
        hasActiveWaiterRequest: false,
        activeWaiterRequestsCount: 0,
        billRequestsCount: original.billRequestsCount,
        pendingConfirmationsCount: original.pendingConfirmationsCount,
        readyRoundsCount: original.readyRoundsCount,
        isReservationActive: original.isReservationActive,
        runningOrders: original.runningOrders,
        runningOrdersCount: original.runningOrdersCount,
        activeOrder: original.activeOrder,
      );
      notifyListeners();
    }

    final ok = await _api.attendTableRequests(
      tableId: table.id,
      requestIds: ids.toList(),
      waiterId: _storage.waiterUser?.id,
    );

    if (ok) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    } else if (original != null && idx != -1) {
      _tables[idx] = original;
      notifyListeners();
    }
    return ok;
  }

  void _optimisticUpdateTableOrderStatus({
    int? tableId,
    dynamic orderId,
    required Set<String> fromStatuses,
    required String toStatus,
    bool clearPendingConfirmations = false,
    bool clearReadyRounds = false,
  }) {
    bool changed = false;
    for (int i = 0; i < _tables.length; i++) {
      final tbl = _tables[i];
      final matchesTable = (tableId != null && tbl.id == tableId) ||
          (orderId != null &&
              (tbl.activeOrderId?.toString() == orderId.toString() ||
                  tbl.runningOrders.any((ro) => ro is Map && ro['id']?.toString() == orderId.toString())));
      if (!matchesTable) continue;

      final updatedRunning = tbl.runningOrders.map((ro) {
        if (ro is Map) {
          final copy = Map<String, dynamic>.from(ro);
          final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
          final matchesOrd = orderId == null || copy['id']?.toString() == orderId.toString();
          if (matchesOrd && fromStatuses.contains(st)) {
            copy['status'] = toStatus;
            if (copy.containsKey('order_status')) copy['order_status'] = toStatus;
          }
          return copy;
        }
        return ro;
      }).toList();

      Map<String, dynamic>? updatedActive = tbl.activeOrder;
      if (updatedActive != null) {
        final copy = Map<String, dynamic>.from(updatedActive);
        final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
        if (fromStatuses.contains(st)) {
          copy['status'] = toStatus;
          if (copy.containsKey('order_status')) copy['order_status'] = toStatus;
        }
        updatedActive = copy;
      } else if (toStatus == 'served' && tbl.activeOrderId != null) {
        updatedActive = {
          'id': tbl.activeOrderId,
          'status': 'served',
          'order_status': 'served',
        };
      }

      _tables[i] = tbl.copyWith(
        pendingConfirmationsCount: clearPendingConfirmations ? 0 : tbl.pendingConfirmationsCount,
        readyRoundsCount: clearReadyRounds ? 0 : tbl.readyRoundsCount,
        runningOrders: updatedRunning,
        activeOrder: updatedActive,
      );
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<bool> confirmKot(int id, {int? orderId, int? tableId}) async {
    _optimisticUpdateTableOrderStatus(
      tableId: tableId,
      orderId: orderId,
      fromStatuses: const {'waiting_for_confirmation', 'waiting confirmation', 'pending_confirmation', 'pending confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered'},
      toStatus: 'preparing',
      clearPendingConfirmations: true,
    );
    final success = await _api.confirmKot(id, orderId: orderId);
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    } else {
      await loadTables(isSilent: true);
    }
    return success;
  }

  Future<bool> rejectKot(int id, {int? orderId, int? tableId, required String reason}) async {
    _optimisticUpdateTableOrderStatus(
      tableId: tableId,
      orderId: orderId,
      fromStatuses: const {'waiting_for_confirmation', 'waiting confirmation', 'pending_confirmation', 'pending confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered'},
      toStatus: 'cancelled',
      clearPendingConfirmations: true,
    );
    final success = await _api.rejectKot(id, orderId: orderId, reason: reason);
    await loadTables(isSilent: true);
    return success;
  }

  Future<bool> updateKotStatus(int id, String status) async {
    return _api.updateKotStatus(id, status);
  }

  int? resolveReadyOrderId(DiningTableModel table, {int? specificOrderId}) {
    if (specificOrderId != null && specificOrderId > 0) return specificOrderId;
    if (table.activeOrderId != null && table.activeOrderId! > 0) return table.activeOrderId;
    const readyStatuses = {'ready', 'food_ready', 'food ready', 'ready_to_serve', 'ready to serve'};
    for (final ro in table.runningOrders) {
      if (ro is Map) {
        final st = (ro['order_status'] ?? ro['status'] ?? '').toString().toLowerCase();
        final id = ro['id'] is int ? ro['id'] as int : int.tryParse(ro['id']?.toString() ?? '');
        if (id != null && id > 0 && readyStatuses.contains(st)) {
          return id;
        }
      }
    }
    for (final ro in table.runningOrders) {
      if (ro is Map) {
        final id = ro['id'] is int ? ro['id'] as int : int.tryParse(ro['id']?.toString() ?? '');
        if (id != null && id > 0) return id;
      }
    }
    return null;
  }

  Future<bool> markTableFoodServed(
    DiningTableModel table, {
    int? specificOrderId,
    List<int> kotIds = const [],
  }) async {
    final targetOrderId = resolveReadyOrderId(table, specificOrderId: specificOrderId);
    return markOrderServed(
      targetOrderId ?? table.id,
      tableId: table.id,
      kotIds: kotIds,
    );
  }

  Future<bool> markOrderServed(
    dynamic orderId, {
    int? tableId,
    List<int> kotIds = const [],
  }) async {
    final backupTables = List<DiningTableModel>.from(_tables);
    _optimisticUpdateTableOrderStatus(
      tableId: tableId,
      orderId: orderId,
      fromStatuses: const {'ready', 'food_ready', 'food ready', 'ready_to_serve', 'ready to serve'},
      toStatus: 'served',
      clearReadyRounds: true,
    );

    final success = await _api.markOrderServed(
      orderId,
      tableId: tableId,
      kotIds: kotIds,
    );
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    } else {
      _tables = backupTables;
      notifyListeners();
    }
    return success;
  }

  /// Marks the active/served order(s) on a table as completed so the table transitions
  /// from Running back to Available.
  Future<bool> completeTableOrder(
    DiningTableModel table, {
    int? specificOrderId,
  }) async {
    final backupTables = List<DiningTableModel>.from(_tables);
    final orderIds = <int>{
      if (specificOrderId != null && specificOrderId > 0) specificOrderId,
      if (specificOrderId == null && table.activeOrderId != null && table.activeOrderId! > 0)
        table.activeOrderId!,
    };
    if (specificOrderId == null) {
      for (final ro in table.runningOrders) {
        if (ro is Map) {
          final id = ro['id'] is int ? ro['id'] as int : int.tryParse(ro['id']?.toString() ?? '');
          if (id != null && id > 0) orderIds.add(id);
        }
      }
    }

    final idx = _tables.indexWhere((t) => t.id == table.id);
    if (idx != -1) {
      _optimisticCompleteTableOrders(idx, specificOrderId: specificOrderId);
    }

    final targetId = specificOrderId ?? (orderIds.isNotEmpty ? orderIds.first : table.activeOrderId);
    final success = await _api.completeTableOrder(
      targetId,
      tableId: table.id,
      orderIds: orderIds.toList(),
    );
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    } else {
      _tables = backupTables;
      notifyListeners();
    }
    return success;
  }

  String? get lastErrorMessage => _api.lastErrorMessage;

  Future<BillModel?> getOrderBill(int orderId) async {
    return _api.getOrderBill(orderId);
  }

  Future<bool> setOrderTip(int orderId, {double? amount, double? percent}) async {
    return _api.setOrderTip(orderId, amount: amount, percent: percent);
  }

  Future<bool> processOrderPayment(
    int orderId, {
    required String method,
    required double amount,
    double? tipAmount,
    bool markCompleted = false,
  }) async {
    final success = await _api.processOrderPayment(
      orderId,
      method: method,
      amount: amount,
      tipAmount: tipAmount,
      markCompleted: markCompleted,
    );
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    }
    return success;
  }

  void _optimisticCompleteTableOrders(int idx, {int? specificOrderId}) {
    final original = _tables[idx];
    final remainingRunning = specificOrderId == null
        ? const <dynamic>[]
        : original.runningOrders
            .where((ro) => ro is! Map || ro['id']?.toString() != specificOrderId.toString())
            .toList();
    final hasRemaining = remainingRunning.isNotEmpty;
    final int? nextActiveId = hasRemaining && remainingRunning.first is Map
        ? (remainingRunning.first['id'] is int
            ? remainingRunning.first['id'] as int
            : int.tryParse(remainingRunning.first['id']?.toString() ?? ''))
        : null;

    _tables[idx] = DiningTableModel(
      id: original.id,
      tableNumber: original.tableNumber,
      tableCode: original.tableCode,
      areaId: original.areaId,
      area: original.area,
      capacity: original.capacity,
      status: hasRemaining ? 'running' : (original.isReserved ? 'reserved' : 'available'),
      availableStatus: hasRemaining ? 'running' : (original.isReserved ? 'reserved' : 'available'),
      waiterId: original.waiterId,
      waiterName: original.waiterName,
      backupWaiterId: original.backupWaiterId,
      backupWaiterName: original.backupWaiterName,
      activeOrderId: nextActiveId,
      activeWaiterRequestId: null,
      guestCount: hasRemaining ? original.guestCount : 0,
      occupiedPaxTotal: hasRemaining ? original.occupiedPaxTotal : 0,
      seatsLeft: hasRemaining ? original.seatsLeft : original.capacity,
      isLocked: hasRemaining ? original.isLocked : false,
      isLockedByMe: hasRemaining ? original.isLockedByMe : false,
      hasActiveWaiterRequest: false,
      activeWaiterRequestsCount: 0,
      billRequestsCount: 0,
      pendingConfirmationsCount: 0,
      readyRoundsCount: 0,
      isReservationActive: original.isReservationActive,
      reservationTime: original.reservationTime,
      reservationCustomer: original.reservationCustomer,
      reservationPartySize: original.reservationPartySize,
      runningOrders: remainingRunning,
      runningOrdersCount: remainingRunning.length,
      activeOrder: hasRemaining ? original.activeOrder : null,
    );
    notifyListeners();
  }

  /// Marks an order's payment as completed so the sale is recorded in the owner app.
  Future<bool> markPaymentCompleted(
    int orderId, {
    String method = 'cash',
    double? amount,
    double? tipAmount,
  }) async {
    final backupTables = List<DiningTableModel>.from(_tables);
    final idx = _tables.indexWhere((t) =>
        t.activeOrderId == orderId ||
        t.runningOrders.any((ro) => ro is Map && ro['id']?.toString() == orderId.toString()));
    if (idx != -1) {
      _optimisticCompleteTableOrders(idx, specificOrderId: orderId);
    }

    final success = await _api.markPaymentCompleted(
      orderId,
      method: method,
      amount: amount,
      tipAmount: tipAmount,
    );
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    } else {
      _tables = backupTables;
      notifyListeners();
    }
    return success;
  }

  /// Marks payment as completed for the active/served order(s) on [table]
  /// (or [specificOrderId] when provided) and transitions the table to Available.
  Future<bool> markTablePaymentCompleted(
    DiningTableModel table, {
    int? specificOrderId,
    String method = 'cash',
  }) async {
    final orderIds = <int>{
      if (specificOrderId != null && specificOrderId > 0) specificOrderId,
      if (specificOrderId == null && table.activeOrderId != null && table.activeOrderId! > 0)
        table.activeOrderId!,
    };
    if (specificOrderId == null) {
      for (final ro in table.runningOrders) {
        if (ro is Map) {
          final id = ro['id'] is int ? ro['id'] as int : int.tryParse(ro['id']?.toString() ?? '');
          if (id != null && id > 0) orderIds.add(id);
        }
      }
    }

    if (orderIds.isEmpty) {
      return completeTableOrder(table, specificOrderId: specificOrderId);
    }

    final backupTables = List<DiningTableModel>.from(_tables);
    final idx = _tables.indexWhere((t) => t.id == table.id);
    if (idx != -1) {
      _optimisticCompleteTableOrders(idx, specificOrderId: specificOrderId);
    }

    bool anySuccess = false;
    for (final orderId in orderIds) {
      final ok = await _api.markPaymentCompleted(orderId, method: method, tableId: table.id);
      if (ok) anySuccess = true;
    }

    if (anySuccess) {
      _audio.playSuccess();
      try {
        await _api.unlockTable(table.id);
      } catch (_) {}
      await loadTables(isSilent: true);
    } else {
      _tables = backupTables;
      notifyListeners();
    }
    return anySuccess;
  }

  Future<List<TableAssignmentModel>> getTableAssignments() async {
    return _api.getTableAssignments();
  }

  Future<bool> removeWaiterAssignment(int id) async {
    return _api.removeWaiterAssignment(id);
  }

  /// POST /api/v1/waiter/tables/{id}/assign-waiter
  Future<bool> assignWaiter({
    required int tableId,
    required int waiterId,
    int? backupWaiterId,
  }) async {
    final success = await _api.assignWaiterToTable(
      tableId: tableId,
      waiterId: waiterId,
      backupWaiterId: backupWaiterId,
    );

    if (success) {
      await loadTables();
    }
    return success;
  }

  @visibleForTesting
  void setTablesForTesting(
    List<DiningTableModel> tables, {
    List<Map<String, dynamic>> todayReservations = const [],
  }) {
    _tables = List<DiningTableModel>.from(tables);
    _todayReservations = List<Map<String, dynamic>>.from(todayReservations);
    notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
