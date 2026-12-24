import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../services/storage_service.dart';
import '../utils/date_time_utils.dart';
import 'api_endpoints.dart';
import 'mock_restaurant_data.dart';
import '../../models/waiter_model.dart';
import '../../models/waiter_request_model.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/bootstrap_data_model.dart';
import '../../models/notification_summary_model.dart';
import '../../models/pending_confirmation_model.dart';
import '../../models/bill_model.dart';
import '../../models/offer_model.dart';
import '../../models/table_assignment_model.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  static ApiClient get instance => _instance;
  ApiClient._internal() {
    _initDio();
  }

  /// Global callback invoked when any protected API endpoint returns 401 Unauthorized
  static VoidCallback? onUnauthorized;

  /// Network quality hooks for ConnectivityProvider
  static void Function(int elapsedMs)? onRequestLatency;
  static void Function(DioExceptionType type)? onNetworkFailure;

  /// Set to true only when debugging polling GET requests/responses.
  static bool verboseGetLogging = false;

  String? lastLoginError;

  // Global cache of order-to-waiter, table-to-waiter, and order-to-KOT mappings
  static final Map<int, int?> _orderWaiterMap = {};
  static final Map<int, int?> _tableWaiterMap = {};
  static final Map<int, int?> _tableBackupWaiterMap = {};
  static final Map<int, List<int>> _orderReadyKotIds = {};
  static final Map<int, List<int>> _orderAllKotIds = {};

  static void recordOrderKotsFromJson(Map<String, dynamic> json) {
    final orderId = json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '');
    if (orderId == null || orderId <= 0) return;

    final rawKots = json['kots'] ?? json['kot'] ?? json['rounds'];
    final readyIds = <int>{...?_orderReadyKotIds[orderId]};
    final allIds = <int>{...?_orderAllKotIds[orderId]};

    if (rawKots is List) {
      for (final k in rawKots) {
        if (k is Map) {
          final kid = k['id'] is int
              ? k['id'] as int
              : int.tryParse((k['id'] ?? k['kot_id'])?.toString() ?? '');
          if (kid != null && kid > 0) {
            allIds.add(kid);
            final st = (k['status'] ?? k['kot_status'] ?? '').toString().toLowerCase();
            if (st == 'ready' ||
                st == 'food_ready' ||
                st == 'food ready' ||
                st == 'ready_to_serve' ||
                st == 'ready to serve') {
              readyIds.add(kid);
            }
          }
        }
      }
    }

    final singleKotId = json['kot_id'] is int ? json['kot_id'] as int : int.tryParse(json['kot_id']?.toString() ?? '');
    if (singleKotId != null && singleKotId > 0) {
      allIds.add(singleKotId);
    }

    if (readyIds.isNotEmpty) _orderReadyKotIds[orderId] = readyIds.toList();
    if (allIds.isNotEmpty) _orderAllKotIds[orderId] = allIds.toList();
  }

  static void recordOrderWaiter(int? orderId, int? waiterId) {
    if (orderId != null && orderId > 0) {
      _orderWaiterMap[orderId] = waiterId;
    }
  }

  static void recordTableWaiter(int? tableId, int? waiterId, {int? backupWaiterId}) {
    if (tableId != null && tableId > 0) {
      _tableWaiterMap[tableId] = waiterId;
      if (backupWaiterId != null) {
        _tableBackupWaiterMap[tableId] = backupWaiterId;
      }
    }
  }

  static int? getWaiterForOrder(int orderId) => _orderWaiterMap[orderId];
  static int? getWaiterForTable(int tableId) => _tableWaiterMap[tableId];
  static int? getBackupWaiterForTable(int tableId) => _tableBackupWaiterMap[tableId];

  static bool hasAnyTableAssigned(int? myWaiterId) {
    if (myWaiterId == null) return false;
    return _tableWaiterMap.values.contains(myWaiterId) ||
        _tableBackupWaiterMap.values.contains(myWaiterId);
  }

  static bool isOrderBelongingToWaiter(
    int orderId,
    int? myWaiterId, {
    int? tableId,
    bool allowUnassigned = false,
  }) {
    if (myWaiterId == null) return true;
    final ordWid = _orderWaiterMap[orderId];
    if (ordWid != null && ordWid == myWaiterId) {
      return true;
    }
    if (tableId != null) {
      final tblWid = _tableWaiterMap[tableId];
      final tblBackupWid = _tableBackupWaiterMap[tableId];
      if (tblWid == myWaiterId || tblBackupWid == myWaiterId) {
        return true;
      }
      if (tblWid != null && tblWid != myWaiterId && tblBackupWid != myWaiterId) {
        return false;
      }
    }
    if (ordWid != null && ordWid != myWaiterId) {
      return false;
    }

    final hasNoneAssigned = !hasAnyTableAssigned(myWaiterId);
    if (hasNoneAssigned) {
      return true;
    }

    return allowUnassigned;
  }

  late Dio _dio;
  final Map<String, String> _cookies = {};
  String? lastErrorMessage;
  double? lastErrorDue;

  // In-memory state for Demo Mode & Offline simulation
  final List<WaiterModel> _mockWaiters = MockRestaurantData.getInitialWaiters();
  final List<DiningTableModel> _mockTables = MockRestaurantData.getInitialTables();
  final List<WaiterRequestModel> _mockRequests = MockRestaurantData.getInitialRequests();
  final List<OrderModel> _mockOrders = MockRestaurantData.getInitialOrders();
  final List<CategoryModel> _mockCategories = MockRestaurantData.getInitialCategories();
  final List<MenuItemModel> _mockMenuItems = MockRestaurantData.getInitialMenuItems();
  final List<PendingConfirmationModel> _mockPendingConfirmations = [
    PendingConfirmationModel(
      id: 201,
      orderId: 102,
      orderNumber: 'ORD-#102',
      tableId: 2,
      tableNumber: 'T-02',
      kotId: 201,
      kotNumber: 'KOT-201',
      status: 'waiting_for_confirmation',
      guestNotes: 'Guest requested steaks medium-rare and extra napkins',
      guestCount: 3,
      total: 59.50,
      createdAt: DateTime.now().subtract(const Duration(minutes: 3)),
      items: const [
        PendingConfirmationItem(
          id: 4,
          name: 'Prime Ribeye Steak 350g',
          quantity: 1,
          price: 38.00,
          notes: 'Medium-rare',
        ),
        PendingConfirmationItem(
          id: 5,
          name: 'Diavola & Hot Honey Pizza',
          quantity: 1,
          price: 21.50,
          notes: 'Crispy crust',
        ),
      ],
    ),
  ];
  final Map<int, List<BillPaymentRecord>> _mockPayments = {};
  final Map<int, double> _mockTips = {};

  void resetMockPayments() {
    _mockPayments.clear();
    _mockTips.clear();
  }

  @visibleForTesting
  void resetMockData() {
    _mockTables
      ..clear()
      ..addAll(MockRestaurantData.getInitialTables());
    _mockRequests
      ..clear()
      ..addAll(MockRestaurantData.getInitialRequests());
    _mockOrders
      ..clear()
      ..addAll(MockRestaurantData.getInitialOrders());
    _mockPayments.clear();
    _mockTips.clear();
    _orderReadyKotIds.clear();
    _orderAllKotIds.clear();
  }
  final List<OfferModel> _mockOffers = [
    OfferModel(id: 1, name: 'Bhojify Dine-In Special 10% Off', discountPercent: 10.0),
    OfferModel(id: 2, name: 'Chef Weekend Feast 15% Off', discountPercent: 15.0),
  ];

  void _initDio() {
    final storage = StorageService.instance;
    _cookies.addAll(storage.cookies);

    _dio = Dio(
      BaseOptions(
        baseUrl: storage.baseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = StorageService.instance.token;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          final branchId = StorageService.instance.branchId;
          if (branchId != null) {
            options.headers['X-Branch-Id'] = branchId.toString();
          }

          options.headers['X-Requested-With'] = 'XMLHttpRequest';

          // Attach session cookies if available
          if (_cookies.isNotEmpty) {
            final cookieHeader = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
            options.headers['Cookie'] = cookieHeader;
          }

          if (_cookies.containsKey('XSRF-TOKEN')) {
            try {
              options.headers['X-XSRF-TOKEN'] = Uri.decodeComponent(_cookies['XSRF-TOKEN']!);
            } catch (_) {
              options.headers['X-XSRF-TOKEN'] = _cookies['XSRF-TOKEN']!;
            }
          }

          options.extra['_reqStartMs'] = DateTime.now().millisecondsSinceEpoch;
          final isGetRequest = options.method.toUpperCase() == 'GET';
          if (kDebugMode && (!isGetRequest || verboseGetLogging)) {
            debugPrint('🌐 [API REQ] ${options.method} => ${options.uri}');
            if (options.data != null) {
              debugPrint('📦 [API REQ BODY] ${options.method} ${options.uri}\n${_formatLogPayload(options.data)}');
            }
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          _extractAndSaveCookies(response.headers);
          final startMs = response.requestOptions.extra['_reqStartMs'];
          if (startMs is int) {
            onRequestLatency?.call(DateTime.now().millisecondsSinceEpoch - startMs);
          }
          final isGetRequest = response.requestOptions.method.toUpperCase() == 'GET';
          if (kDebugMode && (!isGetRequest || verboseGetLogging)) {
            debugPrint('✅ [API ${response.statusCode}] ${response.requestOptions.uri}');
            if (response.data != null) {
              debugPrint('📥 [API RES] ${response.requestOptions.uri}\n${_formatLogPayload(response.data)}');
            }
          }
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          if (error.response != null) {
            _extractAndSaveCookies(error.response!.headers);
          } else {
            onNetworkFailure?.call(error.type);
          }
          final statusCode = error.response?.statusCode;
          if (kDebugMode) {
            debugPrint('⚠️ [API ${statusCode ?? error.type.name}] ${error.requestOptions.uri}');
            if (error.response?.data != null) {
              debugPrint('📥 [API ERR RES] ${error.requestOptions.uri}\n${_formatLogPayload(error.response!.data)}');
            }
          }

          // Handle 401 Unauthorized globally: only invalidate session on authenticated core endpoints
          final path = error.requestOptions.path;
          if (statusCode == 401 &&
              !path.contains('/login') &&
              (path.contains('/api/v1/waiter/me') || path.contains('/api/v1/waiter/tables'))) {
            debugPrint('🔒 [401 Unauthorized] Session token invalid/expired for: $path');
            await StorageService.instance.clearAuth();
            onUnauthorized?.call();
          }

          return handler.next(error);
        },
      ),
    );
  }

  /// Formats request/response payloads as readable JSON for debug logging.
  String _formatLogPayload(dynamic data) {
    if (data == null) return 'null';
    try {
      if (data is FormData) {
        final fields = {for (final f in data.fields) f.key: f.value};
        final files = data.files.map((f) => '${f.key}: ${f.value.filename ?? 'file'}').toList();
        return const JsonEncoder.withIndent('  ').convert({
          'fields': fields,
          if (files.isNotEmpty) 'files': files,
        });
      }
      if (data is String) {
        final trimmed = data.trim();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          final decoded = jsonDecode(trimmed);
          return const JsonEncoder.withIndent('  ').convert(decoded);
        }
        return data;
      }
      if (data is Map || data is List) {
        return const JsonEncoder.withIndent('  ').convert(data);
      }
      return data.toString();
    } catch (_) {
      return data.toString();
    }
  }

  void _extractAndSaveCookies(Headers headers) {
    final rawCookies = headers['set-cookie'];
    if (rawCookies == null || rawCookies.isEmpty) return;
    bool changed = false;
    for (final raw in rawCookies) {
      final parts = raw.split(';');
      if (parts.isNotEmpty) {
        final pair = parts.first.trim();
        final eqIdx = pair.indexOf('=');
        if (eqIdx != -1) {
          final name = pair.substring(0, eqIdx).trim();
          final val = pair.substring(eqIdx + 1).trim();
          if (name.isNotEmpty && name != 'backend-port') {
            _cookies[name] = val;
            changed = true;
          }
        }
      }
    }
    if (changed) {
      StorageService.instance.setCookies(_cookies);
      if (_cookies.containsKey('XSRF-TOKEN')) {
        try {
          StorageService.instance.setCsrfToken(Uri.decodeComponent(_cookies['XSRF-TOKEN']!));
        } catch (_) {
          StorageService.instance.setCsrfToken(_cookies['XSRF-TOKEN']);
        }
      }
    }
  }

  void clearCookies() {
    _cookies.clear();
    StorageService.instance.clearCookies();
    StorageService.instance.setCsrfToken(null);
  }

  /// Syncs an authenticated Laravel web session so that endpoints protected by
  /// web session cookies (e.g. /orders/{uuid}/waiter/status) succeed.
  Future<bool> syncWebSession(String identifier, String password) async {
    try {
      final dioWeb = Dio(
        BaseOptions(
          baseUrl: StorageService.instance.baseUrl,
          followRedirects: false,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          validateStatus: (status) => status != null && (status < 400 || status == 302),
          headers: {
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
        ),
      );

      // 1. GET /login to extract CSRF token and initial cookies
      final getResp = await dioWeb.get('/login');
      _extractAndSaveCookies(getResp.headers);

      String? csrfToken;
      final html = getResp.data?.toString() ?? '';
      Match? match = RegExp(r'name=["' "'" r']_token["' "'" r']\s+value=["' "'" r']([^"' "'" r']+)["' "'" r']').firstMatch(html);
      match ??= RegExp(r'value=["' "'" r']([^"' "'" r']+)["' "'" r']\s+name=["' "'" r']_token["' "'" r']').firstMatch(html);
      match ??= RegExp(r'name="csrf-token"\s+content="([^"]+)"').firstMatch(html);
      if (match != null) {
        csrfToken = match.group(1);
      }

      if (csrfToken == null || csrfToken.isEmpty) {
        if (_cookies.containsKey('XSRF-TOKEN')) {
          try {
            csrfToken = Uri.decodeComponent(_cookies['XSRF-TOKEN']!);
          } catch (_) {
            csrfToken = _cookies['XSRF-TOKEN'];
          }
        }
      }

      if (csrfToken == null || csrfToken.isEmpty) {
        debugPrint('⚠️ Could not extract CSRF token from /login');
        return false;
      }

      final cookieHeader = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

      // 2. POST /login with credentials and followRedirects: false to capture the 302 session cookie
      final postResp = await dioWeb.post(
        '/login',
        data: {
          '_token': csrfToken,
          'email': identifier,
          'password': password,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          followRedirects: false,
          validateStatus: (status) => status != null && (status < 400 || status == 302),
          headers: {
            'Cookie': cookieHeader,
            'Referer': '${StorageService.instance.baseUrl}/login',
            'Origin': StorageService.instance.baseUrl,
          },
        ),
      );

      _extractAndSaveCookies(postResp.headers);
      debugPrint('🔐 Web session synced successfully, cookies: ${_cookies.keys.toList()}');
      return _cookies.containsKey('tabletrack_session');
    } catch (e) {
      debugPrint('⚠️ syncWebSession error: $e');
      return false;
    }
  }

  Future<void> _ensureWebSession({bool forceRefresh = false}) async {
    if (!forceRefresh && _cookies.containsKey('XSRF-TOKEN') && _cookies.containsKey('tabletrack_session')) {
      return;
    }

    final email = StorageService.instance.waiterUser?.email ?? 'rahul@gmail.com';
    final password = StorageService.instance.userPassword ?? '123456789';

    if (email.isNotEmpty && password.isNotEmpty) {
      await syncWebSession(email, password);
    }
  }

  void updateBaseUrl(String newUrl) {
    _dio.options.baseUrl = newUrl;
  }

  bool get _isDemoMode => StorageService.instance.isDemoMode;

  bool get _hasAuthToken {
    final token = StorageService.instance.token;
    return token != null &&
        token.isNotEmpty &&
        token != 'offline-fallback-token';
  }

  // =============================================================
  // 1. Authentication & Context
  // =============================================================

  static Map<String, dynamic> _mergeUserRoleContext(
    Map<String, dynamic> userJson,
    Map<dynamic, dynamic> rootData,
  ) {
    final merged = Map<String, dynamic>.from(userJson);
    final nestedData = rootData['data'] is Map ? rootData['data'] as Map : null;
    const roleKeys = [
      'role',
      'roles',
      'role_name',
      'user_role',
      'user_type',
      'type',
      'role_display_name',
      'is_admin',
      'isAdmin',
      'is_super_admin',
      'is_owner',
      'is_restaurant_admin',
      'is_waiter',
      'isWaiter',
    ];
    for (final k in roleKeys) {
      if (merged[k] == null) {
        if (rootData.containsKey(k) && rootData[k] != null) {
          merged[k] = rootData[k];
        } else if (nestedData != null && nestedData.containsKey(k) && nestedData[k] != null) {
          merged[k] = nestedData[k];
        }
      }
    }
    return merged;
  }

  /// POST /api/v1/waiter/login
  /// Log in using email (or phone_number) and password.
  /// Returns Sanctum token, user details, permissions, restaurant details,
  /// active branch, and list of available branches.
  Future<bool> login(String identifier, String password) async {
    lastLoginError = null;
    if (password.trim().isEmpty) return false;

    if (_isDemoMode) {
      await Future.delayed(const Duration(milliseconds: 100));
      final q = identifier.trim().toLowerCase();
      if (q == 'admin' || q.startsWith('admin@')) {
        lastLoginError = 'Access denied: Only authorized Waiter users are allowed to log in.';
        return false;
      }
      final demoWaiter = WaiterModel(
        id: 1,
        name: identifier.contains('@') ? identifier.split('@').first : identifier,
        email: identifier,
        status: 'active',
        role: 'Waiter',
      );
      await StorageService.instance.setToken('demo-sanctum-token');
      await StorageService.instance.setWaiterUser(demoWaiter);
      await StorageService.instance.setBranchId(1);
      await StorageService.instance.setBranchName('Main Dining Branch');
      return true;
    }

    try {
      final isEmail = identifier.contains('@');
      final payload = {
        if (isEmail) 'email': identifier,
        if (!isEmail) 'phone_number': identifier,
        'password': password,
      };

      final response = await _dio.post(
        ApiEndpoints.login,
        data: payload,
      );

      final data = response.data;
      if (data is! Map) {
        debugPrint('ApiClient login error: response data is not a Map');
        return false;
      }

      // Extract token
      final token = data['token']?.toString() ??
          data['access_token']?.toString() ??
          data['sanctum_token']?.toString() ??
          (data['data'] is Map
              ? (data['data']['token']?.toString() ??
                  data['data']['access_token']?.toString() ??
                  data['data']['sanctum_token']?.toString())
              : null);

      if (token == null || token.isEmpty) {
        debugPrint('ApiClient login error: No Sanctum token found in login response');
        return false;
      }

      // Extract User / Waiter and enforce Waiter-only role authorization
      final rawUserObj = data['user'] ??
          data['waiter'] ??
          (data['data'] is Map ? (data['data']['user'] ?? data['data']['waiter']) : null);

      WaiterModel resolvedWaiter;
      if (rawUserObj is Map) {
        resolvedWaiter = WaiterModel.fromJson(
          _mergeUserRoleContext(Map<String, dynamic>.from(rawUserObj), data),
        );
      } else {
        resolvedWaiter = WaiterModel.fromJson(
          _mergeUserRoleContext({
            'id': 1,
            'name': identifier.contains('@') ? identifier.split('@').first : identifier,
            'email': identifier,
            'status': 'active',
          }, data),
        );
      }

      // If /login omitted role attributes, verify role via /api/v1/waiter/me before admitting session
      if (resolvedWaiter.role == null &&
          resolvedWaiter.roles.isEmpty &&
          resolvedWaiter.isWaiterFlag == null &&
          !resolvedWaiter.isAdmin &&
          data['waiter'] == null) {
        try {
          final meResp = await _dio.get(
            ApiEndpoints.me,
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
          if (meResp.data is Map) {
            final meData = meResp.data as Map;
            final meUser = meData['user'] ?? meData['waiter'] ?? meData['data'];
            if (meUser is Map) {
              resolvedWaiter = WaiterModel.fromJson(
                _mergeUserRoleContext(Map<String, dynamic>.from(meUser), meData),
              );
            } else {
              resolvedWaiter = WaiterModel.fromJson(
                _mergeUserRoleContext(resolvedWaiter.toJson(), meData),
              );
            }
          }
        } catch (_) {}
      }

      if (!resolvedWaiter.isAuthorizedWaiter) {
        try {
          await _dio.post(
            ApiEndpoints.logout,
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          );
        } catch (_) {}
        await StorageService.instance.clearAuth();
        clearCookies();
        lastLoginError = 'Access denied: Only authorized Waiter users are allowed to log in.';
        return false;
      }

      await StorageService.instance.setToken(token);
      await StorageService.instance.setUserPassword(password);
      await StorageService.instance.setWaiterUser(resolvedWaiter);

      // Extract active branch
      final branchObj = data['active_branch'] ?? data['branch'] ?? (data['data'] is Map ? data['data']['active_branch'] : null);
      if (branchObj is Map) {
        final bId = branchObj['id'] is int ? branchObj['id'] as int : int.tryParse(branchObj['id'].toString());
        await StorageService.instance.setBranchId(bId);
        await StorageService.instance.setBranchName(branchObj['name']?.toString());
      }

      // Extract branches list
      final branchesObj = data['branches'] ?? (data['data'] is Map ? data['data']['branches'] : null);
      if (branchesObj is List) {
        await StorageService.instance.setBranches(branchesObj);
      }

      // Extract permissions
      final permsObj = data['permissions'] ?? (data['data'] is Map ? data['data']['permissions'] : null);
      if (permsObj is List) {
        await StorageService.instance.setPermissions(permsObj.map((e) => e.toString()).toList());
      }

      // Extract restaurant info
      final restObj = data['restaurant'] ?? (data['data'] is Map ? data['data']['restaurant'] : null);
      if (restObj is Map<String, dynamic>) {
        await StorageService.instance.setRestaurant(restObj);
      }

      // Synchronize web session for CSRF/session endpoints
      try {
        await syncWebSession(identifier, password).timeout(const Duration(seconds: 4));
      } catch (_) {}

      return true;
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final msg = (e.response!.data as Map)['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          lastLoginError = msg;
        }
      }
      debugPrint('ApiClient login error: $e');
      return false;
    }
  }

  /// GET /api/v1/waiter/me
  /// Fetch currently logged-in waiter profile, permissions, active restaurant,
  /// and active branch context.
  Future<Map<String, dynamic>?> getMe() async {
    if (_isDemoMode) {
      return {
        'user': StorageService.instance.waiterUser?.toJson(),
        'active_branch': {'id': 1, 'name': 'Main Branch'},
      };
    }
    if (!_hasAuthToken) return null;

    try {
      final response = await _dio.get(ApiEndpoints.me);
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final userObj = data['user'] ?? data['waiter'] ?? data['data'];
        if (userObj is Map) {
          final waiter = WaiterModel.fromJson(
            _mergeUserRoleContext(Map<String, dynamic>.from(userObj), data),
          );
          await StorageService.instance.setWaiterUser(waiter);
        }
        final branchObj = data['active_branch'] ?? data['branch'];
        if (branchObj is Map) {
          final bId = branchObj['id'] is int ? branchObj['id'] as int : int.tryParse(branchObj['id'].toString());
          await StorageService.instance.setBranchId(bId);
          await StorageService.instance.setBranchName(branchObj['name']?.toString());
        }
        return data;
      }
      return null;
    } catch (e) {
      debugPrint('ApiClient getMe error: $e');
      return null;
    }
  }

  /// POST /api/v1/waiter/switch-branch
  Future<bool> switchBranch(int branchId) async {
    if (_isDemoMode) {
      await StorageService.instance.setBranchId(branchId);
      return true;
    }

    try {
      final response = await _dio.post(
        ApiEndpoints.switchBranch,
        data: {'branch_id': branchId},
      );
      if (response.statusCode == 200 || response.statusCode == 204) {
        await StorageService.instance.setBranchId(branchId);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('ApiClient switchBranch error: $e');
      return false;
    }
  }

  /// POST /api/v1/waiter/logout
  Future<void> logout() async {
    if (!_isDemoMode) {
      try {
        await _dio.post(ApiEndpoints.logout);
      } catch (e) {
        debugPrint('ApiClient logout network error: $e');
      }
    }
    await StorageService.instance.clearAuth();
    clearCookies();
  }

  // =============================================================
  // 2. Table Section APIs
  // =============================================================

  /// GET /api/v1/waiter/tables
  /// Retrieves tables grouped by area with live status, running orders,
  /// guest count, and lock status.
  /// Pass ?all=true to view all branch tables if permitted.
  Future<List<DiningTableModel>> getTables({bool all = false}) async {
    if (_isDemoMode || !_hasAuthToken) {
      if (_isDemoMode) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
      for (final t in _mockTables) {
        recordTableWaiter(t.id, t.waiterId, backupWaiterId: t.backupWaiterId);
      }
      return List.unmodifiable(_mockTables);
    }

    try {
      final response = await _dio.get(ApiEndpoints.tables(all: all));
      final dynamic raw = response.data;
      return _parseTablesResponse(raw);
    } catch (e) {
      debugPrint('ℹ️ [API Fallback] Using local tables: $e');
      for (final t in _mockTables) {
        recordTableWaiter(t.id, t.waiterId, backupWaiterId: t.backupWaiterId);
      }
      return List.unmodifiable(_mockTables);
    }
  }

  Map<String, dynamic>? _lastTablesSummary;
  Map<String, dynamic>? get lastTablesSummary => _lastTablesSummary;

  List<DiningTableModel> _parseTablesResponse(dynamic raw) {
    final List<DiningTableModel> result = [];

    void parseTableList(
      List list, [
      String? defaultArea,
      int? defaultAreaId,
      dynamic canvasW,
      dynamic canvasH,
    ]) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final copy = Map<String, dynamic>.from(item);
          if (defaultArea != null && (copy['area'] == null || copy['area'].toString().trim().isEmpty)) {
            copy['area'] = defaultArea.trim();
          }
          if (defaultAreaId != null && copy['area_id'] == null) {
            copy['area_id'] = defaultAreaId;
          }
          if (canvasW != null && copy['canvas_width'] == null) {
            copy['canvas_width'] = canvasW;
          }
          if (canvasH != null && copy['canvas_height'] == null) {
            copy['canvas_height'] = canvasH;
          }
          final t = DiningTableModel.fromJson(copy);
          recordTableWaiter(t.id, t.waiterId, backupWaiterId: t.backupWaiterId);
          if (t.activeOrder != null) {
            recordOrderKotsFromJson(t.activeOrder!);
          }
          for (final ro in t.runningOrders) {
            if (ro is Map) {
              recordOrderKotsFromJson(Map<String, dynamic>.from(ro));
              final rId = ro['id'] is int ? ro['id'] as int : int.tryParse(ro['id']?.toString() ?? '');
              final rWid = ro['waiter_id'] is int ? ro['waiter_id'] as int : int.tryParse(ro['waiter_id']?.toString() ?? '');
              if (rId != null) {
                recordOrderWaiter(rId, rWid ?? t.waiterId ?? t.backupWaiterId);
              }
            }
          }
          result.add(t);
        }
      }
    }

    if (raw is List) {
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          // Check if item is an Area object containing 'tables'
          if (item['tables'] is List) {
            final areaName = (item['area_name']?.toString() ?? item['name']?.toString() ?? item['area']?.toString() ?? 'Main Dining').trim();
            final areaId = item['id'] is int ? item['id'] as int : int.tryParse(item['id']?.toString() ?? '');
            parseTableList(
              item['tables'] as List,
              areaName,
              areaId,
              item['canvas_width'],
              item['canvas_height'],
            );
          } else {
            result.add(DiningTableModel.fromJson(item));
          }
        }
      }
    } else if (raw is Map) {
      if (raw['summary'] is Map<String, dynamic>) {
        _lastTablesSummary = Map<String, dynamic>.from(raw['summary']);
      }

      // Check official backend payload: raw['areas']
      if (raw['areas'] is List) {
        for (final areaItem in raw['areas']) {
          if (areaItem is Map<String, dynamic> && areaItem['tables'] is List) {
            final areaName = (areaItem['area_name']?.toString() ?? areaItem['name']?.toString() ?? 'Main Dining').trim();
            final areaId = areaItem['id'] is int ? areaItem['id'] as int : int.tryParse(areaItem['id']?.toString() ?? '');
            parseTableList(
              areaItem['tables'] as List,
              areaName,
              areaId,
              areaItem['canvas_width'],
              areaItem['canvas_height'],
            );
          }
        }
      } else if (raw['data'] is List) {
        for (final item in raw['data']) {
          if (item is Map<String, dynamic>) {
            if (item['tables'] is List) {
              final areaName = (item['area_name']?.toString() ?? item['name']?.toString() ?? item['area']?.toString() ?? 'Main Dining').trim();
              final areaId = item['id'] is int ? item['id'] as int : int.tryParse(item['id']?.toString() ?? '');
              parseTableList(
              item['tables'] as List,
              areaName,
              areaId,
              item['canvas_width'],
              item['canvas_height'],
            );
            } else {
              result.add(DiningTableModel.fromJson(item));
            }
          }
        }
      } else if (raw['data'] is Map) {
        // Grouped by area: { "Main Dining": [ ... ], "Patio": [ ... ] }
        for (final entry in (raw['data'] as Map).entries) {
          final areaName = entry.key.toString().trim();
          if (entry.value is List) {
            parseTableList(entry.value as List, areaName);
          }
        }
      } else if (raw['tables'] is List) {
        parseTableList(raw['tables'] as List);
      }

      // Apply any top-level reserved_tables or reservations list onto parsed tables
      final reservedIds = <int>{};
      final reservedCodes = <String>{};
      final rawReservedTables = raw['reserved_tables'] ?? raw['reservedTables'];
      if (rawReservedTables is List) {
        for (final entry in rawReservedTables) {
          if (entry is int) {
            reservedIds.add(entry);
          } else if (entry is Map) {
            final tid = entry['id'] is int ? entry['id'] as int : int.tryParse((entry['id'] ?? entry['table_id'])?.toString() ?? '');
            if (tid != null && tid > 0) reservedIds.add(tid);
            final code = (entry['table_code'] ?? entry['table_number'])?.toString().trim().toLowerCase();
            if (code != null && code.isNotEmpty) reservedCodes.add(code);
          } else if (entry != null) {
            final parsed = int.tryParse(entry.toString());
            if (parsed != null) reservedIds.add(parsed);
          }
        }
      }
      if (reservedIds.isNotEmpty || reservedCodes.isNotEmpty) {
        for (int i = 0; i < result.length; i++) {
          final t = result[i];
          if (reservedIds.contains(t.id) || reservedCodes.contains(t.tableCode.trim().toLowerCase())) {
            result[i] = t.copyWith(
              isReservationActive: true,
              availableStatus: t.isOccupied ? t.availableStatus : 'reserved',
              status: t.isOccupied ? t.status : 'reserved',
            );
          }
        }
      }
    }

    return result.isNotEmpty ? result : List.unmodifiable(_mockTables);
  }

  /// GET /api/v1/waiter/tables/{id}
  /// Table Details: Single table view with active order, running orders list,
  /// KOTs, customer details, and session lock info.
  Future<DiningTableModel?> getTableDetail(int id) async {
    if (_isDemoMode || !_hasAuthToken) {
      return _mockTables.cast<DiningTableModel?>().firstWhere(
            (t) => t?.id == id,
            orElse: () => null,
          );
    }

    try {
      final response = await _dio.get(ApiEndpoints.tableDetail(id));
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final rawTable = data['table'] ?? data['data'] ?? data;
        if (rawTable is Map) {
          final map = Map<String, dynamic>.from(rawTable);
          final pendingReqs = map['pending_waiter_requests'] ?? map['waiter_requests'];
          if (pendingReqs is List && pendingReqs.isNotEmpty && map['active_waiter_request_id'] == null) {
            final first = pendingReqs.first;
            if (first is Map && first['id'] != null) {
              map['active_waiter_request_id'] = first['id'];
            }
          }
          return DiningTableModel.fromJson(map);
        }
      }
      return null;
    } catch (e) {
      debugPrint('getTableDetail error: $e');
      return null;
    }
  }

  /// Extracts pending waiter request IDs for a table from /tables/{id}.
  Future<List<int>> getTablePendingRequestIds(int tableId) async {
    final ids = <int>[];
    if (_isDemoMode || !_hasAuthToken) {
      for (final r in _mockRequests) {
        if (r.tableId == tableId && !r.isCompleted) {
          ids.add(r.id);
        }
      }
      return ids;
    }
    try {
      final response = await _dio.get(ApiEndpoints.tableDetail(tableId));
      final data = response.data;
      if (data is Map) {
        final rawTable = data['table'] ?? data['data'] ?? data;
        if (rawTable is Map) {
          final pendingReqs = rawTable['pending_waiter_requests'] ?? rawTable['waiter_requests'];
          if (pendingReqs is List) {
            for (final pr in pendingReqs) {
              if (pr is Map) {
                final id = pr['id'] is int ? pr['id'] as int : int.tryParse(pr['id']?.toString() ?? '');
                if (id != null && id > 0) ids.add(id);
              }
            }
          }
          final activeId = rawTable['active_waiter_request_id'] is int
              ? rawTable['active_waiter_request_id'] as int
              : int.tryParse(rawTable['active_waiter_request_id']?.toString() ?? '');
          if (activeId != null && activeId > 0 && !ids.contains(activeId)) {
            ids.add(activeId);
          }
        }
      }
    } catch (e) {
      debugPrint('getTablePendingRequestIds error: $e');
    }
    return ids;
  }

  /// POST /api/v1/waiter/tables/{id}/lock
  /// Locks table for current waiter when entering POS (Table::lockForUser).
  Future<Map<String, dynamic>> lockTable(int id) async {
    if (_isDemoMode) {
      final idx = _mockTables.indexWhere((t) => t.id == id);
      if (idx != -1) {
        _mockTables[idx] = _mockTables[idx].copyWith(isLocked: true);
      }
      return {'success': true, 'message': 'Table locked for POS ordering'};
    }

    try {
      final response = await _dio.post(ApiEndpoints.tableLock(id));
      final data = response.data;
      if (data is Map) {
        return {
          'success': data['success'] ?? true,
          'message': data['message']?.toString(),
          'locked_by': data['locked_by']?.toString(),
        };
      }
      return {'success': true};
    } catch (e) {
      debugPrint('lockTable error: $e');
      return {'success': false, 'message': e.toString()};
    }
  }

  /// POST /api/v1/waiter/tables/{id}/unlock
  /// Releases table lock when exiting POS view.
  Future<bool> unlockTable(int id) async {
    if (_isDemoMode) {
      final idx = _mockTables.indexWhere((t) => t.id == id);
      if (idx != -1) {
        _mockTables[idx] = _mockTables[idx].copyWith(isLocked: false);
      }
      return true;
    }

    try {
      final response = await _dio.post(ApiEndpoints.tableUnlock(id));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('unlockTable error: $e');
      return false;
    }
  }

  /// POST /api/v1/waiter/tables/{id}/force-unlock
  /// Unlocks a locked table (authorized for Admin or the user who locked it).
  Future<bool> forceUnlockTable(int id) async {
    if (_isDemoMode) {
      final idx = _mockTables.indexWhere((t) => t.id == id);
      if (idx != -1) {
        _mockTables[idx] = _mockTables[idx].copyWith(isLocked: false);
      }
      return true;
    }

    try {
      final response = await _dio.post(ApiEndpoints.tableForceUnlock(id));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('forceUnlockTable error: $e');
      return false;
    }
  }

  /// GET /api/v1/waiter/tables/{id}/orders
  /// Table Orders: List of running orders and KOTs for a specific table.
  Future<List<OrderModel>> getTableOrders(int id) async {
    if (_isDemoMode || !_hasAuthToken) {
      return _mockOrders.where((o) => o.tableId == id).toList();
    }

    try {
      final response = await _dio.get(ApiEndpoints.tableOrders(id));
      final data = response.data;
      List<dynamic>? rawList;
      if (data is List) {
        rawList = data;
      } else if (data is Map) {
        final direct = data['orders'] ?? data['table_orders'] ?? data['data'];
        if (direct is List) {
          rawList = direct;
        } else if (direct is Map) {
          final nested = direct['orders'] ?? direct['table_orders'] ?? direct['data'];
          if (nested is List) rawList = nested;
        }
      }
      if (rawList != null) {
        final res = <OrderModel>[];
        for (final e in rawList) {
          if (e is Map) {
            final map = Map<String, dynamic>.from(e);
            recordOrderKotsFromJson(map);
            final ord = OrderModel.fromJson(map);
            recordOrderWaiter(ord.id, ord.waiterId);
            res.add(ord);
          }
        }
        return res;
      }
      return [];
    } catch (e) {
      debugPrint('getTableOrders error: $e');
      return [];
    }
  }

  /// POST /api/v1/waiter/tables/{id}/assign-waiter
  /// Assign Waiter: Assigns a primary and backup waiter to a table.
  Future<bool> assignWaiterToTable({
    required int tableId,
    required int waiterId,
    int? backupWaiterId,
  }) async {
    if (_isDemoMode) {
      await Future.delayed(const Duration(milliseconds: 200));
      final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
      if (tIdx != -1) {
        final waiter = _mockWaiters.firstWhere((w) => w.id == waiterId, orElse: () => _mockWaiters.first);
        final backup = backupWaiterId != null
            ? _mockWaiters.firstWhere((w) => w.id == backupWaiterId, orElse: () => _mockWaiters.first)
            : null;
        _mockTables[tIdx] = _mockTables[tIdx].copyWith(
          waiterId: waiterId,
          waiterName: waiter.name,
          backupWaiterId: backupWaiterId,
          backupWaiterName: backup?.name,
        );
      }
      return true;
    }

    try {
      final endpoint = ApiEndpoints.assignWaiter(tableId);
      final response = await _dio.post(
        endpoint,
        data: {
          'waiter_id': waiterId,
          'backup_waiter_id': backupWaiterId,
        },
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('assignWaiterToTable error: $e');
      return false;
    }
  }

  /// GET /api/v1/waiter/reservations/today
  Future<List<dynamic>> getTodayReservations() async {
    if (_isDemoMode || !_hasAuthToken) return [];
    try {
      final response = await _dio.get(ApiEndpoints.todayReservations);
      final data = response.data;
      if (data is List) return data;
      if (data is Map) {
        final direct = data['reservations'] ?? data['today_reservations'] ?? data['data'];
        if (direct is List) return direct;
        if (direct is Map) {
          final nested = direct['reservations'] ?? direct['today_reservations'] ?? direct['data'];
          if (nested is List) return nested;
        }
      }
      return [];
    } catch (e) {
      debugPrint('getTodayReservations error: $e');
      return [];
    }
  }

  /// GET /api/v1/waiter/waiter-requests
  /// Call Waiter Requests: Pending assistance requests from customers.
  Future<List<WaiterRequestModel>> getWaiterRequests() async {
    if (_isDemoMode || !_hasAuthToken) {
      if (_isDemoMode) {
        await Future.delayed(const Duration(milliseconds: 150));
      }
      return List.unmodifiable(_mockRequests);
    }

    try {
      final List<WaiterRequestModel> result = [];
      final completedIds = StorageService.instance.completedRequestIds.toSet();
      final attendedIds = StorageService.instance.attendedRequestIds.toSet();

      // 1. Direct endpoint: GET /api/v1/waiter/waiter-requests
      try {
        final response = await _dio.get(ApiEndpoints.waiterRequests);
        final data = response.data;
        List<dynamic>? rawList;
        if (data is List) {
          rawList = data;
        } else if (data is Map) {
          if (data['requests'] is List) {
            rawList = data['requests'] as List;
          } else if (data['data'] is List) {
            rawList = data['data'] as List;
          }
        }
        if (rawList != null) {
          for (final item in rawList) {
            if (item is Map<String, dynamic>) {
              final req = WaiterRequestModel.fromJson(item);
              if (!completedIds.contains(req.id)) {
                if (attendedIds.contains(req.id) && req.isPending) {
                  result.add(req.copyWith(status: 'attended'));
                } else {
                  result.add(req);
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('waiterRequests direct endpoint notice: $e');
      }

      // 2. Discover calling tables via GET /api/v1/waiter/tables?all=true
      // Table calls created from the customer site / QR codes (e.g. Table T06)
      // appear as has_active_waiter_request: true on the table model.
      try {
        final tablesResponse = await _dio.get(ApiEndpoints.tables(all: true));
        final tablesData = tablesResponse.data;
        if (tablesData is Map<String, dynamic>) {
          final areas = tablesData['areas'];
          final callingTables = <Map<String, dynamic>>[];

          if (areas is List) {
            for (final area in areas) {
              if (area is Map<String, dynamic>) {
                final areaName = area['area_name']?.toString() ?? area['name']?.toString() ?? 'Dining';
                final tList = area['tables'];
                if (tList is List) {
                  for (final t in tList) {
                    if (t is Map<String, dynamic>) {
                      final hasReq = t['has_active_waiter_request'] == true ||
                          (t['active_waiter_requests_count'] is num && (t['active_waiter_requests_count'] as num) > 0) ||
                          t['status']?.toString().toLowerCase() == 'calling';
                      if (hasReq) {
                        final tCopy = Map<String, dynamic>.from(t);
                        tCopy['area_name'] ??= areaName;
                        callingTables.add(tCopy);
                      }
                    }
                  }
                }
              }
            }
          }

          if (callingTables.isNotEmpty) {
            final tableDetails = await Future.wait(
              callingTables.map((t) async {
                final tableId = t['id'];
                if (tableId == null) return null;
                try {
                  final detailResp = await _dio.get(ApiEndpoints.tableDetail(tableId));
                  final dData = detailResp.data;
                  if (dData is Map<String, dynamic>) {
                    final tObj = dData['table'] ?? dData;
                    if (tObj is Map<String, dynamic>) {
                      tObj['area_name'] ??= t['area_name'];
                      return tObj;
                    }
                  }
                  return t;
                } catch (_) {
                  return t;
                }
              }),
            );

            for (int i = 0; i < callingTables.length; i++) {
              final tInfo = (i < tableDetails.length && tableDetails[i] != null) ? tableDetails[i]! : callingTables[i];
              final tableId = tInfo['id'] is int ? tInfo['id'] as int : int.tryParse(tInfo['id'].toString()) ?? 0;
              final tableCode = tInfo['table_code']?.toString() ?? tInfo['table_number']?.toString() ?? 'T-$tableId';
              final areaName = tInfo['area_name']?.toString() ?? 'Main Dining';
              final pendingList = tInfo['pending_waiter_requests'];

              bool addedFromPending = false;
              if (pendingList is List && pendingList.isNotEmpty) {
                for (final pr in pendingList) {
                  if (pr is Map<String, dynamic>) {
                    final reqId = pr['id'] is int ? pr['id'] as int : int.tryParse(pr['id'].toString()) ?? 0;
                    if (completedIds.contains(reqId)) continue;

                    final isAttended = attendedIds.contains(reqId);
                    result.add(
                      WaiterRequestModel(
                        id: reqId,
                        tableId: tableId,
                        tableNumber: tableCode,
                        area: areaName,
                        status: isAttended ? 'attended' : 'pending',
                        type: pr['type']?.toString().toLowerCase() ?? 'call',
                        note: pr['note']?.toString() ?? 'Customer called waiter from table $tableCode',
                        createdAt: parseServerDateTime(pr['created_at']),
                        waiterId: StorageService.instance.waiterUser?.id,
                        waiterName: StorageService.instance.waiterUser?.name,
                      ),
                    );
                    addedFromPending = true;
                  }
                }
              }

              if (!addedFromPending) {
                final syntheticId = 90000 + tableId;
                if (!completedIds.contains(syntheticId)) {
                  final isAttended = attendedIds.contains(syntheticId);
                  result.add(
                    WaiterRequestModel(
                      id: syntheticId,
                      tableId: tableId,
                      tableNumber: tableCode,
                      area: areaName,
                      status: isAttended ? 'attended' : 'pending',
                      type: 'call',
                      note: 'Customer requested assistance at table $tableCode',
                      createdAt: DateTime.now(),
                      waiterId: StorageService.instance.waiterUser?.id,
                      waiterName: StorageService.instance.waiterUser?.name,
                    ),
                  );
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('tables waiter requests inspection notice: $e');
      }

      // Deduplicate by request id
      final seenIds = <int>{};
      final uniqueRequests = <WaiterRequestModel>[];
      for (final req in result) {
        if (seenIds.add(req.id)) {
          uniqueRequests.add(req);
        }
      }

      // Update in-memory mock requests for consistency
      _mockRequests.clear();
      _mockRequests.addAll(uniqueRequests);

      return uniqueRequests;
    } catch (e) {
      debugPrint('ℹ️ [API Fallback] Using local waiter requests: $e');
      return List.unmodifiable(_mockRequests);
    }
  }

  /// POST /api/v1/waiter/waiter-requests/{id}/complete
  /// Marks assistance request completed.
  Future<NotificationSummaryModel?> getNotificationsSummary() async {
    if (_isDemoMode || !_hasAuthToken) {
      final readyList = <ReadyToServeItem>[];
      for (final t in _mockTables) {
        if (t.readyRoundsCount > 0) {
          readyList.add(ReadyToServeItem(
            kotId: 9000 + t.id,
            orderId: t.activeOrderId ?? (100 + t.id),
            tableId: t.id,
            tableCode: t.tableCode,
            receivedAt: DateTime.now(),
          ));
        }
      }
      final pendingCalls = _mockRequests.where((r) => r.isPending).length;
      return NotificationSummaryModel(
        callWaiterCount: pendingCalls,
        requestBillCount: _mockTables.where((t) => t.hasBillRequested).length,
        needsConfirmationCount: _mockTables.where((t) => t.hasNewOrder).length,
        readyToServeCount: readyList.length,
        readyToServe: readyList,
        requests: _mockRequests.where((r) => r.isPending).map((r) => r.toJson()).toList(),
      );
    }
    try {
      final response = await _dio.get(ApiEndpoints.notificationsSummary);
      final raw = response.data;
      if (raw is Map) {
        return NotificationSummaryModel.fromJson(Map<String, dynamic>.from(raw));
      }
      return null;
    } catch (e) {
      debugPrint('getNotificationsSummary error: $e');
      return null;
    }
  }

  Future<bool> completeWaiterRequest(int id, {bool all = false}) async {
    await StorageService.instance.addCompletedRequestId(id);

    final idx = _mockRequests.indexWhere((r) => r.id == id);
    if (idx != -1) {
      final req = _mockRequests[idx];
      _mockRequests[idx] = req.copyWith(
        status: 'completed',
        completedAt: DateTime.now(),
      );
      final tIdx = _mockTables.indexWhere((t) => t.id == req.tableId);
      if (tIdx != -1) {
        final remainingCalls = _mockRequests
            .where((r) => r.tableId == req.tableId && r.isPending && r.id != id && r.type.toLowerCase() != 'bill')
            .length;
        final remainingBills = _mockRequests
            .where((r) => r.tableId == req.tableId && r.isPending && r.id != id && r.type.toLowerCase() == 'bill')
            .length;

        final nextActiveReq = _mockRequests.cast<WaiterRequestModel?>().firstWhere(
              (r) => r?.tableId == req.tableId && r!.isPending && r.id != id && r.type.toLowerCase() != 'bill',
              orElse: () => null,
            );

        _mockTables[tIdx] = _mockTables[tIdx].copyWith(
          status: _mockTables[tIdx].activeOrderId != null
              ? 'occupied'
              : (remainingCalls > 0 || remainingBills > 0 ? 'occupied' : 'vacant'),
          activeWaiterRequestId: nextActiveReq?.id,
          hasActiveWaiterRequest: remainingCalls > 0,
          activeWaiterRequestsCount: remainingCalls,
          billRequestsCount: remainingBills,
        );
      }
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    try {
      await _dio.post(ApiEndpoints.completeWaiterRequest(id), queryParameters: {'all': all ? 1 : 0});
      return true;
    } catch (e) {
      debugPrint('completeWaiterRequest error: $e');
      return false;
    }
  }

  /// Resolves/attends all active waiter calls for a specific table on both
  /// backend and local state so the calling message immediately clears.
  Future<bool> attendTableRequests({
    required int tableId,
    List<int> requestIds = const [],
    int? waiterId,
  }) async {
    final idsToResolve = <int>{...requestIds.where((id) => id > 0)};

    for (final r in _mockRequests) {
      if (r.tableId == tableId && !r.isCompleted) {
        idsToResolve.add(r.id);
      }
    }

    if (!_isDemoMode && _hasAuthToken) {
      final serverIds = await getTablePendingRequestIds(tableId);
      idsToResolve.addAll(serverIds);
      if (idsToResolve.isEmpty) {
        final reqs = await getWaiterRequests();
        for (final r in reqs) {
          if (r.tableId == tableId && !r.isCompleted) {
            idsToResolve.add(r.id);
          }
        }
      }
    }

    // Separate real backend request IDs from synthetic fallback IDs (>= 90000)
    final realIds = idsToResolve.where((id) => id < 90000).toList();
    bool networkOk = _isDemoMode || !_hasAuthToken;

    if (!_isDemoMode && _hasAuthToken) {
      if (realIds.isNotEmpty) {
        try {
          final resp = await _dio.post(
            ApiEndpoints.completeWaiterRequest(realIds.first),
            queryParameters: {'all': 1},
          );
          if (resp.statusCode == 200 || resp.statusCode == 204) {
            networkOk = true;
          }
        } catch (e) {
          debugPrint('attendTableRequests completeWaiterRequest error: $e');
        }
      } else {
        // No real request ID found, try waiter-requests lookup once more or mark local resolved
        networkOk = true;
      }
    }

    if (networkOk || _isDemoMode || !_hasAuthToken) {
      for (final id in idsToResolve) {
        await StorageService.instance.addAttendedRequestId(id);
        await StorageService.instance.addCompletedRequestId(id);
        final idx = _mockRequests.indexWhere((r) => r.id == id);
        if (idx != -1) {
          _mockRequests[idx] = _mockRequests[idx].copyWith(
            status: 'completed',
            attendedAt: DateTime.now(),
            completedAt: DateTime.now(),
            waiterId: waiterId ?? _mockRequests[idx].waiterId,
          );
        }
      }
      _clearMockTableCallingState(tableId);
      return true;
    }

    return false;
  }

  void _clearMockTableCallingState(int tableId) {
    final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
    if (tIdx != -1) {
      final tbl = _mockTables[tIdx];
      final restoredStatus = tbl.activeOrderId != null || tbl.runningOrders.isNotEmpty || tbl.runningOrdersCount > 0
          ? 'occupied'
          : 'vacant';
      final restoredAvail = restoredStatus == 'occupied' ? 'running' : 'available';
      _mockTables[tIdx] = DiningTableModel(
        id: tbl.id,
        tableNumber: tbl.tableNumber,
        tableCode: tbl.tableCode,
        areaId: tbl.areaId,
        area: tbl.area,
        capacity: tbl.capacity,
        status: tbl.status == 'calling' ? restoredStatus : tbl.status,
        availableStatus: tbl.availableStatus == 'calling' ? restoredAvail : tbl.availableStatus,
        waiterId: tbl.waiterId,
        waiterName: tbl.waiterName,
        backupWaiterId: tbl.backupWaiterId,
        backupWaiterName: tbl.backupWaiterName,
        activeOrderId: tbl.activeOrderId,
        activeWaiterRequestId: null,
        guestCount: tbl.guestCount,
        occupiedPaxTotal: tbl.occupiedPaxTotal,
        seatsLeft: tbl.seatsLeft,
        isLocked: tbl.isLocked,
        isLockedByMe: tbl.isLockedByMe,
        lockedBy: tbl.lockedBy,
        lockedByUserId: tbl.lockedByUserId,
        lockedAt: tbl.lockedAt,
        hasActiveWaiterRequest: false,
        activeWaiterRequestsCount: 0,
        billRequestsCount: tbl.billRequestsCount,
        pendingConfirmationsCount: tbl.pendingConfirmationsCount,
        readyRoundsCount: tbl.readyRoundsCount,
        isReservationActive: tbl.isReservationActive,
        runningOrders: tbl.runningOrders,
        runningOrdersCount: tbl.runningOrdersCount,
        activeOrder: tbl.activeOrder,
      );
    }
  }

  Future<List<PendingConfirmationModel>> getPendingConfirmations() async {
    if (_isDemoMode || !_hasAuthToken) {
      return List.unmodifiable(_mockPendingConfirmations);
    }
    try {
      final response = await _dio.get(ApiEndpoints.pendingConfirmations);
      final dynamic raw = response.data;
      List<dynamic>? list;
      if (raw is List) {
        list = raw;
      } else if (raw is Map) {
        final direct = raw['pending_confirmations'] ??
            raw['kots'] ??
            raw['confirmations'] ??
            raw['rounds'] ??
            raw['orders'] ??
            raw['data'];
        if (direct is List) {
          list = direct;
        } else if (direct is Map) {
          final nested = direct['pending_confirmations'] ??
              direct['kots'] ??
              direct['confirmations'] ??
              direct['rounds'] ??
              direct['orders'] ??
              direct['data'];
          if (nested is List) list = nested;
        }
      }
      if (list != null) {
        return list
            .whereType<Map>()
            .map((e) => PendingConfirmationModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('getPendingConfirmations error: $e');
      return List.unmodifiable(_mockPendingConfirmations);
    }
  }

  void _updateMockTableAfterConfirmation(int tableId, {required bool confirmed}) {
    final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
    if (tIdx == -1) return;
    final tbl = _mockTables[tIdx];
    final nextStatus = confirmed ? 'preparing' : 'cancelled';
    final updatedRunning = tbl.runningOrders.map((ro) {
      if (ro is Map) {
        final copy = Map<String, dynamic>.from(ro);
        final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
        if (['waiting_for_confirmation', 'waiting confirmation', 'pending_confirmation', 'pending confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered'].contains(st)) {
          copy['status'] = nextStatus;
          if (copy.containsKey('order_status')) copy['order_status'] = nextStatus;
        }
        return copy;
      }
      return ro;
    }).toList();
    Map<String, dynamic>? updatedActive = tbl.activeOrder;
    if (updatedActive != null) {
      final copy = Map<String, dynamic>.from(updatedActive);
      final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
      if (['waiting_for_confirmation', 'waiting confirmation', 'pending_confirmation', 'pending confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered'].contains(st)) {
        copy['status'] = nextStatus;
        if (copy.containsKey('order_status')) copy['order_status'] = nextStatus;
      }
      updatedActive = copy;
    }

    _mockTables[tIdx] = tbl.copyWith(
      status: confirmed ? 'occupied' : (updatedRunning.isEmpty ? 'vacant' : tbl.status),
      availableStatus: confirmed ? 'running' : (updatedRunning.isEmpty ? 'available' : tbl.availableStatus),
      activeOrderId: confirmed ? tbl.activeOrderId : (updatedRunning.isEmpty ? null : tbl.activeOrderId),
      pendingConfirmationsCount: 0,
      runningOrders: updatedRunning,
      activeOrder: updatedActive,
    );
  }

  Future<bool> confirmKot(int id, {int? orderId}) async {
    final pendingIdx = _mockPendingConfirmations.indexWhere(
        (p) => (id > 0 && (p.id == id || p.kotId == id)) || (orderId != null && orderId > 0 && p.orderId == orderId));
    int targetOrderId = orderId ?? 0;
    int? targetTableId;
    if (pendingIdx != -1) {
      targetOrderId = _mockPendingConfirmations[pendingIdx].orderId;
      targetTableId = _mockPendingConfirmations[pendingIdx].tableId;
      _mockPendingConfirmations.removeAt(pendingIdx);
    }

    final oIdx = _mockOrders.indexWhere((o) => (targetOrderId > 0 && o.id == targetOrderId) || (id > 0 && o.id == id));
    if (oIdx != -1) {
      final order = _mockOrders[oIdx];
      targetTableId ??= order.tableId;
      _mockOrders[oIdx] = order.copyWith(
        orderStatus: 'preparing',
        waiterResponse: 'accepted',
      );
    }
    if (targetTableId != null) {
      _updateMockTableAfterConfirmation(targetTableId, confirmed: true);
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    // Resolve real KOT IDs if sheet passed kotId == 0 for an active order
    final kotIdsToConfirm = <int>{if (id > 0) id};
    if (targetOrderId > 0) {
      if (_orderAllKotIds.containsKey(targetOrderId)) {
        kotIdsToConfirm.addAll(_orderAllKotIds[targetOrderId]!);
      } else if (kotIdsToConfirm.isEmpty) {
        try {
          await getPosOrderDetail(targetOrderId);
          if (_orderAllKotIds.containsKey(targetOrderId)) {
            kotIdsToConfirm.addAll(_orderAllKotIds[targetOrderId]!);
          }
        } catch (_) {}
      }
    }

    bool anyConfirmed = false;
    for (final kId in kotIdsToConfirm) {
      if (kId <= 0) continue;
      try {
        final response = await _dio.post(ApiEndpoints.confirmKot(kId));
        if (response.statusCode == 200 || response.statusCode == 204) {
          anyConfirmed = true;
        }
      } catch (e) {
        debugPrint('confirmKot error for kot $kId: $e');
      }
    }
    if (anyConfirmed) return true;

    if (targetOrderId > 0) {
      final ok = await updatePosOrderStatus(targetOrderId, 'preparing');
      if (ok) return true;
      final confirmedOk = await updatePosOrderStatus(targetOrderId, 'confirmed');
      if (confirmedOk) return true;
    }
    return false;
  }

  Future<bool> rejectKot(int id, {int? orderId, required String reason}) async {
    final pendingIdx = _mockPendingConfirmations.indexWhere(
        (p) => (id > 0 && (p.id == id || p.kotId == id)) || (orderId != null && orderId > 0 && p.orderId == orderId));
    int targetOrderId = orderId ?? 0;
    int? targetTableId;
    if (pendingIdx != -1) {
      targetOrderId = _mockPendingConfirmations[pendingIdx].orderId;
      targetTableId = _mockPendingConfirmations[pendingIdx].tableId;
      _mockPendingConfirmations.removeAt(pendingIdx);
    }

    final oIdx = _mockOrders.indexWhere((o) => (targetOrderId > 0 && o.id == targetOrderId) || (id > 0 && o.id == id));
    if (oIdx != -1) {
      final order = _mockOrders[oIdx];
      targetTableId ??= order.tableId;
      _mockOrders[oIdx] = order.copyWith(
        orderStatus: 'cancelled',
        notes: 'Rejected: $reason',
      );
    }
    if (targetTableId != null) {
      _updateMockTableAfterConfirmation(targetTableId, confirmed: false);
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    if (id > 0) {
      try {
        final response = await _dio.post(
          ApiEndpoints.updateKotStatus(id),
          data: {'status': 'cancelled', 'reason': reason},
        );
        if (response.statusCode == 200 || response.statusCode == 204) return true;
      } catch (e) {
        debugPrint('rejectKot updateKotStatus error: $e');
      }
    }

    if (targetOrderId > 0) {
      final ok = await cancelPosOrder(targetOrderId);
      if (ok) return true;
    }
    return false;
  }

  Future<bool> updateKotStatus(int id, String status) async {
    if (_isDemoMode || !_hasAuthToken) return true;
    try {
      final resp = await _dio.post(ApiEndpoints.updateKotStatus(id), data: {'status': status});
      return resp.statusCode == 200 || resp.statusCode == 204;
    } catch (e) {
      debugPrint('updateKotStatus error: $e');
      return false;
    }
  }

  void _clearMockTableReadyState({int? tableId, int? orderId}) {
    const readyStatuses = {'ready', 'food_ready', 'food ready', 'ready_to_serve', 'ready to serve'};
    for (int i = 0; i < _mockTables.length; i++) {
      final tbl = _mockTables[i];
      final matchesTable = (tableId != null && tbl.id == tableId) ||
          (orderId != null &&
              (tbl.activeOrderId == orderId ||
                  tbl.runningOrders.any((ro) => ro is Map && ro['id']?.toString() == orderId.toString())));
      if (!matchesTable) continue;

      final updatedRunning = tbl.runningOrders.map((ro) {
        if (ro is Map) {
          final copy = Map<String, dynamic>.from(ro);
          final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
          final matchesOrd = orderId == null || copy['id']?.toString() == orderId.toString();
          if (matchesOrd && readyStatuses.contains(st)) {
            copy['status'] = 'served';
            if (copy.containsKey('order_status')) copy['order_status'] = 'served';
          }
          return copy;
        }
        return ro;
      }).toList();

      Map<String, dynamic>? updatedActive = tbl.activeOrder;
      if (updatedActive != null) {
        final copy = Map<String, dynamic>.from(updatedActive);
        final st = (copy['order_status'] ?? copy['status'] ?? '').toString().toLowerCase();
        if (readyStatuses.contains(st)) {
          copy['status'] = 'served';
          if (copy.containsKey('order_status')) copy['order_status'] = 'served';
        }
        updatedActive = copy;
      } else if (tbl.activeOrderId != null) {
        updatedActive = {
          'id': tbl.activeOrderId,
          'status': 'served',
          'order_status': 'served',
        };
      }

      _mockTables[i] = tbl.copyWith(
        readyRoundsCount: 0,
        runningOrders: updatedRunning,
        activeOrder: updatedActive,
      );
    }
  }

  Future<bool> markOrderServed(
    dynamic orderId, {
    int? tableId,
    List<int> kotIds = const [],
  }) async {
    final parsedOrderId = orderId is int ? orderId : int.tryParse(orderId?.toString() ?? '');
    int? resolvedTableId = tableId;

    final oIdx = _mockOrders.indexWhere((o) => o.id.toString() == orderId.toString());
    if (oIdx != -1) {
      final order = _mockOrders[oIdx];
      resolvedTableId ??= order.tableId;
      _mockOrders[oIdx] = order.copyWith(orderStatus: 'served');
    } else if (resolvedTableId != null) {
      for (int i = 0; i < _mockOrders.length; i++) {
        if (_mockOrders[i].tableId == resolvedTableId && _mockOrders[i].isReadyToServe) {
          _mockOrders[i] = _mockOrders[i].copyWith(orderStatus: 'served');
        }
      }
    }
    _clearMockTableReadyState(tableId: resolvedTableId, orderId: parsedOrderId);

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    // Gather all relevant KOT IDs and Order IDs to mark as served on the live backend
    final targetKotIds = <int>{...kotIds.where((k) => k > 0)};
    final targetOrderIds = <int>{if (parsedOrderId != null && parsedOrderId > 0) parsedOrderId};

    if (parsedOrderId != null && _orderReadyKotIds.containsKey(parsedOrderId)) {
      targetKotIds.addAll(_orderReadyKotIds[parsedOrderId]!);
    }

    // Query notifications summary to discover active ready KOT IDs & order IDs
    if (targetKotIds.isEmpty) {
      try {
        final summary = await getNotificationsSummary();
        if (summary != null) {
          for (final item in summary.readyToServe) {
            final matchOrder = parsedOrderId != null && item.orderId == parsedOrderId;
            final matchTable = resolvedTableId != null && item.tableId == resolvedTableId;
            if (matchOrder || matchTable) {
              if (item.kotId > 0) targetKotIds.add(item.kotId);
              if (item.orderId > 0) targetOrderIds.add(item.orderId);
            }
          }
        }
      } catch (_) {}
    }

    // Fallback: inspect order detail / table orders for KOT IDs
    if (targetKotIds.isEmpty && parsedOrderId != null && parsedOrderId > 0) {
      try {
        await getPosOrderDetail(parsedOrderId);
        if (_orderReadyKotIds.containsKey(parsedOrderId)) {
          targetKotIds.addAll(_orderReadyKotIds[parsedOrderId]!);
        } else if (_orderAllKotIds.containsKey(parsedOrderId)) {
          targetKotIds.addAll(_orderAllKotIds[parsedOrderId]!);
        }
      } catch (_) {}
    }
    if (targetKotIds.isEmpty && resolvedTableId != null) {
      try {
        final tOrders = await getTableOrders(resolvedTableId);
        for (final ord in tOrders) {
          if (ord.isReadyToServe) {
            targetOrderIds.add(ord.id);
          }
          if (_orderReadyKotIds.containsKey(ord.id)) {
            targetKotIds.addAll(_orderReadyKotIds[ord.id]!);
          }
        }
      } catch (_) {}
    }

    bool kotOk = false;
    for (final kId in targetKotIds) {
      final ok = await updateKotStatus(kId, 'served');
      if (ok) kotOk = true;
    }

    bool orderOk = false;
    for (final oId in targetOrderIds) {
      try {
        final response = await _dio.post(
          ApiEndpoints.posUpdateOrderStatus(oId),
          data: {
            'order_status': 'served',
            'status': 'served',
          },
        );
        if (response.statusCode == 200 || response.statusCode == 204) {
          orderOk = true;
        }
      } catch (e) {
        debugPrint('markOrderServed error for order $oId: $e');
      }
    }

    if (kotOk || orderOk) {
      if (parsedOrderId != null) _orderReadyKotIds.remove(parsedOrderId);
      return true;
    }
    return false;
  }

  /// Marks an order (and its table when no active orders remain) as completed so
  /// the table transitions from Running back to Available.
  Future<bool> completeTableOrder(
    dynamic orderId, {
    int? tableId,
    List<int> orderIds = const [],
  }) async {
    final parsedOrderId = orderId is int ? orderId : int.tryParse(orderId?.toString() ?? '');
    int? resolvedTableId = tableId;

    final targetOrderIds = <int>{
      if (parsedOrderId != null && parsedOrderId > 0) parsedOrderId,
      ...orderIds.where((id) => id > 0),
    };

    if (resolvedTableId != null) {
      for (final o in _mockOrders) {
        if (o.tableId == resolvedTableId && !o.isCompleted && !o.isDeclined) {
          targetOrderIds.add(o.id);
        } else if (o.tableId == resolvedTableId && o.isServed) {
          targetOrderIds.add(o.id);
        }
      }
    }

    if (!_isDemoMode && _hasAuthToken && resolvedTableId != null && targetOrderIds.isEmpty) {
      try {
        final tOrders = await getTableOrders(resolvedTableId);
        for (final ord in tOrders) {
          if (ord.id > 0 && ord.orderStatus.toLowerCase() != 'completed' && ord.orderStatus.toLowerCase() != 'cancelled') {
            targetOrderIds.add(ord.id);
          }
        }
      } catch (_) {}
    }

    bool liveOk = _isDemoMode || !_hasAuthToken;
    if (!_isDemoMode && _hasAuthToken) {
      if (targetOrderIds.isEmpty) {
        liveOk = true;
      } else {
        for (final oId in targetOrderIds) {
          final ok = await markPaymentCompleted(oId);
          if (ok) liveOk = true;
        }
      }
      if (liveOk && resolvedTableId != null) {
        try {
          await unlockTable(resolvedTableId);
        } catch (_) {}
      }
    }

    if (!liveOk) return false;

    for (int i = 0; i < _mockOrders.length; i++) {
      final ord = _mockOrders[i];
      if (targetOrderIds.contains(ord.id) || (resolvedTableId != null && ord.tableId == resolvedTableId && !ord.isDeclined)) {
        resolvedTableId ??= ord.tableId;
        _mockOrders[i] = ord.copyWith(
          orderStatus: 'completed',
          paymentStatus: 'paid',
        );
      }
    }

    if (resolvedTableId != null) {
      _clearMockTableToAvailable(resolvedTableId);
    }

    return true;
  }

  void _clearMockTableToAvailable(int tableId) {
    final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
    if (tIdx == -1) return;
    final tbl = _mockTables[tIdx];
    _mockTables[tIdx] = DiningTableModel(
      id: tbl.id,
      tableNumber: tbl.tableNumber,
      tableCode: tbl.tableCode,
      areaId: tbl.areaId,
      area: tbl.area,
      capacity: tbl.capacity,
      status: 'available',
      availableStatus: 'available',
      waiterId: tbl.waiterId,
      waiterName: tbl.waiterName,
      backupWaiterId: tbl.backupWaiterId,
      backupWaiterName: tbl.backupWaiterName,
      activeOrderId: null,
      activeWaiterRequestId: null,
      guestCount: 0,
      occupiedPaxTotal: 0,
      seatsLeft: tbl.capacity,
      isLocked: false,
      isLockedByMe: false,
      hasActiveWaiterRequest: false,
      activeWaiterRequestsCount: 0,
      billRequestsCount: 0,
      pendingConfirmationsCount: 0,
      readyRoundsCount: 0,
      isReservationActive: tbl.isReservationActive,
      reservationTime: tbl.reservationTime,
      reservationCustomer: tbl.reservationCustomer,
      reservationPartySize: tbl.reservationPartySize,
      runningOrders: const [],
      runningOrdersCount: 0,
      activeOrder: null,
    );
  }

  Future<BillModel?> getOrderBill(int id) async {
    if (!_isDemoMode && _hasAuthToken) {
      try {
        final response = await _dio.get(ApiEndpoints.orderBill(id));
        final data = response.data;
        if (data is Map<String, dynamic>) {
          final rawBill = data['bill'] is Map<String, dynamic>
              ? data['bill'] as Map<String, dynamic>
              : (data['order'] is Map<String, dynamic>
                  ? data['order'] as Map<String, dynamic>
                  : (data['data'] is Map<String, dynamic>
                      ? data['data'] as Map<String, dynamic>
                      : data));
          final parsed = BillModel.fromJson(rawBill);
          if (parsed.total > 0.001 || parsed.balanceDue > 0.001 || parsed.paidAmount > 0.001) {
            return parsed;
          }
        }
      } catch (e) {
        debugPrint('getOrderBill live endpoint notice: $e');
      }
      // Fallback to GET /api/v1/waiter/pos/orders/{id} which returns amount_due
      try {
        final response = await _dio.get(ApiEndpoints.posOrderDetail(id));
        final data = response.data;
        if (data is Map<String, dynamic>) {
          final orderData = (data['order'] is Map<String, dynamic>)
              ? data['order']
              : (data['data'] is Map<String, dynamic> ? data['data'] : data);
          if (orderData is Map<String, dynamic>) {
            return BillModel.fromJson(orderData);
          }
        }
      } catch (e) {
        debugPrint('getOrderBill orderDetail fallback notice: $e');
      }
    }

    // Local/mock calculation fallback
    final order = _mockOrders.cast<OrderModel?>().firstWhere((o) => o?.id == id, orElse: () => null);
    if (order == null) return null;

    final items = order.items
        .map((i) => BillItemModel(
              id: i.id,
              name: i.name,
              quantity: i.quantity,
              price: i.price,
              notes: i.notes,
              variation: i.variation,
              modifiers: i.modifiers,
            ))
        .toList();

    final subtotal = order.totalAmount > 0
        ? order.totalAmount
        : items.fold<double>(0.0, (sum, i) => sum + i.subtotal);
    final discount = subtotal >= 50 ? (subtotal * 0.10) : 0.0;
    final appliedOffers = subtotal >= 50 ? ['Bhojify Special 10% Off'] : <String>[];
    final tax = (subtotal - discount) * 0.05;
    final tipAmount = _mockTips[id] ?? 0.0;
    final total = (subtotal - discount + tax + tipAmount);
    final payments = _mockPayments[id] ?? [];
    final paidAmount = payments.fold<double>(0.0, (s, p) => s + p.amount);
    final balanceDue = (total - paidAmount).clamp(0.0, double.infinity);

    return BillModel(
      orderId: order.id,
      orderNumber: order.orderNumber,
      tableId: order.tableId,
      tableNumber: order.tableNumber,
      guestCount: order.guestCount,
      subtotal: subtotal,
      discount: discount,
      appliedOffers: appliedOffers,
      tax: tax,
      taxBreakdown: {
        'CGST (2.5%)': tax / 2,
        'SGST (2.5%)': tax / 2,
      },
      tipPercent: tipAmount > 0 ? ((tipAmount / (subtotal - discount)) * 100).roundToDouble() : 0.0,
      tipAmount: tipAmount,
      total: total,
      paidAmount: paidAmount,
      balanceDue: balanceDue,
      status: balanceDue <= 0.001 ? 'paid' : (paidAmount > 0.001 ? 'payment_due' : 'billed'),
      items: items,
      payments: payments,
    );
  }

  Future<bool> setOrderTip(int id, {double? amount, double? percent}) async {
    if (amount != null) {
      _mockTips[id] = amount;
    }
    if (_isDemoMode) return true;
    try {
      final Map<String, dynamic> tipData = {};
      if (amount != null) tipData['amount'] = amount;
      if (percent != null) tipData['percent'] = percent;
      await _dio.post(ApiEndpoints.orderTip(id), data: tipData);
      return true;
    } catch (e) {
      debugPrint('setOrderTip error: $e');
      return true;
    }
  }

  Future<bool> processOrderPayment(
    int id, {
    required String method,
    double? amount,
    double? tipAmount,
    bool markCompleted = false,
  }) async {
    final bill = await getOrderBill(id);
    final payAmount = amount ?? bill?.balanceDue ?? 0.0;

    if (tipAmount != null && tipAmount > 0) {
      _mockTips[id] = tipAmount;
    }

    if (payAmount > 0.001) {
      final newPayment = BillPaymentRecord(
        method: method.toLowerCase(),
        amount: payAmount,
        timestamp: DateTime.now(),
      );
      _mockPayments.putIfAbsent(id, () => []).add(newPayment);
    }

    // Calculate updated balance
    final updatedBill = await getOrderBill(id);
    final isSettled = (updatedBill?.balanceDue ?? 0.0) <= 0.001;
    final shouldComplete = markCompleted && isSettled;

    // Update in-memory order and table status
    final oIdx = _mockOrders.indexWhere((o) => o.id == id);
    if (oIdx != -1) {
      final order = _mockOrders[oIdx];
      _mockOrders[oIdx] = order.copyWith(
        orderStatus: shouldComplete ? 'completed' : (isSettled ? 'paid' : 'payment_due'),
        paymentStatus: isSettled ? 'paid' : 'pending',
      );
      final tIdx = _mockTables.indexWhere((t) => t.id == order.tableId);
      if (tIdx != -1) {
        if (isSettled) {
          _clearMockTableToAvailable(order.tableId);
        } else {
          _mockTables[tIdx] = _mockTables[tIdx].copyWith(
            status: 'occupied',
            availableStatus: 'running',
            billRequestsCount: 1,
          );
        }
      }
    }

    // Clear active bill requests for this table
    if (isSettled && bill != null) {
      final reqs = _mockRequests.where((r) => r.tableId == bill.tableId && r.isPending && r.type == 'bill').toList();
      for (final r in reqs) {
        await completeWaiterRequest(r.id);
      }
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    lastErrorMessage = null;
    try {
      final Map<String, dynamic> payData = {
        'payment_method': method.toLowerCase(),
        'amount': payAmount,
      };
      if (tipAmount != null) payData['tip_amount'] = tipAmount;
      final response = await _dio.post(ApiEndpoints.orderPayment(id), data: payData);
      final paymentOk = response.statusCode == 200 || response.statusCode == 201 || response.statusCode == 204;

      if (paymentOk && markCompleted) {
        final statusOk = await updatePosOrderStatus(id, 'completed');
        if (bill != null && bill.tableId > 0) {
          try {
            await unlockTable(bill.tableId);
          } catch (_) {}
        }
        return statusOk;
      }
      return paymentOk;
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final d = e.response!.data as Map;
        lastErrorMessage = d['message']?.toString() ?? d['error']?.toString();
      }
      debugPrint('processOrderPayment error: $e');
      return false;
    }
  }

  /// Marks an order's payment as completed (recording any remaining balance due
  /// and transitioning the order status to completed/paid so sales appear in
  /// the owner app).
  Future<bool> markPaymentCompleted(
    int id, {
    String method = 'cash',
    double? amount,
    double? tipAmount,
    int? tableId,
  }) async {
    final bill = await getOrderBill(id);
    double remainingDue = amount ?? bill?.balanceDue ?? 0.0;
    if (remainingDue <= 0.001 &&
        amount == null &&
        !_isDemoMode &&
        _hasAuthToken &&
        (bill == null || bill.total <= 0.001 || !bill.isFullyPaid)) {
      final orderDetail = await getPosOrderDetail(id);
      if (orderDetail != null && !orderDetail.isPaid && orderDetail.totalAmount > 0.001) {
        remainingDue = orderDetail.totalAmount;
      }
    }

    if (remainingDue > 0.001) {
      return processOrderPayment(
        id,
        method: method,
        amount: remainingDue,
        tipAmount: tipAmount,
        markCompleted: true,
      );
    }

    if (tipAmount != null && tipAmount > 0) {
      _mockTips[id] = tipAmount;
    }

    // Already paid in full: ensure local order/table and backend order status are marked completed
    int? resolvedTableId = tableId ?? bill?.tableId;
    final oIdx = _mockOrders.indexWhere((o) => o.id == id);
    if (oIdx != -1) {
      final order = _mockOrders[oIdx];
      resolvedTableId ??= order.tableId;
      _mockOrders[oIdx] = order.copyWith(
        orderStatus: 'completed',
        paymentStatus: 'paid',
      );
    }
    if (resolvedTableId != null && resolvedTableId > 0) {
      _clearMockTableToAvailable(resolvedTableId);
    }

    if (bill != null) {
      final reqs = _mockRequests.where((r) => r.tableId == bill.tableId && r.isPending && r.type == 'bill').toList();
      for (final r in reqs) {
        await completeWaiterRequest(r.id);
      }
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    final statusOk = await updatePosOrderStatus(id, 'completed');
    if (!statusOk && lastErrorDue != null && lastErrorDue! > 0.001) {
      return processOrderPayment(
        id,
        method: method,
        amount: lastErrorDue!,
        tipAmount: tipAmount,
        markCompleted: true,
      );
    }
    if (bill != null && bill.tableId > 0) {
      try {
        await unlockTable(bill.tableId);
      } catch (_) {}
    }
    return statusOk;
  }

  Future<List<OfferModel>> getOffers() async {
    if (_isDemoMode || !_hasAuthToken) {
      return List.unmodifiable(_mockOffers);
    }
    try {
      final response = await _dio.get(ApiEndpoints.posOffers);
      final dynamic raw = response.data;
      List<dynamic> list = [];
      if (raw is List) {
        list = raw;
      } else if (raw is Map && raw['data'] is List) {
        list = raw['data'];
      } else if (raw is Map && raw['offers'] is List) {
        list = raw['offers'];
      }
      if (list.isNotEmpty) {
        return list.map((e) => OfferModel.fromJson(e)).toList();
      }
      return List.unmodifiable(_mockOffers);
    } catch (e) {
      debugPrint('getOffers error: $e');
      return List.unmodifiable(_mockOffers);
    }
  }

  Future<bool> refreshOrderOffer(int id) async {
    if (_isDemoMode) return true;
    try {
      await _dio.post(ApiEndpoints.orderOffer(id));
      return true;
    } catch (e) {
      debugPrint('refreshOrderOffer error: $e');
      return false;
    }
  }

  Future<List<TableAssignmentModel>> getTableAssignments() async {
    if (_isDemoMode || !_hasAuthToken) {
      return _mockTables
          .where((t) => t.waiterId != null)
          .map((t) => TableAssignmentModel(id: t.id, tableId: t.id, waiterId: t.waiterId!))
          .toList();
    }
    try {
      final response = await _dio.get(ApiEndpoints.tableAssignments);
      final list = response.data as List;
      return list.map((e) => TableAssignmentModel.fromJson(e)).toList();
    } catch (e) {
      debugPrint('getTableAssignments error: $e');
      return _mockTables
          .where((t) => t.waiterId != null)
          .map((t) => TableAssignmentModel(id: t.id, tableId: t.id, waiterId: t.waiterId!))
          .toList();
    }
  }

  Future<bool> removeWaiterAssignment(int id) async {
    if (_isDemoMode) {
      final idx = _mockTables.indexWhere((t) => t.id == id);
      if (idx != -1) {
        _mockTables[idx] = _mockTables[idx].copyWith(waiterId: null, waiterName: null);
      }
      return true;
    }
    try {
      await _dio.delete(ApiEndpoints.removeWaiterAssignment(id));
      return true;
    } catch (e) {
      debugPrint('removeWaiterAssignment error: $e');
      return false;
    }
  }

  // Backward compatibility alias for requests status update
  Future<bool> updateWaiterRequestStatus({
    required int requestId,
    required String status,
    int? waiterId,
  }) async {
    if (status == 'completed') {
      return completeWaiterRequest(requestId);
    }

    if (status == 'attended') {
      await StorageService.instance.addAttendedRequestId(requestId);
    }

    final idx = _mockRequests.indexWhere((r) => r.id == requestId);
    if (idx != -1) {
      final req = _mockRequests[idx];
      _mockRequests[idx] = req.copyWith(
        status: status,
        attendedAt: DateTime.now(),
        waiterId: waiterId,
      );
      final remainingPending = _mockRequests.any((r) => r.tableId == req.tableId && r.isPending && r.id != requestId);
      if (!remainingPending) {
        _clearMockTableCallingState(req.tableId);
      }
    }

    if (_isDemoMode || !_hasAuthToken) {
      return true;
    }

    if (status == 'attended' && requestId < 90000) {
      try {
        final response = await _dio.post(
          ApiEndpoints.completeWaiterRequest(requestId),
          queryParameters: {'all': 0},
        );
        if (response.statusCode == 200 || response.statusCode == 204) {
          return true;
        }
      } catch (_) {}
    }

    try {
      final response = await _dio.patch(
        ApiEndpoints.updateWaiterRequest(requestId),
        data: {'status': status, 'waiter_id': waiterId},
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (_) {
      return true;
    }
  }

  // =============================================================
  // 3. POS Section APIs
  // =============================================================

  /// GET /api/v1/waiter/pos/menus
  /// Active menus for the branch.
  Future<List<Map<String, dynamic>>> getPosMenus() async {
    if (_isDemoMode || !_hasAuthToken) {
      return [
        {'id': 1, 'name': 'Main Dining Menu', 'is_active': true}
      ];
    }

    try {
      final response = await _dio.get(ApiEndpoints.posMenus);
      final data = response.data;
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().toList();
      } else if (data is Map && data['data'] is List) {
        return (data['data'] as List).whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (e) {
      debugPrint('getPosMenus error: $e');
      return [];
    }
  }

  /// GET /api/v1/waiter/pos/categories
  /// Item categories (supports ?menu_id= filter & fallback to /ajax/pos/categories).
  Future<List<CategoryModel>> getPosCategories({int? menuId}) async {
    if (_isDemoMode || !_hasAuthToken) {
      if (_isDemoMode) {
        await Future.delayed(const Duration(milliseconds: 150));
      }
      return List.unmodifiable(_mockCategories);
    }

    try {
      final response = await _dio.get(ApiEndpoints.posCategories(menuId: menuId));
      final data = response.data;
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().map((e) => CategoryModel.fromJson(e)).toList();
      } else if (data is Map && data['categories'] is List) {
        return (data['categories'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => CategoryModel.fromJson(e))
            .toList();
      } else if (data is Map && data['data'] is List) {
        return (data['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => CategoryModel.fromJson(e))
            .toList();
      }
    } catch (e) {
      debugPrint('ℹ️ [API Notice] posCategories primary endpoint failed ($e), trying ajaxPosCategories...');
    }

    // Fallback to web ajax endpoint
    try {
      await _ensureWebSession();
      final ajaxResp = await _dio.get(
        ApiEndpoints.ajaxPosCategories,
        options: Options(
          headers: {
            'Accept': 'application/json',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );
      final ajaxData = ajaxResp.data;
      if (ajaxData is List) {
        final list = ajaxData.whereType<Map<String, dynamic>>().map((e) => CategoryModel.fromJson(e)).toList();
        if (list.isNotEmpty) return list;
      }
    } catch (e) {
      debugPrint('ajaxPosCategories fallback notice: $e');
    }

    return List.unmodifiable(_mockCategories);
  }

  /// GET /api/v1/waiter/pos/items
  /// Menu items with variations, modifier groups, and options.
  /// Supports category_id, menu_id, search, and type (veg/non_veg/egg) filters.
  Future<List<MenuItemModel>> getPosItems({
    int? categoryId,
    int? menuId,
    String? search,
    String? type,
  }) async {
    if (_isDemoMode || !_hasAuthToken) {
      if (_isDemoMode) {
        await Future.delayed(const Duration(milliseconds: 150));
      }
      return _mockMenuItems.where((item) {
        if (categoryId != null && item.categoryId != categoryId) return false;
        if (search != null && search.isNotEmpty) {
          final q = search.toLowerCase();
          if (!item.name.toLowerCase().contains(q) && !item.description.toLowerCase().contains(q)) {
            return false;
          }
        }
        if (type != null && type.isNotEmpty && type != 'all') {
          if (item.type != type) return false;
        }
        return true;
      }).toList();
    }

    try {
      final endpoint = ApiEndpoints.posItems(
        categoryId: categoryId,
        menuId: menuId,
        search: search,
        type: type,
      );
      final response = await _dio.get(endpoint);
      final data = response.data;
      List<MenuItemModel> items = [];
      if (data is List) {
        items = data.whereType<Map<String, dynamic>>().map((e) => MenuItemModel.fromJson(e)).toList();
      } else if (data is Map && data['items'] is List) {
        items = (data['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => MenuItemModel.fromJson(e))
            .toList();
      } else if (data is Map && data['data'] is List) {
        items = (data['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => MenuItemModel.fromJson(e))
            .toList();
      }
      if (items.isNotEmpty) {
        return items;
      }
    } catch (e) {
      debugPrint('ℹ️ [API Notice] posItems endpoint failed ($e), trying ajaxPosItems...');
    }

    // Fallback to web ajax endpoint
    try {
      await _ensureWebSession();
      final ajaxResp = await _dio.get(
        '${ApiEndpoints.ajaxPosItems}?load_all=1&catalog_schema=2',
        options: Options(
          headers: {
            'Accept': 'application/json',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );
      final ajaxData = ajaxResp.data;
      if (ajaxData is Map && ajaxData['items'] is List) {
        final list = (ajaxData['items'] as List)
            .whereType<Map<String, dynamic>>()
            .map((e) => MenuItemModel.fromJson(e))
            .toList();
        if (list.isNotEmpty) {
          return list.where((item) {
            if (categoryId != null && item.categoryId != categoryId) return false;
            if (search != null && search.isNotEmpty) {
              final q = search.toLowerCase();
              if (!item.name.toLowerCase().contains(q) && !item.description.toLowerCase().contains(q)) {
                return false;
              }
            }
            if (type != null && type.isNotEmpty && type != 'all') {
              if (item.type != type) return false;
            }
            return true;
          }).toList();
        }
      }
    } catch (e) {
      debugPrint('ajaxPosItems fallback notice: $e');
    }

    return List.unmodifiable(_mockMenuItems);
  }

  /// GET /api/v1/waiter/pos/items/{id}
  Future<MenuItemModel?> getPosItemDetail(int id) async {
    if (_isDemoMode) {
      return _mockMenuItems.cast<MenuItemModel?>().firstWhere((i) => i?.id == id, orElse: () => null);
    }

    try {
      final response = await _dio.get(ApiEndpoints.posItemDetail(id));
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final itemData = data['data'] is Map<String, dynamic> ? data['data'] : data;
        return MenuItemModel.fromJson(itemData);
      }
      return null;
    } catch (e) {
      debugPrint('getPosItemDetail error: $e');
      return null;
    }
  }

  /// GET /api/v1/waiter/pos/order-types
  Future<List<dynamic>> getPosOrderTypes() async {
    if (_isDemoMode) {
      return ['dine_in', 'takeaway', 'delivery'];
    }
    try {
      final response = await _dio.get(ApiEndpoints.posOrderTypes);
      final data = response.data;
      if (data is List) return data;
      if (data is Map && data['data'] is List) return data['data'];
      return ['dine_in', 'takeaway', 'delivery'];
    } catch (e) {
      return ['dine_in', 'takeaway', 'delivery'];
    }
  }

  /// GET /api/v1/waiter/pos/taxes
  Future<List<dynamic>> getPosTaxes() async {
    if (_isDemoMode) return [];
    try {
      final response = await _dio.get(ApiEndpoints.posTaxes);
      final data = response.data;
      if (data is List) return data;
      if (data is Map && data['data'] is List) return data['data'];
      return [];
    } catch (_) {
      return [];
    }
  }

  /// GET /api/v1/waiter/pos/extra-charges/{orderType}
  Future<dynamic> getPosExtraCharges(String orderType) async {
    if (_isDemoMode) return null;
    try {
      final response = await _dio.get(ApiEndpoints.posExtraCharges(orderType));
      return response.data;
    } catch (_) {
      return null;
    }
  }

  /// GET /api/v1/waiter/pos/customers
  Future<List<dynamic>> getPosCustomers({String? search}) async {
    if (_isDemoMode) return [];
    try {
      final response = await _dio.get(ApiEndpoints.posCustomers(search: search));
      final data = response.data;
      if (data is List) return data;
      if (data is Map && data['data'] is List) return data['data'];
      return [];
    } catch (_) {
      return [];
    }
  }

  /// POST /api/v1/waiter/pos/customers
  Future<dynamic> createPosCustomer(Map<String, dynamic> payload) async {
    if (_isDemoMode) return payload;
    try {
      final response = await _dio.post(ApiEndpoints.posCreateCustomer, data: payload);
      return response.data;
    } catch (e) {
      debugPrint('createPosCustomer error: $e');
      return null;
    }
  }

  /// POST /api/v1/waiter/pos/calculate-total
  /// Accurately computes subtotal, discounts, extra charges, taxes, and grand total.
  Future<Map<String, dynamic>?> calculatePosTotal(Map<String, dynamic> payload) async {
    if (_isDemoMode || !_hasAuthToken) return null;
    try {
      final response = await _dio.post(ApiEndpoints.posCalculateTotal, data: payload);
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return data['data'] is Map<String, dynamic> ? data['data'] : data;
      }
      return null;
    } catch (e) {
      debugPrint('calculatePosTotal error: $e');
      return null;
    }
  }

  /// POST /api/v1/waiter/pos/orders
  /// Place Order & KOT: Creates order, creates initial KOT, links items,
  /// sets table to running, assigns waiter, and broadcasts NewOrderCreated.
  Future<OrderModel?> submitOrder({
    required int tableId,
    required String tableNumber,
    required int waiterId,
    required String waiterName,
    required int guestCount,
    String orderType = 'dine_in',
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final now = DateTime.now();
    final newOrderId = now.millisecondsSinceEpoch % 100000;
    final orderUuid = 'ord-${now.microsecondsSinceEpoch}';

    if (_isDemoMode) {
      await Future.delayed(const Duration(milliseconds: 250));
      double total = 0.0;
      List<OrderItemModel> orderItems = [];
      for (final it in items) {
        final q = it['quantity'] as int? ?? 1;
        final p = (it['price'] as num?)?.toDouble() ?? 0.0;
        total += p * q;
        orderItems.add(OrderItemModel(
          id: it['item_id'] as int? ?? 1,
          name: it['name']?.toString() ?? 'Item',
          quantity: q,
          price: p,
          notes: it['notes']?.toString(),
        ));
      }

      final newOrder = OrderModel(
        id: newOrderId,
        uuid: orderUuid,
        orderNumber: 'ORD-#$newOrderId',
        tableId: tableId,
        tableNumber: tableNumber,
        waiterId: waiterId,
        waiterName: waiterName,
        waiterResponse: 'accepted',
        waiterResponseAt: now,
        orderStatus: 'preparing',
        totalAmount: total,
        guestCount: guestCount,
        notes: notes,
        items: orderItems,
        createdAt: now,
      );

      _mockOrders.insert(0, newOrder);

      // Update table to occupied for dine-in table orders
      if (tableId > 0) {
        final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
        if (tIdx != -1) {
          _mockTables[tIdx] = _mockTables[tIdx].copyWith(
            status: 'occupied',
            activeOrderId: newOrderId,
            waiterId: waiterId,
            waiterName: waiterName,
            guestCount: guestCount,
            isLocked: false,
          );
        }
      }

      return newOrder;
    }

    try {
      final isDineIn = orderType == 'dine_in';
      final payload = {
        'table_id': (isDineIn && tableId > 0) ? tableId : null,
        'order_type': orderType,
        'waiter_id': waiterId,
        'guest_count': guestCount,
        'number_of_pax': guestCount,
        'notes': notes,
        'items': items,
      };

      final response = await _dio.post(
        ApiEndpoints.posOrders,
        data: payload,
      );

      final data = response.data;
      if (data is Map<String, dynamic>) {
        if (data['success'] == false) {
          throw Exception(data['message']?.toString() ?? 'Failed to create order');
        }
        final orderData = (data['order'] is Map<String, dynamic>)
            ? data['order']
            : (data['data'] is Map<String, dynamic> ? data['data'] : data);
        return OrderModel.fromJson(orderData);
      }
      return null;
    } catch (e) {
      debugPrint('submitOrder error: $e');
      if (e is DioException && e.response?.data is Map) {
        final msg = e.response!.data['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception(msg);
        }
      }
      if (e is! Exception || !e.toString().contains('Failed to create order')) {
        await StorageService.instance.addOfflineOrder({
          'table_id': tableId,
          'table_number': tableNumber,
          'order_type': orderType,
          'waiter_id': waiterId,
          'waiter_name': waiterName,
          'guest_count': guestCount,
          'notes': notes,
          'items': items,
          'timestamp': now.toIso8601String(),
        });
      }
      rethrow;
    }
  }

  /// POST /api/v1/waiter/pos/orders/{id}/kot
  /// Add KOT to Running Order: Appends a new KOT to an existing active table order
  /// and recalculates totals.
  Future<OrderModel?> addKotToOrder(int orderId, List<Map<String, dynamic>> items, {String? notes}) async {
    if (_isDemoMode) {
      await Future.delayed(const Duration(milliseconds: 200));
      final idx = _mockOrders.indexWhere((o) => o.id == orderId);
      if (idx != -1) {
        final existing = _mockOrders[idx];
        final updatedItems = List<OrderItemModel>.from(existing.items);
        double extraTotal = 0;
        for (final it in items) {
          final q = it['quantity'] as int? ?? 1;
          final p = (it['price'] as num?)?.toDouble() ?? 0.0;
          extraTotal += p * q;
          updatedItems.add(OrderItemModel(
            id: it['item_id'] as int? ?? 1,
            name: it['name']?.toString() ?? 'Item',
            quantity: q,
            price: p,
            notes: it['notes']?.toString() ?? it['note']?.toString(),
          ));
        }
        final updated = existing.copyWith(
          items: updatedItems,
          totalAmount: existing.totalAmount + extraTotal,
        );
        _mockOrders[idx] = updated;
        return updated;
      }
      return null;
    }

    try {
      final response = await _dio.post(
        ApiEndpoints.posAddKot(orderId),
        data: {
          'items': items,
          'notes': notes,
        },
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        if (data['success'] == false) {
          throw Exception(data['message']?.toString() ?? 'Failed to add KOT');
        }
        final orderMap = data['order'] is Map<String, dynamic>
            ? data['order']
            : (data['kot'] is Map && data['kot']['order'] is Map<String, dynamic>
                ? data['kot']['order']
                : null);
        if (orderMap != null) {
          return OrderModel.fromJson(orderMap);
        }
      }
      return await getPosOrderDetail(orderId);
    } catch (e) {
      debugPrint('addKotToOrder error: $e');
      if (e is DioException && e.response?.data is Map) {
        final msg = e.response!.data['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          throw Exception(msg);
        }
      }
      rethrow;
    }
  }

  /// GET /api/v1/waiter/pos/orders/{id}
  Future<OrderModel?> getPosOrderDetail(int id) async {
    if (_isDemoMode || !_hasAuthToken) {
      return _mockOrders.cast<OrderModel?>().firstWhere((o) => o?.id == id, orElse: () => null);
    }

    try {
      final response = await _dio.get(ApiEndpoints.posOrderDetail(id));
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final orderData = (data['order'] is Map<String, dynamic>)
            ? data['order']
            : (data['data'] is Map<String, dynamic> ? data['data'] : data);
        if (orderData is Map<String, dynamic>) {
          recordOrderKotsFromJson(orderData);
          return OrderModel.fromJson(orderData);
        }
      }
      return null;
    } catch (e) {
      debugPrint('getPosOrderDetail error: $e');
      return null;
    }
  }

  /// POST /api/v1/waiter/pos/orders/{id}/status
  Future<bool> updatePosOrderStatus(
    dynamic orderId,
    String status, {
    String? paymentStatus,
  }) async {
    lastErrorMessage = null;
    lastErrorDue = null;
    if (_isDemoMode) {
      final idx = _mockOrders.indexWhere((o) => o.id.toString() == orderId.toString());
      if (status.toLowerCase() == 'completed' && idx != -1 && paymentStatus?.toLowerCase() != 'paid') {
        final order = _mockOrders[idx];
        final bill = await getOrderBill(order.id);
        final due = bill?.balanceDue ?? (order.isPaid ? 0.0 : order.totalAmount);
        if (!order.isPaid && due > 0.001) {
          lastErrorMessage = 'Bill is not paid yet. Amount due: ${due.toStringAsFixed(2)}';
          return false;
        }
      }
      if (idx != -1) {
        _mockOrders[idx] = _mockOrders[idx].copyWith(
          orderStatus: status,
          paymentStatus: paymentStatus ?? _mockOrders[idx].paymentStatus,
        );
      }
      return true;
    }

    try {
      final response = await _dio.post(
        ApiEndpoints.posUpdateOrderStatus(orderId),
        data: {
          'order_status': status,
          if (status.toLowerCase() != 'completed') 'status': status,
          if (paymentStatus != null && status.toLowerCase() != 'completed')
            'payment_status': paymentStatus,
        },
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      if (e is DioException && e.response?.data is Map) {
        final d = e.response!.data as Map;
        lastErrorMessage = d['message']?.toString() ?? d['error']?.toString();
        if (d['errors'] is Map && d['errors']['due'] != null) {
          final rawDue = d['errors']['due'];
          lastErrorDue = rawDue is num
              ? rawDue.toDouble()
              : double.tryParse(rawDue.toString());
        }
      }
      debugPrint('updatePosOrderStatus error: $e');
      return false;
    }
  }

  /// POST /api/v1/waiter/pos/orders/{id}/cancel
  Future<bool> cancelPosOrder(dynamic orderId) async {
    if (_isDemoMode) {
      final idx = _mockOrders.indexWhere((o) => o.id.toString() == orderId.toString());
      if (idx != -1) {
        final order = _mockOrders[idx];
        _mockOrders[idx] = order.copyWith(orderStatus: 'cancelled');
        final tIdx = _mockTables.indexWhere((t) => t.id == order.tableId);
        if (tIdx != -1) {
          _mockTables[tIdx] = _mockTables[tIdx].copyWith(status: 'vacant', isLocked: false, activeOrderId: null);
        }
      }
      return true;
    }

    try {
      final response = await _dio.post(ApiEndpoints.posCancelOrder(orderId));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('cancelPosOrder error: $e');
      return false;
    }
  }

  /// DELETE /api/v1/waiter/pos/orders/{orderId}/items/{itemId}
  Future<bool> removePosOrderItem(dynamic orderId, dynamic itemId) async {
    if (_isDemoMode) return true;
    try {
      final response = await _dio.delete(ApiEndpoints.posRemoveItem(orderId, itemId));
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('removePosOrderItem error: $e');
      return false;
    }
  }

  /// GET /api/v1/waiter/pos/unpaid-tables
  Future<List<dynamic>> getPosUnpaidTables() async {
    if (_isDemoMode) return [];
    try {
      final response = await _dio.get(ApiEndpoints.posUnpaidTables);
      final data = response.data;
      if (data is List) return data;
      if (data is Map && data['data'] is List) return data['data'];
      return [];
    } catch (e) {
      debugPrint('getPosUnpaidTables error: $e');
      return [];
    }
  }

  /// POST /api/v1/waiter/pos/merge-tables
  Future<bool> mergePosTables(int primaryTableId, List<int> secondaryTableIds) async {
    if (_isDemoMode) return true;
    try {
      final response = await _dio.post(
        ApiEndpoints.posMergeTables,
        data: {
          'primary_table_id': primaryTableId,
          'secondary_table_ids': secondaryTableIds,
        },
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('mergePosTables error: $e');
      return false;
    }
  }

  /// POST /api/v1/waiter/pos/orders/{orderId}/waiter
  Future<bool> updateOrderWaiter(dynamic orderId, int? waiterId) async {
    if (_isDemoMode) {
      final idx = _mockOrders.indexWhere((o) => o.id.toString() == orderId.toString());
      if (idx != -1) {
        final waiter = waiterId != null
            ? _mockWaiters.firstWhere((w) => w.id == waiterId, orElse: () => _mockWaiters.first)
            : null;
        _mockOrders[idx] = _mockOrders[idx].copyWith(
          waiterId: waiterId,
          waiterName: waiter?.name,
        );
      }
      return true;
    }

    try {
      final response = await _dio.post(
        ApiEndpoints.posUpdateOrderWaiter(orderId),
        data: {'waiter_id': waiterId},
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      debugPrint('updateOrderWaiter error: $e');
      return false;
    }
  }

  // =============================================================
  // Legacy / Supplementary Methods
  // =============================================================

  Future<List<WaiterModel>> getWaiters() async {
    if (_isDemoMode) {
      return List.unmodifiable(_mockWaiters);
    }
    final currentWaiter = StorageService.instance.waiterUser;
    if (currentWaiter != null) {
      return [currentWaiter];
    }
    return List.unmodifiable(_mockWaiters);
  }

  Future<bool> updateWaiterResponseStatus(String uuid, String status) async {
    if (_isDemoMode || !_hasAuthToken) {
      _updateMockOrderWaiterResponse(uuid, status);
      return true;
    }

    String effectiveUuid = uuid;
    int? numericOrderId = int.tryParse(uuid);

    // If order UUID is numeric or not full UUID, resolve real UUID via pos order detail or unpaid tables
    if (numericOrderId != null || effectiveUuid.length < 15) {
      // 1. Try finding in _mockOrders
      final mockMatch = _mockOrders.where((o) => o.id.toString() == uuid || o.uuid == uuid);
      if (mockMatch.isNotEmpty && mockMatch.first.uuid.length > 15) {
        effectiveUuid = mockMatch.first.uuid;
        numericOrderId ??= mockMatch.first.id;
      }

      // 2. Try getting POS order detail if numeric
      if (numericOrderId != null && (effectiveUuid == uuid || effectiveUuid.length < 15)) {
        try {
          final detail = await getPosOrderDetail(numericOrderId);
          if (detail != null && detail.uuid.isNotEmpty && detail.uuid.length > 15) {
            effectiveUuid = detail.uuid;
          }
        } catch (_) {}
      }

      // 3. Try scanning unpaid tables
      if (effectiveUuid == uuid || effectiveUuid.length < 15) {
        try {
          final unpaid = await getPosUnpaidTables();
          for (final t in unpaid) {
            if (t is Map<String, dynamic>) {
              final uo = t['unpaid_orders'] ?? t['running_orders'];
              if (uo is List) {
                for (final ord in uo) {
                  if (ord is Map<String, dynamic>) {
                    if (ord['id']?.toString() == uuid || ord['order_number']?.toString() == uuid) {
                      final realUuid = ord['uuid']?.toString();
                      if (realUuid != null && realUuid.length > 15) {
                        effectiveUuid = realUuid;
                        numericOrderId ??= ord['id'] is int ? ord['id'] as int : int.tryParse(ord['id'].toString());
                        break;
                      }
                    }
                  }
                }
              }
            }
            if (effectiveUuid.length > 15) break;
          }
        } catch (_) {}
      }
    }

    // Ensure web session cookies are available
    await _ensureWebSession();

    final formMap = <String, dynamic>{
      'waiter_response': status,
    };

    Future<Response> sendStatus() {
      String? xsrfToken = _cookies['XSRF-TOKEN'];
      if (xsrfToken != null) {
        try {
          xsrfToken = Uri.decodeComponent(xsrfToken);
        } catch (_) {}
      }
      final cookieHeader = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

      return _dio.post(
        ApiEndpoints.orderWaiterStatus(effectiveUuid),
        data: formMap,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          followRedirects: false,
          validateStatus: (s) => s != null && s < 400,
          headers: {
            'Accept': 'application/json, text/plain, */*',
            'X-Requested-With': 'XMLHttpRequest',
            if (xsrfToken != null && xsrfToken.isNotEmpty) 'X-XSRF-TOKEN': xsrfToken,
            if (cookieHeader.isNotEmpty) 'Cookie': cookieHeader,
          },
        ),
      );
    }

    bool isSuccessResponse(Response resp) {
      if (resp.statusCode != 200) return false;
      final dataStr = resp.data.toString();
      if (dataStr.contains('<!DOCTYPE html>') || dataStr.contains('name="_token"')) {
        return false;
      }
      return true;
    }

    try {
      var response = await sendStatus();
      if (isSuccessResponse(response)) {
        _updateMockOrderWaiterResponse(effectiveUuid, status);
        if (numericOrderId != null) {
          try {
            await updatePosOrderStatus(numericOrderId, status == 'accepted' ? 'preparing' : 'placed');
          } catch (_) {}
        }
        return true;
      } else {
        // May have received redirect or session expired, force re-authenticate
        await _ensureWebSession(forceRefresh: true);
        var retryResp = await sendStatus();
        if (isSuccessResponse(retryResp)) {
          _updateMockOrderWaiterResponse(effectiveUuid, status);
          if (numericOrderId != null) {
            try {
              await updatePosOrderStatus(numericOrderId, status == 'accepted' ? 'preparing' : 'placed');
            } catch (_) {}
          }
          return true;
        }
      }
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode == 419 || statusCode == 401 || statusCode == 302) {
        debugPrint('⚠️ Web session expired (HTTP $statusCode). Re-authenticating web session...');
        await _ensureWebSession(forceRefresh: true);
        try {
          final retryResp = await sendStatus();
          if (isSuccessResponse(retryResp)) {
            _updateMockOrderWaiterResponse(effectiveUuid, status);
            if (numericOrderId != null) {
              try {
                await updatePosOrderStatus(numericOrderId, status == 'accepted' ? 'preparing' : 'placed');
              } catch (_) {}
            }
            return true;
          }
        } catch (retryError) {
          debugPrint('⚠️ Retry orderWaiterStatus failed: $retryError');
        }
      }

      // Also try updating POS kitchen order status directly
      if (numericOrderId != null) {
        try {
          final posOk = await updatePosOrderStatus(numericOrderId, status == 'accepted' ? 'preparing' : 'placed');
          if (posOk) {
            _updateMockOrderWaiterResponse(effectiveUuid, status);
            return true;
          }
        } catch (_) {}
      }

      if (_mockOrders.any((o) => o.uuid == effectiveUuid || o.id.toString() == effectiveUuid)) {
        _updateMockOrderWaiterResponse(effectiveUuid, status);
        return true;
      }
      debugPrint('updateWaiterResponseStatus error: $e');
      return false;
    } catch (e) {
      if (numericOrderId != null) {
        try {
          final posOk = await updatePosOrderStatus(numericOrderId, status == 'accepted' ? 'preparing' : 'placed');
          if (posOk) {
            _updateMockOrderWaiterResponse(effectiveUuid, status);
            return true;
          }
        } catch (_) {}
      }
      if (_mockOrders.any((o) => o.uuid == effectiveUuid || o.id.toString() == effectiveUuid)) {
        _updateMockOrderWaiterResponse(effectiveUuid, status);
        return true;
      }
      debugPrint('updateWaiterResponseStatus error: $e');
      return false;
    }
    return false;
  }

  void _updateMockOrderWaiterResponse(String uuid, String status) {
    final idx = _mockOrders.indexWhere((o) => o.uuid == uuid || o.id.toString() == uuid);
    if (idx != -1) {
      _mockOrders[idx] = _mockOrders[idx].copyWith(
        waiterResponse: status,
        waiterResponseAt: DateTime.now(),
        orderStatus: status == 'accepted' ? 'preparing' : _mockOrders[idx].orderStatus,
      );
    }
  }

  Future<bool> acceptOrder(String uuid) async {
    return updateWaiterResponseStatus(uuid, 'accepted');
  }

  Future<bool> declineOrder(String uuid, {String? reason}) async {
    return updateWaiterResponseStatus(uuid, 'declined');
  }

  Future<WaiterRequestModel?> createWaiterRequest({
    required int tableId,
    required String tableNumber,
    required String note,
    String type = 'call',
    String area = 'Main Dining',
    int? waiterId,
    String? waiterName,
  }) async {
    final newReq = WaiterRequestModel(
      id: DateTime.now().millisecondsSinceEpoch % 100000,
      tableId: tableId,
      tableNumber: tableNumber,
      area: area,
      status: 'pending',
      type: type,
      note: note,
      createdAt: DateTime.now(),
      waiterId: waiterId,
      waiterName: waiterName,
    );

    if (_isDemoMode) {
      _mockRequests.insert(0, newReq);
      final tIdx = _mockTables.indexWhere((t) => t.id == tableId);
      if (tIdx != -1) {
        _mockTables[tIdx] = _mockTables[tIdx].copyWith(status: 'calling', activeWaiterRequestId: newReq.id);
      }
      return newReq;
    }

    try {
      final response = await _dio.post(
        ApiEndpoints.waiterRequests,
        data: {
          'table_id': tableId,
          'note': note,
          'type': type,
          'waiter_id': waiterId,
        },
      );
      if (response.data is Map<String, dynamic>) {
        return WaiterRequestModel.fromJson(response.data);
      }
      return newReq;
    } catch (_) {
      _mockRequests.insert(0, newReq);
      return newReq;
    }
  }

  Future<BootstrapDataModel> getBootstrap() async {
    if (_isDemoMode) {
      return BootstrapDataModel(
        branch: {'id': 1, 'name': 'RestPOS Downtown Central', 'currency': '\$'},
        waiters: List.unmodifiable(_mockWaiters),
        tables: List.unmodifiable(_mockTables),
        categories: List.unmodifiable(_mockCategories),
        menuItems: List.unmodifiable(_mockMenuItems),
        recentOrders: List.unmodifiable(_mockOrders),
      );
    }
    try {
      final response = await _dio.get(ApiEndpoints.bootstrap);
      if (response.data is Map<String, dynamic>) {
        return BootstrapDataModel.fromJson(response.data);
      }
      return MockRestaurantData.getBootstrapData();
    } catch (_) {
      return MockRestaurantData.getBootstrapData();
    }
  }

  static List<OrderModel> _sortOrdersNewestFirst(List<OrderModel> list) {
    final sorted = List<OrderModel>.from(list);
    sorted.sort((a, b) {
      final cmp = b.createdAt.compareTo(a.createdAt);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });
    return sorted;
  }

  Future<List<OrderModel>> getRecentOrders() async {
    if (_isDemoMode || !_hasAuthToken) {
      return List.unmodifiable(_sortOrdersNewestFirst(_mockOrders));
    }
    try {
      final List<OrderModel> orders = [];

      void extractFromList(List list) {
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            final rawOrders = item['unpaid_orders'] ?? item['running_orders'] ?? item['orders'];
            if (rawOrders is List) {
              final tNum = item['table_label']?.toString() ??
                  item['table_code']?.toString() ??
                  item['table_number']?.toString() ??
                  'T-${item['id']}';
              final tId = item['id'] is int ? item['id'] as int : int.tryParse(item['id'].toString()) ?? 0;
              final tWaiterId = item['waiter_id'] is int
                  ? item['waiter_id']
                  : int.tryParse(item['waiter_id']?.toString() ?? '');
              final tWaiterName = item['waiter_name']?.toString() ??
                  (item['waiter'] is Map ? item['waiter']['name']?.toString() : null);

              if (tId > 0 && tWaiterId != null) {
                recordTableWaiter(tId, tWaiterId);
              }

              for (final o in rawOrders) {
                if (o is Map<String, dynamic>) {
                  final copy = Map<String, dynamic>.from(o);
                  copy['table_number'] ??= tNum;
                  copy['table_id'] ??= tId;
                  if (copy['waiter_id'] == null && tWaiterId != null) {
                    copy['waiter_id'] = tWaiterId;
                  }
                  if (copy['waiter_name'] == null && tWaiterName != null) {
                    copy['waiter_name'] = tWaiterName;
                  }
                  final ord = OrderModel.fromJson(copy);
                  recordOrderWaiter(ord.id, ord.waiterId);
                  orders.add(ord);
                }
              }
            } else if (item.containsKey('order_number') ||
                item.containsKey('order_no') ||
                item.containsKey('total_amount')) {
              final ord = OrderModel.fromJson(item);
              recordOrderWaiter(ord.id, ord.waiterId);
              orders.add(ord);
            }
          }
        }
      }

      // 1. Primary: REST API endpoint /api/v1/waiter/pos/unpaid-tables (Sanctum Bearer auth)
      try {
        final unpaidResponse = await _dio.get(ApiEndpoints.posUnpaidTables);
        final unpaidData = unpaidResponse.data;
        if (unpaidData is List) {
          extractFromList(unpaidData);
        } else if (unpaidData is Map) {
          final tablesList = unpaidData['tables'] ?? unpaidData['data'] ?? unpaidData['unpaid_tables'];
          if (tablesList is List) {
            extractFromList(tablesList);
          } else if (unpaidData['orders'] is List) {
            extractFromList(unpaidData['orders'] as List);
          }
        }
      } catch (e) {
        debugPrint('posUnpaidTables fetch notice: $e');
      }

      // 2. Fallback: extract running orders from tables endpoint (/api/v1/waiter/tables?all=true)
      if (orders.isEmpty) {
        try {
          final tables = await getTables(all: true);
          for (final table in tables) {
            for (final ro in table.runningOrders) {
              if (ro is Map<String, dynamic>) {
                final copy = Map<String, dynamic>.from(ro);
                copy['table_number'] ??= table.tableNumber;
                copy['table_id'] ??= table.id;
                orders.add(OrderModel.fromJson(copy));
              }
            }
          }
        } catch (e) {
          debugPrint('tables runningOrders fetch notice: $e');
        }
      }

      if (orders.isNotEmpty) {
        // Deduplicate orders by uuid or id
        final seenIds = <dynamic>{};
        final uniqueOrders = <OrderModel>[];
        for (final ord in orders) {
          final key = ord.uuid.isNotEmpty ? ord.uuid : ord.id;
          if (seenIds.add(key)) {
            uniqueOrders.add(ord);
          }
        }
        return _sortOrdersNewestFirst(uniqueOrders);
      }

      return _sortOrdersNewestFirst(orders);
    } catch (e) {
      debugPrint('getRecentOrders error: $e');
      return List.unmodifiable(_sortOrdersNewestFirst(_mockOrders));
    }
  }

  Future<bool> syncOfflineOrders(List<Map<String, dynamic>> queuedOrders) async {
    if (queuedOrders.isEmpty) return true;
    if (_isDemoMode) return true;
    try {
      final response = await _dio.post(ApiEndpoints.offlineOrders, data: {'orders': queuedOrders});
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (_) {
      return false;
    }
  }
}
