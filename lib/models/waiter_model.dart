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
  });

  factory WaiterModel.fromJson(Map<String, dynamic> json) {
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
    );
  }
}
