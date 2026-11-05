import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/storage_service.dart';
import '../models/waiter_model.dart';

class AuthProvider extends ChangeNotifier {
  final StorageService _storage = StorageService.instance;
  final ApiClient _api = ApiClient();

  WaiterModel? _currentWaiter;
  List<WaiterModel> _availableWaiters = [];
  bool _isLoading = false;
  String _baseUrl = '';
  bool _isDemoMode = false;

  AuthProvider({bool autoLoad = true}) {
    ApiClient.onUnauthorized = handleUnauthorized;
    _init(autoLoad: autoLoad);
  }

  void handleUnauthorized() {
    _currentWaiter = null;
    notifyListeners();
  }

  WaiterModel? get currentWaiter => _currentWaiter;
  List<WaiterModel> get availableWaiters => _availableWaiters;
  bool get isLoading => _isLoading;
  bool get isAuthenticated {
    if (_isDemoMode) return _currentWaiter != null;
    final token = _storage.token;
    return _currentWaiter != null &&
        token != null &&
        token.isNotEmpty &&
        token != 'offline-fallback-token' &&
        !token.startsWith('waiter-session-');
  }
  String get baseUrl => _baseUrl;
  bool get isDemoMode => _isDemoMode;

  int? get activeBranchId => _storage.branchId;
  String? get activeBranchName => _storage.branchName;
  List<Map<String, dynamic>> get branches => _storage.branches;
  List<String> get permissions => _storage.permissions;
  Map<String, dynamic>? get restaurant => _storage.restaurant;

  void _init({bool autoLoad = true}) {
    _baseUrl = _storage.baseUrl;
    _isDemoMode = _storage.isDemoMode;
    _currentWaiter = _storage.waiterUser;
    if (autoLoad && (_isDemoMode || isAuthenticated)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        loadAvailableWaiters();
      });
    }
  }

  /// POST /api/v1/waiter/login
  Future<bool> loginWithCredentials(String emailOrPhone, String password) async {
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _api.login(emailOrPhone, password);
      if (success) {
        _currentWaiter = _storage.waiterUser;
      }
      return success;
    } catch (e) {
      debugPrint('loginWithCredentials error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// GET /api/v1/waiter/me
  Future<void> refreshProfile() async {
    try {
      await _api.getMe();
      _currentWaiter = _storage.waiterUser;
      notifyListeners();
    } catch (e) {
      debugPrint('refreshProfile error: $e');
    }
  }

  /// POST /api/v1/waiter/switch-branch
  Future<bool> switchBranch(int branchId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final ok = await _api.switchBranch(branchId);
      if (ok) {
        await refreshProfile();
      }
      return ok;
    } catch (e) {
      debugPrint('switchBranch error: $e');
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAvailableWaiters() async {
    _isLoading = true;
    notifyListeners();
    try {
      _availableWaiters = await _api.getWaiters();
      if (_currentWaiter != null) {
        final idx = _availableWaiters.indexWhere((w) => w.id == _currentWaiter!.id);
        if (idx != -1) {
          _currentWaiter = _availableWaiters[idx];
          await _storage.setWaiterUser(_currentWaiter);
        }
      }
    } catch (e) {
      debugPrint('Error loading waiters: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectWaiter(WaiterModel waiter, {String? token}) async {
    _currentWaiter = waiter;
    await _storage.setWaiterUser(waiter);
    await _storage.setToken(token ?? 'waiter-session-${waiter.id}');
    notifyListeners();
  }

  Future<void> updateBaseUrl(String newUrl) async {
    _baseUrl = newUrl;
    await _storage.setBaseUrl(newUrl);
    _api.updateBaseUrl(newUrl);
    notifyListeners();
  }

  Future<void> toggleDemoMode(bool enable) async {
    _isDemoMode = enable;
    await _storage.setDemoMode(enable);
    await loadAvailableWaiters();
    notifyListeners();
  }

  Future<void> logout() async {
    _currentWaiter = null;
    await _api.logout();
    notifyListeners();
  }
}
