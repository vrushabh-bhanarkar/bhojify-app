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

  List<OrderModel> _orders = [];
  bool _isLoading = false;
  OrderTabFilter _tabFilter = OrderTabFilter.assignedToMe;
  Timer? _pollingTimer;
  int _lastKnownUnacceptedCount = -1;
  final Set<String> _notifiedOrderKeys = {};
  int _consecutiveFailures = 0;
  void Function(OrderModel)? onNewOrder;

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

  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  OrderTabFilter get tabFilter => _tabFilter;
  int get lastKnownUnacceptedCount => _lastKnownUnacceptedCount;

  int get unacceptedAssignedCount {
    final myWaiterId = _storage.waiterUser?.id;
    return _orders.where((o) => o.waiterId == myWaiterId && o.isPendingAcceptance).length;
  }

  int get readyToServeCount {
    final myWaiterId = _storage.waiterUser?.id;
    return _orders.where((o) => (myWaiterId == null || o.waiterId == myWaiterId) && o.isReadyToServe).length;
  }

  List<OrderModel> get filteredOrders {
    final myWaiterId = _storage.waiterUser?.id;

    switch (_tabFilter) {
      case OrderTabFilter.assignedToMe:
        if (myWaiterId == null) return _orders;
        return _orders.where((o) => o.waiterId == myWaiterId).toList();
      case OrderTabFilter.allActive:
        return _orders.where((o) => !o.isCompleted && !o.isDeclined).toList();
      case OrderTabFilter.pendingAcceptance:
        return _orders.where((o) => o.isPendingAcceptance).toList();
      case OrderTabFilter.readyToServe:
        return _orders.where((o) => o.isReadyToServe).toList();
      case OrderTabFilter.history:
        return _orders.where((o) => o.isCompleted || o.isDeclined).toList();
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
    _orders = [];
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

      // Trigger audio alert when a new order assignment needs acceptance
      final myWaiterId = _storage.waiterUser?.id;
      final unacceptedList = list.where((o) => (o.waiterId == null || o.waiterId == myWaiterId) && o.isPendingAcceptance).toList();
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

      _orders = List<OrderModel>.from(list);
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
    final index = _orders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
    OrderModel? original;
    if (index != -1) {
      original = _orders[index];
      _orders[index] = original.copyWith(
        waiterResponse: 'accepted',
        waiterResponseAt: DateTime.now(),
      );
      notifyListeners();
    }
    _audio.playSuccess();

    // 2. Network dispatch
    final success = await _api.acceptOrder(orderUuid);
    if (!success && original != null) {
      final curIdx = _orders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
      if (curIdx != -1) {
        _orders[curIdx] = original;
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
    final index = _orders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
    OrderModel? original;
    if (index != -1) {
      original = _orders[index];
      _orders[index] = original.copyWith(
        waiterResponse: 'declined',
        waiterResponseAt: DateTime.now(),
      );
      notifyListeners();
    }

    // 2. Network dispatch
    final success = await _api.declineOrder(orderUuid, reason: reason);
    if (!success && original != null) {
      final curIdx = _orders.indexWhere((o) => o.uuid == orderUuid || o.id.toString() == orderUuid);
      if (curIdx != -1) {
        _orders[curIdx] = original;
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

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
