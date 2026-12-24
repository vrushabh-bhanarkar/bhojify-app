import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';
import '../models/order_model.dart';

enum OrderTabFilter { assignedToMe, allActive, pendingAcceptance, readyToServe, history }

class OrdersProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final AudioService _audio = AudioService();
  final StorageService _storage = StorageService.instance;

  List<OrderModel> _allOrders = [];
  bool _isLoading = false;
  OrderTabFilter _tabFilter = OrderTabFilter.assignedToMe;
  Timer? _pollingTimer;
  int _lastKnownUnacceptedCount = -1;
  final Set<String> _notifiedOrderKeys = {};
  int _consecutiveFailures = 0;
  void Function(OrderModel)? onNewOrder;
  void Function(OrderModel)? onNewOrderWaitingConfirmation;
  void Function(OrderModel)? onFoodReady;

  bool get _canFetch =>
      _storage.waiterUser != null &&
      (_storage.isDemoMode ||
          (_storage.token != null &&
              _storage.token!.isNotEmpty &&
              _storage.token != 'offline-fallback-token'));

  OrdersProvider({bool autoLoad = true}) {
    // Only auto-load polling if the waiter is currently logged in with a valid session
    if (autoLoad && _canFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        startPolling();
      });
    }
  }

  bool isOrderForCurrentWaiter(OrderModel o, {bool allowPendingUnassigned = false}) {
    final myWaiterId = _storage.waiterUser?.id;
    if (myWaiterId == null) return true;
    if (o.waiterId == myWaiterId) return true;
    if (o.waiterId != null && o.waiterId != myWaiterId) return false;

    // Table-level assignment to current waiter
    if (o.tableId > 0) {
      final tblWid = ApiClient.getWaiterForTable(o.tableId);
      final tblBwid = ApiClient.getBackupWaiterForTable(o.tableId);
      if (tblWid == myWaiterId || tblBwid == myWaiterId) {
        return true;
      }
    }

    // o.waiterId is null (unassigned floor order)
    if (allowPendingUnassigned && (o.isPendingAcceptance || o.isWaitingConfirmation)) {
      return true;
    }
    return false;
  }

  static void _sortOrdersDescending(List<OrderModel> list) {
    list.sort((a, b) {
      final dateCmp = b.createdAt.compareTo(a.createdAt);
      if (dateCmp != 0) return dateCmp;
      return b.id.compareTo(a.id);
    });
  }

  /// Scoped orders for the logged-in waiter (and pending unassigned orders needing acceptance)
  List<OrderModel> get orders {
    final myWaiterId = _storage.waiterUser?.id;
    if (myWaiterId == null) return _allOrders;
    return _allOrders.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true)).toList();
  }

  /// All restaurant-wide orders from backend API
  List<OrderModel> get allRestaurantOrders => _allOrders;

  bool get isLoading => _isLoading;
  OrderTabFilter get tabFilter => _tabFilter;
  int get lastKnownUnacceptedCount => _lastKnownUnacceptedCount;

  int get unacceptedAssignedCount {
    return _allOrders.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true) && o.isPendingAcceptance).length;
  }

  int get readyToServeCount {
    return _allOrders.where((o) => isOrderForCurrentWaiter(o) && o.isReadyToServe).length;
  }

  List<OrderModel> get filteredOrders {
    final myWaiterId = _storage.waiterUser?.id;

    switch (_tabFilter) {
      case OrderTabFilter.assignedToMe:
        if (myWaiterId == null) return _allOrders;
        return _allOrders.where((o) => o.waiterId == myWaiterId).toList();
      case OrderTabFilter.allActive:
        return _allOrders.where((o) => isOrderForCurrentWaiter(o) && !o.isCompleted && !o.isDeclined).toList();
      case OrderTabFilter.pendingAcceptance:
        return _allOrders.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true) && o.isPendingAcceptance).toList();
      case OrderTabFilter.readyToServe:
        return _allOrders.where((o) => isOrderForCurrentWaiter(o) && o.isReadyToServe).toList();
      case OrderTabFilter.history:
        return _allOrders.where((o) => isOrderForCurrentWaiter(o) && (o.isCompleted || o.isDeclined)).toList();
    }
  }

  void setTabFilter(OrderTabFilter filter) {
    _tabFilter = filter;
    notifyListeners();
  }

  void startPolling() {
    if (!_canFetch) {
      stopPolling();
      return;
    }
    _consecutiveFailures = 0;
    _pollingTimer?.cancel();
    fetchOrders(isSilent: false);

    final interval = _storage.pollIntervalSeconds.clamp(4, 60);
    _pollingTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (!_canFetch) {
        stopPolling();
        return;
      }
      // If server is unreachable or repeatedly unauthenticated, slow down polling to avoid spamming
      if (_consecutiveFailures >= 3 && DateTime.now().second % 30 != 0) {
        return;
      }
      fetchOrders(isSilent: true);
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void onLogout() {
    stopPolling();
    _allOrders = [];
    _notifiedOrderKeys.clear();
    _lastKnownUnacceptedCount = 0;
    _consecutiveFailures = 0;
    notifyListeners();
  }

  Future<void> fetchOrders({bool isSilent = false}) async {
    if (!_canFetch) {
      stopPolling();
      return;
    }

    if (!isSilent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final list = await _api.getRecentOrders();
      _consecutiveFailures = 0;

      // 1. Trigger audio alert when a new order assignment needs acceptance
      final unacceptedList = list.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true) && o.isPendingAcceptance).toList();
      final newUnacceptedOrders = unacceptedList.where((o) {
        final key = o.uuid.isNotEmpty ? o.uuid : o.id.toString();
        return !_notifiedOrderKeys.contains(key);
      }).toList();

      if (newUnacceptedOrders.isNotEmpty) {
        _audio.playOrderAlert();
        if (onNewOrder != null) {
          for (final ord in newUnacceptedOrders) {
            final key = ord.uuid.isNotEmpty ? ord.uuid : ord.id.toString();
            _notifiedOrderKeys.add(key);
            onNewOrder?.call(ord);
          }
        }
      }
      for (final o in unacceptedList) {
        final key = o.uuid.isNotEmpty ? o.uuid : o.id.toString();
        _notifiedOrderKeys.add(key);
      }
      _lastKnownUnacceptedCount = unacceptedList.length;

      // 2. Trigger audio alert when a new order round is waiting for confirmation
      final waitingList = list.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true) && o.isWaitingConfirmation).toList();
      final newWaitingOrders = waitingList.where((o) {
        final key = 'conf_${o.uuid.isNotEmpty ? o.uuid : o.id}';
        return !_notifiedOrderKeys.contains(key);
      }).toList();

      if (newWaitingOrders.isNotEmpty) {
        _audio.playOrderAlert();
        for (final ord in newWaitingOrders) {
          final key = 'conf_${ord.uuid.isNotEmpty ? ord.uuid : ord.id}';
          _notifiedOrderKeys.add(key);
          onNewOrderWaitingConfirmation?.call(ord);
        }
      }
      for (final o in waitingList) {
        final key = 'conf_${o.uuid.isNotEmpty ? o.uuid : o.id}';
        _notifiedOrderKeys.add(key);
      }

      // 3. Check for ready to serve orders
      final readyList = list.where((o) => isOrderForCurrentWaiter(o, allowPendingUnassigned: true) && o.isReadyToServe).toList();
      final newReadyOrders = readyList.where((o) {
        final key = 'ready_${o.uuid.isNotEmpty ? o.uuid : o.id}';
        return !_notifiedOrderKeys.contains(key);
      }).toList();

      if (newReadyOrders.isNotEmpty) {
        _audio.playBell();
        _audio.vibrateOrderAlert();
        for (final ord in newReadyOrders) {
          final key = 'ready_${ord.uuid.isNotEmpty ? ord.uuid : ord.id}';
          _notifiedOrderKeys.add(key);
          onFoodReady?.call(ord);
        }
      }
      for (final o in readyList) {
        final key = 'ready_${o.uuid.isNotEmpty ? o.uuid : o.id}';
        _notifiedOrderKeys.add(key);
      }

      _allOrders = List<OrderModel>.from(list);
      _sortOrdersDescending(_allOrders);
    } catch (e) {
      _consecutiveFailures++;
    } finally {
      if (!isSilent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  /// Accept order assignment: POST /orders/{uuid}/waiter/status
  Future<bool> acceptOrder(String orderUuid) async {
    // 1. Optimistic update
    final index = _allOrders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
    OrderModel? original;
    if (index != -1) {
      original = _allOrders[index];
      _allOrders[index] = original.copyWith(
        waiterResponse: 'accepted',
        waiterResponseAt: DateTime.now(),
      );
      notifyListeners();
    }
    _audio.playSuccess();

    // 2. Network dispatch
    final success = await _api.acceptOrder(orderUuid);
    if (!success && original != null) {
      final curIdx = _allOrders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
      if (curIdx != -1) {
        _allOrders[curIdx] = original;
        notifyListeners();
      }
    } else {
      await fetchOrders(isSilent: true);
    }
    return success;
  }

  /// Decline order assignment: POST /orders/{uuid}/waiter/status
  Future<bool> declineOrder(String orderUuid, {String? reason}) async {
    // 1. Optimistic update
    final index = _allOrders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
    OrderModel? original;
    if (index != -1) {
      original = _allOrders[index];
      _allOrders[index] = original.copyWith(
        waiterResponse: 'declined',
        waiterResponseAt: DateTime.now(),
      );
      notifyListeners();
    }

    // 2. Network dispatch
    final success = await _api.declineOrder(orderUuid, reason: reason);
    if (!success && original != null) {
      final curIdx = _allOrders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
      if (curIdx != -1) {
        _allOrders[curIdx] = original;
        notifyListeners();
      }
    } else {
      await fetchOrders(isSilent: true);
    }
    return success;
  }

  /// Reassign waiter: POST /api/v1/waiter/pos/orders/{orderId}/waiter
  Future<bool> updateOrderWaiter(dynamic orderId, int? waiterId) async {
    final success = await _api.updateOrderWaiter(orderId, waiterId);
    if (success) {
      await fetchOrders(isSilent: true);
    }
    return success;
  }

  /// Optimistically update an order's status/paymentStatus in local state.
  void optimisticUpdateOrderStatus(
    dynamic orderId, {
    String? orderStatus,
    String? paymentStatus,
  }) {
    final idx = _allOrders.indexWhere((o) => o.id.toString() == orderId.toString());
    if (idx != -1) {
      _allOrders[idx] = _allOrders[idx].copyWith(
        orderStatus: orderStatus,
        paymentStatus: paymentStatus,
      );
      notifyListeners();
    }
  }

  /// Mark order served: POST /api/v1/waiter/pos/orders/{id}/status
  Future<bool> markOrderServed(dynamic orderId) async {
    final idx = _allOrders.indexWhere((o) => o.id.toString() == orderId.toString());
    final original = idx != -1 ? _allOrders[idx] : null;
    if (original != null) {
      _allOrders[idx] = original.copyWith(orderStatus: 'served');
      notifyListeners();
    }

    final success = await _api.markOrderServed(orderId);
    if (success) {
      _audio.playSuccess();
      await fetchOrders(isSilent: true);
    } else if (original != null) {
      final curIdx = _allOrders.indexWhere((o) => o.id.toString() == orderId.toString());
      if (curIdx != -1) {
        _allOrders[curIdx] = original;
        notifyListeners();
      }
    }
    return success;
  }

  /// Update order status: POST /api/v1/waiter/pos/orders/{id}/status
  Future<bool> updateOrderStatus(dynamic orderId, String status) async {
    final success = await _api.updatePosOrderStatus(orderId, status);
    if (success) {
      _audio.playSuccess();
      await fetchOrders(isSilent: true);
    }
    return success;
  }

  /// Cancel order: POST /api/v1/waiter/pos/orders/{id}/cancel
  Future<bool> cancelOrder(dynamic orderId) async {
    final success = await _api.cancelPosOrder(orderId);
    if (success) {
      await fetchOrders(isSilent: true);
    }
    return success;
  }

  @visibleForTesting
  void setOrdersForTesting(List<OrderModel> orders) {
    _allOrders = List<OrderModel>.from(orders);
    _sortOrdersDescending(_allOrders);
    notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
