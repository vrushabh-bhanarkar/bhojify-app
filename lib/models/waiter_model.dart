class WaiterModel {
  final int id;
  final String name;
  final String email;
  final String? code;
  final String? phone;
  final String status;
  final bool isRestricted;
  final String? avatar;
  final int assignedTablesCount;
  final int activeOrdersCount;
  final String? role;
  final List<String> roles;
  final bool isAdmin;
  final bool? isWaiterFlag;

  const WaiterModel({
    required this.id,
    required this.name,
    required this.email,
    this.code,
    this.phone,
    this.status = 'active',
    this.isRestricted = false,
    this.avatar,
    this.assignedTablesCount = 0,
    this.activeOrdersCount = 0,
    this.role,
    this.roles = const [],
    this.isAdmin = false,
    this.isWaiterFlag,
  });

  static List<String> _extractRoles(Map<String, dynamic> json) {
    final extracted = <String>[];
    void addRoleName(dynamic value) {
      if (value == null) return;
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isNotEmpty) extracted.add(trimmed);
      } else if (value is Map) {
        for (final key in ['name', 'display_name', 'slug', 'role', 'title']) {
          final v = value[key]?.toString().trim();
          if (v != null && v.isNotEmpty) extracted.add(v);
        }
      } else if (value is List) {
        for (final item in value) {
          addRoleName(item);
        }
      }
    }

    for (final key in ['role', 'role_name', 'user_role', 'user_type', 'type', 'role_display_name', 'roles']) {
      if (json.containsKey(key)) {
        addRoleName(json[key]);
      }
    }
    return extracted.toSet().toList();
  }

  static bool checkIsAuthorizedWaiter({
    String? role,
    List<String> roles = const [],
    bool isAdmin = false,
    bool? isWaiterFlag,
  }) {
    if (isAdmin) return false;
    if (isWaiterFlag == false) return false;

    final allRoles = <String>[
      if (role != null && role.trim().isNotEmpty) role.trim(),
      ...roles.map((r) => r.trim()).where((r) => r.isNotEmpty),
    ].map((r) => r.toLowerCase()).toList();

    if (allRoles.isEmpty) {
      return isWaiterFlag ?? true;
    }

    final hasWaiterRole = allRoles.any(
      (r) => r == 'waiter' || r.startsWith('waiter_') || r.startsWith('waiter-') || r.contains('waiter'),
    );
    final hasNonWaiterPrivilegedRole = allRoles.any(
      (r) =>
          r.contains('admin') ||
          r.contains('owner') ||
          r.contains('branch head') ||
          r.contains('branch_head') ||
          r.contains('manager') ||
          r.contains('chef') ||
          r.contains('kitchen') ||
          r.contains('cashier'),
    );

    if (hasNonWaiterPrivilegedRole) return false;
    return hasWaiterRole;
  }

  /// Returns true only for Waiter-authorized accounts (rejects Admin/other non-waiter roles).
  bool get isAuthorizedWaiter => checkIsAuthorizedWaiter(
        role: role,
        roles: roles,
        isAdmin: isAdmin,
        isWaiterFlag: isWaiterFlag,
      );

  factory WaiterModel.fromJson(Map<String, dynamic> json) {
    final parsedRoles = _extractRoles(json);
    final rawSingleRole = (json['role'] is String ? json['role'] : null) ??
        json['role_name']?.toString() ??
        json['user_role']?.toString() ??
        json['user_type']?.toString() ??
        json['type']?.toString() ??
        (parsedRoles.isNotEmpty ? parsedRoles.first : null);

    bool parseTruthy(dynamic val) =>
        val == true || val == 1 || val?.toString().toLowerCase() == 'true' || val?.toString() == '1';

    final adminFlag = parseTruthy(json['is_admin']) ||
        parseTruthy(json['isAdmin']) ||
        parseTruthy(json['is_super_admin']) ||
        parseTruthy(json['is_owner']) ||
        parseTruthy(json['is_restaurant_admin']);

    bool? waiterFlag;
    if (json.containsKey('is_waiter') && json['is_waiter'] != null) {
      waiterFlag = parseTruthy(json['is_waiter']);
    } else if (json.containsKey('isWaiter') && json['isWaiter'] != null) {
      waiterFlag = parseTruthy(json['isWaiter']);
    }

    return WaiterModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      code: json['code']?.toString() ?? json['waiter_code']?.toString(),
      phone: json['phone']?.toString(),
      status: json['status']?.toString() ?? 'active',
      isRestricted: json['is_restricted'] == true || json['restricted'] == 1,
      avatar: json['avatar']?.toString(),
      assignedTablesCount: json['assigned_tables_count'] is int
          ? json['assigned_tables_count']
          : int.tryParse(json['assigned_tables_count']?.toString() ?? '0') ?? 0,
      activeOrdersCount: json['active_orders_count'] is int
          ? json['active_orders_count']
          : int.tryParse(json['active_orders_count']?.toString() ?? '0') ?? 0,
      role: rawSingleRole?.toString(),
      roles: parsedRoles,
      isAdmin: adminFlag,
      isWaiterFlag: waiterFlag,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'code': code,
      'phone': phone,
      'status': status,
      'is_restricted': isRestricted,
      'avatar': avatar,
      'assigned_tables_count': assignedTablesCount,
      'active_orders_count': activeOrdersCount,
      if (role != null) 'role': role,
      if (roles.isNotEmpty) 'roles': roles,
      if (isAdmin) 'is_admin': isAdmin,
      if (isWaiterFlag != null) 'is_waiter': isWaiterFlag,
    };
  }

  WaiterModel copyWith({
    int? id,
    String? name,
    String? email,
    String? code,
    String? phone,
    String? status,
    bool? isRestricted,
    String? avatar,
    int? assignedTablesCount,
    int? activeOrdersCount,
    String? role,
    List<String>? roles,
    bool? isAdmin,
    bool? isWaiterFlag,
  }) {
    return WaiterModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      code: code ?? this.code,
      phone: phone ?? this.phone,
      status: status ?? this.status,
      isRestricted: isRestricted ?? this.isRestricted,
      avatar: avatar ?? this.avatar,
      assignedTablesCount: assignedTablesCount ?? this.assignedTablesCount,
      activeOrdersCount: activeOrdersCount ?? this.activeOrdersCount,
      role: role ?? this.role,
      roles: roles ?? this.roles,
      isAdmin: isAdmin ?? this.isAdmin,
      isWaiterFlag: isWaiterFlag ?? this.isWaiterFlag,
    );
  }
}
