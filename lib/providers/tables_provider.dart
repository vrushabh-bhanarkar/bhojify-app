import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/storage_service.dart';
import '../models/table_model.dart';
import '../models/order_model.dart';

enum TableViewType { list, grid, layout }

class TablesProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final StorageService _storage = StorageService.instance;

  List<DiningTableModel> _tables = [];
  bool _isLoading = false;
  String _selectedArea = 'All';
  String _statusFilter = 'all'; // 'all', 'available', 'running', 'reserved'
  TableViewType _viewType = TableViewType.list;
  bool _myTablesOnly = false;
  Timer? _pollingTimer;

  bool get _canFetch =>
      _storage.isDemoMode ||
      (_storage.waiterUser != null &&
          _storage.token != null &&
          _storage.token!.isNotEmpty &&
          _storage.token != 'offline-fallback-token');

  TablesProvider({bool autoLoad = true}) {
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
