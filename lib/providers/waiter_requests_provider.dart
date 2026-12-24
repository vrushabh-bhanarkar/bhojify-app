import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';
import '../models/waiter_request_model.dart';

enum RequestFilter { all, pending, attended, completed, myTables }

class WaiterRequestsProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final AudioService _audio = AudioService();
  final StorageService _storage = StorageService.instance;

  List<WaiterRequestModel> _requests = [];
  bool _isLoading = false;
  bool _isAutoRefresh = true;
  RequestFilter _activeFilter = RequestFilter.all;
  Timer? _pollingTimer;
  int _lastKnownPendingCount = -1;
  final Set<int> _notifiedRequestIds = {};
  int _consecutiveFailures = 0;
  void Function(WaiterRequestModel)? onNewRequest;

  bool get _canFetch =>
      _storage.waiterUser != null &&
      (_storage.isDemoMode ||
          (_storage.token != null &&
              _storage.token!.isNotEmpty &&
              _storage.token != 'offline-fallback-token'));

  WaiterRequestsProvider({bool autoLoad = true}) {
    // Only auto-load polling if the waiter is currently logged in with a valid session
    if (autoLoad && _canFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        startRealtimePolling();
      });
    }
  }

  List<WaiterRequestModel> get requests => _requests;
  bool get isLoading => _isLoading;
  bool get isAutoRefresh => _isAutoRefresh;
  int get pollingIntervalSeconds => _storage.pollIntervalSeconds;
  RequestFilter get activeFilter => _activeFilter;
  int get lastKnownPendingCount => _lastKnownPendingCount;

  int get pendingCount {
    final myWaiterId = _storage.waiterUser?.id;
    return _requests.where((r) {
      if (!r.isPending) return false;
      if (myWaiterId != null) {
        if (r.waiterId != null && r.waiterId != myWaiterId) return false;
        final tblWid = ApiClient.getWaiterForTable(r.tableId);
        if (tblWid != null && tblWid != myWaiterId) return false;
      }
      return true;
    }).length;
  }
  int get attendedCount => _requests.where((r) => r.isAttended).length;

  List<WaiterRequestModel> get filteredRequests {
    final myWaiterId = _storage.waiterUser?.id;

    switch (_activeFilter) {
      case RequestFilter.all:
        return _requests;
      case RequestFilter.pending:
        return _requests.where((r) => r.isPending).toList();
      case RequestFilter.attended:
        return _requests.where((r) => r.isAttended).toList();
      case RequestFilter.completed:
        return _requests.where((r) => r.isCompleted).toList();
      case RequestFilter.myTables:
        if (myWaiterId == null) return _requests;
        return _requests.where((r) => r.waiterId == myWaiterId).toList();
    }
  }

  void setFilter(RequestFilter filter) {
    _activeFilter = filter;
    notifyListeners();
  }

  void toggleAutoRefresh(bool enabled) {
    _isAutoRefresh = enabled;
    if (_isAutoRefresh) {
      startRealtimePolling();
    } else {
      stopPolling();
    }
    notifyListeners();
  }

  void setPollingInterval(int seconds) {
    _storage.setPollIntervalSeconds(seconds);
    if (_isAutoRefresh) {
      startRealtimePolling();
    } else {
      notifyListeners();
    }
  }

  void startRealtimePolling() {
    if (!_canFetch || !_isAutoRefresh) {
      stopPolling();
      return;
    }
    _consecutiveFailures = 0;
    _pollingTimer?.cancel();
    fetchRequests(isSilent: false);

    final interval = _storage.pollIntervalSeconds.clamp(4, 60);
    _pollingTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (!_canFetch || !_isAutoRefresh) {
        stopPolling();
        return;
      }
      // If server is unreachable or repeatedly unauthenticated, slow down polling to avoid spamming
      if (_consecutiveFailures >= 3 && DateTime.now().second % 30 != 0) {
        return;
      }
      fetchRequests(isSilent: true);
    });
  }

  void stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void onLogout() {
    stopPolling();
    _requests = [];
    _notifiedRequestIds.clear();
    _lastKnownPendingCount = 0;
    _consecutiveFailures = 0;
    notifyListeners();
  }

  Future<void> fetchRequests({bool isSilent = false}) async {
    if (!_canFetch) {
      stopPolling();
      return;
    }

    if (!isSilent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final list = await _api.getWaiterRequests();
      _consecutiveFailures = 0;

      // Check for incoming waiter requests: Livewire handleNewWaiterRequest()
      final myWaiterId = _storage.waiterUser?.id;
      final pendingList = list.where((r) {
        if (!r.isPending) return false;
        if (myWaiterId != null) {
          if (r.waiterId != null && r.waiterId != myWaiterId) return false;
          final tblWid = ApiClient.getWaiterForTable(r.tableId);
          if (tblWid != null && tblWid != myWaiterId) return false;
        }
        return true;
      }).toList();
      final newPendingRequests = pendingList.where((r) => !_notifiedRequestIds.contains(r.id)).toList();

      if (newPendingRequests.isNotEmpty) {
        // Play dining bell chime & vibrate!
        _audio.playBell();
        _audio.vibrateWaiterRequest();
        if (onNewRequest != null) {
          for (final req in newPendingRequests) {
            _notifiedRequestIds.add(req.id);
            onNewRequest?.call(req);
          }
        }
      }
      for (final r in pendingList) {
        _notifiedRequestIds.add(r.id);
      }
      _lastKnownPendingCount = pendingList.length;

      _requests = list;
    } catch (e) {
      _consecutiveFailures++;
    } finally {
      if (!isSilent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  /// Livewire Action: App\Livewire\Dashboard\ActiveWaiterRequests -> attended($data)
  Future<bool> markAttended(int requestId) async {
    final idx = _requests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      _requests[idx] = _requests[idx].copyWith(
        status: 'attended',
        attendedAt: DateTime.now(),
        waiterId: _storage.waiterUser?.id,
        waiterName: _storage.waiterUser?.name,
      );
      notifyListeners();
    }
    _audio.playSuccess();

    final myWaiter = _storage.waiterUser;
    final success = await _api.updateWaiterRequestStatus(
      requestId: requestId,
      status: 'attended',
      waiterId: myWaiter?.id,
    );

    await fetchRequests(isSilent: true);
    return success;
  }

  /// Complete Waiter Request: POST /api/v1/waiter/waiter-requests/{id}/complete
  Future<bool> markCompleted(int requestId) async {
    final idx = _requests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      _requests[idx] = _requests[idx].copyWith(
        status: 'completed',
        completedAt: DateTime.now(),
      );
      notifyListeners();
    }
    _audio.playSuccess();

    final success = await _api.completeWaiterRequest(requestId);
    await fetchRequests(isSilent: true);
    return success;
  }

  /// Create new service request
  Future<bool> createRequest({
    required int tableId,
    required String tableNumber,
    required String note,
    String type = 'water',
    String area = 'Main Dining',
    int? waiterId,
    String? waiterName,
  }) async {
    final res = await _api.createWaiterRequest(
      tableId: tableId,
      tableNumber: tableNumber,
      note: note,
      type: type,
      area: area,
      waiterId: waiterId,
      waiterName: waiterName,
    );
    if (res != null) {
      _audio.playSuccess();
      await fetchRequests(isSilent: true);
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    stopPolling();
    super.dispose();
  }
}
