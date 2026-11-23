import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/waiter_model.dart';

class StorageService {
  static StorageService? _instance;
  late final SharedPreferences _prefs;

  StorageService._(this._prefs);

  static Future<StorageService> init() async {
    if (_instance == null) {
      final prefs = await SharedPreferences.getInstance();
      _instance = StorageService._(prefs);
    }
    return _instance!;
  }

  static StorageService get instance {
    if (_instance == null) {
      throw StateError('StorageService not initialized. Call init() first.');
    }
    return _instance!;
  }

  // Base URL
  static const String _keyBaseUrl = 'server_base_url';
  static const String defaultBaseUrl = 'https://bhojify.45-129-86-101.nip.io';

  String get baseUrl {
    final saved = _prefs.getString(_keyBaseUrl);
    if (saved == null || saved.isEmpty || saved.contains('resteraunt.n2nhostings.com')) {
      return defaultBaseUrl;
    }
    return saved;
  }

  /// Returns the server base origin without path segments (e.g. "https://bhojify.45-129-87-65.nip.io")
  String get baseOrigin {
    try {
      final uri = Uri.parse(baseUrl);
      if (uri.hasScheme && uri.host.isNotEmpty) {
        final portPart = uri.hasPort ? ':${uri.port}' : '';
        return '${uri.scheme}://${uri.host}$portPart';
      }
    } catch (_) {}
    return baseUrl;
  }

  Future<void> setBaseUrl(String url) async => _prefs.setString(_keyBaseUrl, url);

  // Auth Token
  static const String _keyToken = 'auth_token';
  String? get token => _prefs.getString(_keyToken);
  bool get isAuthenticated =>
      token != null && token!.isNotEmpty && token != 'offline-fallback-token';
  Future<void> setToken(String? token) async {
    if (token == null) {
      await _prefs.remove(_keyToken);
    } else {
      await _prefs.setString(_keyToken, token);
    }
  }

  // Active Branch
  static const String _keyBranchId = 'active_branch_id';
  int? get branchId {
    final val = _prefs.get(_keyBranchId);
    if (val is int) return val;
    if (val is String) return int.tryParse(val);
    return null;
  }
  Future<void> setBranchId(int? id) async {
    if (id == null) {
      await _prefs.remove(_keyBranchId);
    } else {
      await _prefs.setInt(_keyBranchId, id);
    }
  }

  static const String _keyBranchName = 'active_branch_name';
  String? get branchName => _prefs.getString(_keyBranchName);
  Future<void> setBranchName(String? name) async {
    if (name == null) {
      await _prefs.remove(_keyBranchName);
    } else {
      await _prefs.setString(_keyBranchName, name);
    }
  }

  // Available Branches
  static const String _keyBranches = 'available_branches';
  List<Map<String, dynamic>> get branches {
    final str = _prefs.getString(_keyBranches);
    if (str == null || str.isEmpty) return [];
    try {
      final list = jsonDecode(str);
      if (list is List) {
        return list.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (_) {
      return [];
    }
  }
  Future<void> setBranches(List<dynamic> branchList) async {
    await _prefs.setString(_keyBranches, jsonEncode(branchList));
  }

  // Permissions
  static const String _keyPermissions = 'user_permissions';
  List<String> get permissions => _prefs.getStringList(_keyPermissions) ?? [];
  Future<void> setPermissions(List<String> perms) async =>
      _prefs.setStringList(_keyPermissions, perms);

  bool hasPermission(String perm) => permissions.contains(perm);

  // Restaurant details
  static const String _keyRestaurant = 'restaurant_details';
  Map<String, dynamic>? get restaurant {
    final str = _prefs.getString(_keyRestaurant);
    if (str == null || str.isEmpty) return null;
    try {
      final map = jsonDecode(str);
      return map is Map<String, dynamic> ? map : null;
    } catch (_) {
      return null;
    }
  }

  String get currencySymbol => restaurant?['currency_symbol']?.toString() ?? '₹';
  Future<void> setRestaurant(Map<String, dynamic>? data) async {
    if (data == null) {
      await _prefs.remove(_keyRestaurant);
    } else {
      await _prefs.setString(_keyRestaurant, jsonEncode(data));
    }
  }

  // Current Waiter
  static const String _keyWaiterUser = 'waiter_user';
  WaiterModel? get waiterUser {
    final str = _prefs.getString(_keyWaiterUser);
    if (str == null || str.isEmpty) return null;
    try {
      final map = jsonDecode(str);
      return WaiterModel.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> setWaiterUser(WaiterModel? waiter) async {
    if (waiter == null) {
      await _prefs.remove(_keyWaiterUser);
    } else {
      await _prefs.setString(_keyWaiterUser, jsonEncode(waiter.toJson()));
    }
  }

  // Demo Mode (defaults to false for production live backend)
  static const String _keyDemoMode = 'is_demo_mode';
  bool get isDemoMode => _prefs.getBool(_keyDemoMode) ?? false;
  Future<void> setDemoMode(bool value) async => _prefs.setBool(_keyDemoMode, value);

  // Theme Mode ('system', 'light', 'dark')
  static const String _keyThemeMode = 'app_theme_mode';
  String get themeMode => _prefs.getString(_keyThemeMode) ?? 'dark';
  Future<void> setThemeMode(String mode) async =>
      _prefs.setString(_keyThemeMode, mode);

  // Audio & Notification Preferences
  static const String _keySoundEnabled = 'sound_enabled';
  bool get isSoundEnabled => _prefs.getBool(_keySoundEnabled) ?? true;
  Future<void> setSoundEnabled(bool value) async => _prefs.setBool(_keySoundEnabled, value);

  static const String _keyInAppNotificationsEnabled = 'in_app_notifications_enabled';
  bool get isInAppNotificationsEnabled => _prefs.getBool(_keyInAppNotificationsEnabled) ?? true;
  Future<void> setInAppNotificationsEnabled(bool value) async => _prefs.setBool(_keyInAppNotificationsEnabled, value);

  static const String _keyVibrationEnabled = 'vibration_enabled';
  bool get isVibrationEnabled => _prefs.getBool(_keyVibrationEnabled) ?? true;
  Future<void> setVibrationEnabled(bool value) async => _prefs.setBool(_keyVibrationEnabled, value);

  static const String _keySoundVolume = 'sound_volume';
  double get soundVolume => _prefs.getDouble(_keySoundVolume) ?? 0.9;
  Future<void> setSoundVolume(double value) async => _prefs.setDouble(_keySoundVolume, value);

  // Polling Interval
  static const String _keyPollInterval = 'poll_interval_seconds';
  int get pollIntervalSeconds => _prefs.getInt(_keyPollInterval) ?? 5;
  Future<void> setPollIntervalSeconds(int value) async =>
      _prefs.setInt(_keyPollInterval, value);

  // Table View Type ('list', 'grid', 'layout') - Matches Web localStorage 'table_view_type'
  static const String _keyTableViewType = 'table_view_type';
  String get tableViewType => _prefs.getString(_keyTableViewType) ?? 'list';
  Future<void> setTableViewType(String value) async =>
      _prefs.setString(_keyTableViewType, value);

  // Offline Queued Orders
  static const String _keyOfflineOrders = 'offline_queued_orders';
  List<Map<String, dynamic>> get offlineOrders {
    final list = _prefs.getStringList(_keyOfflineOrders) ?? [];
    return list.map((e) => jsonDecode(e) as Map<String, dynamic>).toList();
  }

  Future<void> addOfflineOrder(Map<String, dynamic> orderJson) async {
    final current = offlineOrders;
    current.add(orderJson);
    final strings = current.map((e) => jsonEncode(e)).toList();
    await _prefs.setStringList(_keyOfflineOrders, strings);
  }

  Future<void> clearOfflineOrders() async {
    await _prefs.remove(_keyOfflineOrders);
  }

  // Clear session on logout
  Future<void> clearAuth() async {
    await _prefs.remove(_keyToken);
    await _prefs.remove(_keyWaiterUser);
    await _prefs.remove(_keyBranchId);
    await _prefs.remove(_keyBranchName);
    await _prefs.remove(_keyBranches);
    await _prefs.remove(_keyPermissions);
    await _prefs.remove(_keyRestaurant);
    await _prefs.remove(_keyCookies);
    await _prefs.remove(_keyCsrfToken);
    await _prefs.remove(_keyUserPassword);
    await _prefs.remove(_keyCompletedRequests);
    await _prefs.remove(_keyAttendedRequests);
  }

  // Completed & Attended Waiter Request IDs
  static const String _keyCompletedRequests = 'completed_request_ids';
  static const String _keyAttendedRequests = 'attended_request_ids';

  List<int> get completedRequestIds {
    final list = _prefs.getStringList(_keyCompletedRequests) ?? [];
    return list.map((e) => int.tryParse(e)).whereType<int>().toList();
  }

  Future<void> addCompletedRequestId(int id) async {
    final list = _prefs.getStringList(_keyCompletedRequests) ?? [];
    final idStr = id.toString();
    if (!list.contains(idStr)) {
      list.add(idStr);
      await _prefs.setStringList(_keyCompletedRequests, list);
    }
  }

  List<int> get attendedRequestIds {
    final list = _prefs.getStringList(_keyAttendedRequests) ?? [];
    return list.map((e) => int.tryParse(e)).whereType<int>().toList();
  }

  Future<void> addAttendedRequestId(int id) async {
    final list = _prefs.getStringList(_keyAttendedRequests) ?? [];
    final idStr = id.toString();
    if (!list.contains(idStr)) {
      list.add(idStr);
      await _prefs.setStringList(_keyAttendedRequests, list);
    }
  }

  Future<void> clearRequestTracking() async {
    await _prefs.remove(_keyCompletedRequests);
    await _prefs.remove(_keyAttendedRequests);
  }

  // Stored password for transparent web session renewal
  static const String _keyUserPassword = 'user_password';
  String? get userPassword => _prefs.getString(_keyUserPassword);
  Future<void> setUserPassword(String? pwd) async {
    if (pwd == null) {
      await _prefs.remove(_keyUserPassword);
    } else {
      await _prefs.setString(_keyUserPassword, pwd);
    }
  }

  // Session Cookies (for Laravel web & API authentication)
  static const String _keyCookies = 'session_cookies';
  Map<String, String> get cookies {
    final str = _prefs.getString(_keyCookies);
    if (str == null || str.isEmpty) return {};
    try {
      final map = jsonDecode(str);
      if (map is Map) {
        return map.map((k, v) => MapEntry(k.toString(), v.toString()));
      }
      return {};
    } catch (_) {
      return {};
    }
  }

  Future<void> setCookies(Map<String, String> cookies) async {
    await _prefs.setString(_keyCookies, jsonEncode(cookies));
  }

  Future<void> clearCookies() async {
    await _prefs.remove(_keyCookies);
  }

  // CSRF Token (for Laravel web session & status endpoints)
  static const String _keyCsrfToken = 'csrf_token';
  String? get csrfToken => _prefs.getString(_keyCsrfToken);
  Future<void> setCsrfToken(String? token) async {
    if (token == null) {
      await _prefs.remove(_keyCsrfToken);
    } else {
      await _prefs.setString(_keyCsrfToken, token);
    }
  }
}
