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
  bool get isLoading => _isLoading;
  String get selectedArea => _selectedArea;
  String get statusFilter => _statusFilter;
  TableViewType get viewType => _viewType;
  bool get myTablesOnly => _myTablesOnly;

  int get totalCount => _tables.length;
  int get availableCount => _tables.where((t) => t.isVacant).length;
  int get runningCount => _tables.where((t) => t.isOccupied).length;
  int get reservedCount => _tables.where((t) => t.isReserved).length;
  int get callingCount => _tables.where((t) => t.isCalling).length;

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

      // 2. Status filter ('all', 'available', 'running', 'reserved')
      if (_statusFilter == 'available' && !t.isVacant) {
        return false;
      }
      if (_statusFilter == 'running' && !t.isOccupied) {
        return false;
      }
      if (_statusFilter == 'reserved' && !t.isReserved) {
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
      _tables = fetched;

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

  Future<bool> confirmKot(int id, {int? orderId}) async {
    final success = await _api.confirmKot(id, orderId: orderId);
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    }
    return success;
  }

  Future<bool> rejectKot(int id, {int? orderId, required String reason}) async {
    final success = await _api.rejectKot(id, orderId: orderId, reason: reason);
    if (success) {
      await loadTables(isSilent: true);
    }
    return success;
  }

  Future<bool> updateKotStatus(int id, String status) async {
    return _api.updateKotStatus(id, status);
  }

  Future<bool> markOrderServed(dynamic orderId) async {
    final success = await _api.markOrderServed(orderId);
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    }
    return success;
  }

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
  }) async {
    final success = await _api.processOrderPayment(
      orderId,
      method: method,
      amount: amount,
      tipAmount: tipAmount,
    );
    if (success) {
      _audio.playSuccess();
      await loadTables(isSilent: true);
    }
    return success;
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

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
