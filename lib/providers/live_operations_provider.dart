import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';
import '../models/notification_summary_model.dart';

enum LiveOpType { foodReady, needsConfirmation, callWaiter, requestBill }

class LiveOpNotification {
  final String id;
  final LiveOpType type;
  final String title;
  final String subtitle;
  final String tableCode;
  final int? tableId;
  final int? orderId;
  final int? kotId;
  final DateTime timestamp;
  bool isRead;
  bool isCompleted;

  LiveOpNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.tableCode,
    this.tableId,
    this.orderId,
    this.kotId,
    DateTime? timestamp,
    this.isRead = false,
    this.isCompleted = false,
  }) : timestamp = timestamp ?? DateTime.now();
}

class LiveOperationsProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final AudioService _audio = AudioService();
  final StorageService _storage = StorageService.instance;

  NotificationSummaryModel? _summary;
  bool _isLoading = false;
  Timer? _pollingTimer;
  final Set<int> _servingKotIds = {};

  bool isServingKot(int kotId) => _servingKotIds.contains(kotId);

  final Set<int> _notifiedReadyKotIds = {};
  final Set<int> _notifiedConfirmationKotIds = {};
  final List<LiveOpNotification> _notifications = [];

  void Function(ReadyToServeItem item)? onFoodReady;
  void Function(NeedsConfirmationItem item)? onNeedsConfirmation;
  void Function(String message, String type)? onBannerAlert;

  NotificationSummaryModel? get summary => _summary;
  bool get isLoading => _isLoading;
  List<LiveOpNotification> get notifications => List.unmodifiable(_notifications);

  int get totalOperationsCount => readyToServeCount + needsConfirmationCount + callWaiterCount + requestBillCount;
  int get readyToServeCount => readyToServeList.length;
  int get needsConfirmationCount => needsConfirmationList.length;
  int get callWaiterCount => _summary?.callWaiterCount ?? 0;
  int get requestBillCount => _summary?.requestBillCount ?? 0;
  int get unreadNotificationsCount => _notifications.where((n) => !n.isRead && !n.isCompleted).length;

  List<ReadyToServeItem> get readyToServeList {
    final raw = _summary?.readyToServe ?? [];
    final myWaiterId = _storage.waiterUser?.id;
    if (myWaiterId == null) return raw;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    return raw
        .where((item) => ApiClient.isOrderBelongingToWaiter(
              item.orderId,
              myWaiterId,
              tableId: item.tableId,
              allowUnassigned: !hasAssigned,
            ))
        .toList();
  }

  List<NeedsConfirmationItem> get needsConfirmationList {
    final raw = _summary?.needsConfirmation ?? [];
    final myWaiterId = _storage.waiterUser?.id;
    if (myWaiterId == null) return raw;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    return raw.where((item) {
      final tableUnassigned = item.tableId > 0 &&
          ApiClient.getWaiterForTable(item.tableId) == null &&
          ApiClient.getBackupWaiterForTable(item.tableId) == null;
      return ApiClient.isOrderBelongingToWaiter(
        item.orderId,
        myWaiterId,
        tableId: item.tableId,
        allowUnassigned: !hasAssigned || tableUnassigned,
      );
    }).toList();
  }

  bool get _canFetch =>
      _storage.isDemoMode ||
      (_storage.waiterUser != null &&
          _storage.token != null &&
          _storage.token!.isNotEmpty &&
          _storage.token != 'offline-fallback-token');

  LiveOperationsProvider({bool autoLoad = true}) {
    if (autoLoad && _canFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        startPolling();
      });
    }
  }

  void startPolling() {
    _pollingTimer?.cancel();
    fetchSummary(isSilent: false);

    final interval = _storage.pollIntervalSeconds.clamp(4, 30);
    _pollingTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (!_canFetch) {
        stopPolling();
        return;
      }
      fetchSummary(isSilent: true);
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void onLogout() {
    stopPolling();
    _summary = null;
    _notifiedReadyKotIds.clear();
    _notifiedConfirmationKotIds.clear();
    _notifications.clear();
    notifyListeners();
  }

  Future<void> fetchSummary({bool isSilent = false}) async {
    if (!_canFetch) return;

    if (!isSilent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final res = await _api.getNotificationsSummary();
      if (res != null) {
        final myWaiterId = _storage.waiterUser?.id;
        final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);

        // Merge pending confirmations directly if summary endpoint returned empty list
        var confList = List<NeedsConfirmationItem>.from(res.needsConfirmation);
        if (confList.isEmpty) {
          try {
            final pending = await _api.getPendingConfirmations();
            for (final p in pending.where((p) => p.isWaitingConfirmation)) {
              confList.add(
                NeedsConfirmationItem(
                  kotId: p.kotId > 0 ? p.kotId : p.id,
                  orderId: p.orderId,
                  tableId: p.tableId,
                  tableCode: p.tableNumber,
                  waitingSeconds: p.waitingSeconds > 0
                      ? p.waitingSeconds
                      : DateTime.now().difference(p.createdAt).inSeconds.clamp(0, 86400),
                  receivedAt: p.createdAt,
                ),
              );
            }
          } catch (_) {}
        }

        _summary = NotificationSummaryModel(
          callWaiterCount: res.callWaiterCount,
          requestBillCount: res.requestBillCount,
          needsConfirmationCount: confList.length > res.needsConfirmationCount ? confList.length : res.needsConfirmationCount,
          readyToServeCount: res.readyToServeCount,
          readyToServe: res.readyToServe,
          needsConfirmation: confList,
          requests: res.requests,
          serverTime: res.serverTime,
        );

        // 1. Detect New Ready-to-Serve Food Items (filtered for this waiter)
        for (final item in _summary!.readyToServe) {
          final isForMe = ApiClient.isOrderBelongingToWaiter(
            item.orderId,
            myWaiterId,
            tableId: item.tableId,
            allowUnassigned: !hasAssigned,
          );
          if (!isForMe) continue;

          if (!_notifiedReadyKotIds.contains(item.kotId)) {
            _notifiedReadyKotIds.add(item.kotId);

            // Add to persistent notifications list
            _notifications.insert(
              0,
              LiveOpNotification(
                id: 'ready_${item.kotId}',
                type: LiveOpType.foodReady,
                title: '🍲 Food Ready: Table ${item.tableCode}',
                subtitle: 'KOT #${item.kotId} • Ready for service',
                tableCode: item.tableCode,
                tableId: item.tableId,
                orderId: item.orderId,
                kotId: item.kotId,
              ),
            );

            // Trigger alerts
            _audio.playBell();
            _audio.vibrateOrderAlert();
            onFoodReady?.call(item);
          }
        }

        // Clean up resolved ready KOTs
        final activeReadyKotIds = _summary!.readyToServe.map((e) => e.kotId).toSet();
        _notifiedReadyKotIds.removeWhere((id) => !activeReadyKotIds.contains(id));
        for (final notif in _notifications) {
          if (notif.type == LiveOpType.foodReady && notif.kotId != null && !activeReadyKotIds.contains(notif.kotId)) {
            notif.isCompleted = true;
          }
        }

        // 2. Detect New Needs-Confirmation Orders (filtered for this waiter)
        for (final item in _summary!.needsConfirmation) {
          final tableUnassigned = item.tableId > 0 &&
              ApiClient.getWaiterForTable(item.tableId) == null &&
              ApiClient.getBackupWaiterForTable(item.tableId) == null;
          final isForMe = ApiClient.isOrderBelongingToWaiter(
            item.orderId,
            myWaiterId,
            tableId: item.tableId,
            allowUnassigned: !hasAssigned || tableUnassigned,
          );
          if (!isForMe) continue;

          if (!_notifiedConfirmationKotIds.contains(item.kotId)) {
            _notifiedConfirmationKotIds.add(item.kotId);

            _notifications.insert(
              0,
              LiveOpNotification(
                id: 'conf_${item.kotId}',
                type: LiveOpType.needsConfirmation,
                title: '⚡ New Order Round: Table ${item.tableCode}',
                subtitle: 'KOT #${item.kotId} • Waiting for waiter confirmation',
                tableCode: item.tableCode,
                tableId: item.tableId,
                orderId: item.orderId,
                kotId: item.kotId,
              ),
            );

            _audio.playOrderAlert();
            onNeedsConfirmation?.call(item);
          }
        }

        final activeConfKotIds = _summary!.needsConfirmation.map((e) => e.kotId).toSet();
        _notifiedConfirmationKotIds.removeWhere((id) => !activeConfKotIds.contains(id));
        for (final notif in _notifications) {
          if (notif.type == LiveOpType.needsConfirmation && notif.kotId != null && !activeConfKotIds.contains(notif.kotId)) {
            notif.isCompleted = true;
          }
        }
      }
    } catch (e) {
      debugPrint('LiveOperationsProvider fetchSummary error: $e');
    } finally {
      if (!isSilent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  /// Optimistically remove matching ready-to-serve items and mark notifications completed.
  void optimisticMarkServed({int? kotId, int? orderId, int? tableId}) {
    bool changed = false;
    if (_summary != null) {
      final remaining = _summary!.readyToServe.where((item) {
        final matchKot = kotId != null && kotId > 0 && item.kotId == kotId;
        final matchOrder = orderId != null && orderId > 0 && item.orderId == orderId;
        final matchTable = tableId != null && tableId > 0 && item.tableId == tableId;
        return !(matchKot || matchOrder || matchTable);
      }).toList();
      if (remaining.length != _summary!.readyToServe.length) {
        _summary = _summary!.copyWith(
          readyToServe: remaining,
          readyToServeCount: remaining.length,
        );
        changed = true;
      }
    }

    for (final n in _notifications) {
      final matchKot = kotId != null && kotId > 0 && n.kotId == kotId;
      final matchOrder = orderId != null && orderId > 0 && n.orderId == orderId;
      final matchTable = tableId != null && tableId > 0 && n.tableId == tableId;
      if ((matchKot || matchOrder || matchTable) && (!n.isCompleted || !n.isRead)) {
        n.isCompleted = true;
        n.isRead = true;
        changed = true;
      }
    }

    if (changed) {
      notifyListeners();
    }
  }

  /// Mark ready food as served (updates both KOT and Order on backend)
  Future<bool> markServed({required int kotId, required int orderId}) async {
    if (kotId > 0 && _servingKotIds.contains(kotId)) {
      return false;
    }
    final backupSummary = _summary;
    if (kotId > 0) {
      _servingKotIds.add(kotId);
    }
    optimisticMarkServed(kotId: kotId, orderId: orderId);
    notifyListeners();

    try {
      final results = await Future.wait<bool>([
        if (kotId > 0) _api.updateKotStatus(kotId, 'served') else Future.value(false),
        if (orderId > 0) _api.updatePosOrderStatus(orderId, 'served') else Future.value(false),
      ]);
      final kotOk = results[0];
      final ordOk = results[1];

      if (kotOk || ordOk) {
        _audio.playSuccess();
        await fetchSummary(isSilent: true);
        return true;
      }

      _summary = backupSummary;
      return false;
    } catch (e) {
      debugPrint('LiveOperationsProvider markServed error: $e');
      _summary = backupSummary;
      return false;
    } finally {
      if (kotId > 0) {
        _servingKotIds.remove(kotId);
      }
      notifyListeners();
    }
  }

  /// Confirm guest KOT round directly
  Future<bool> confirmKot(int kotId) async {
    try {
      final ok = await _api.confirmKot(kotId);
      if (ok) {
        _audio.playSuccess();
        for (final n in _notifications) {
          if (n.kotId == kotId) {
            n.isCompleted = true;
            n.isRead = true;
          }
        }
        await fetchSummary(isSilent: true);
      }
      return ok;
    } catch (e) {
      debugPrint('LiveOperationsProvider confirmKot error: $e');
      return false;
    }
  }

  void markNotificationRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx].isRead = true;
      notifyListeners();
    }
  }

  void markAllRead() {
    for (final n in _notifications) {
      n.isRead = true;
    }
    notifyListeners();
  }

  void clearNotification(String id) {
    _notifications.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  void clearAllCompleted() {
    _notifications.removeWhere((n) => n.isCompleted);
    notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
