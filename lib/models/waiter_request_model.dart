class WaiterRequestModel {
  final int id;
  final int tableId;
  final String tableNumber;
  final String area;
  final String status; // 'pending', 'attended', 'completed'
  final String? note;
  final String type; // 'call', 'bill', 'water', 'cutlery', 'service'
  final DateTime createdAt;
  final DateTime? attendedAt;
  final DateTime? completedAt;
  final int? waiterId;
  final String? waiterName;

  const WaiterRequestModel({
    required this.id,
    required this.tableId,
    required this.tableNumber,
    this.area = 'Main Dining',
    this.status = 'pending',
    this.note,
    this.type = 'call',
    required this.createdAt,
    this.attendedAt,
    this.completedAt,
    this.waiterId,
    this.waiterName,
  });

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isAttended => status.toLowerCase() == 'attended';
  bool get isCompleted => status.toLowerCase() == 'completed';

  String get typeLabel {
    switch (type.toLowerCase()) {
      case 'water':
        return 'Water Refill';
      case 'bill':
        return 'Bill & Payment';
      case 'cutlery':
        return 'Cutlery & Napkins';
      case 'clean':
        return 'Table Cleaning';
      case 'urgent':
        return 'Manager Assistance';
      case 'service':
      case 'call':
      default:
        return 'Table Assistance';
    }
  }

  Duration get elapsedTime => DateTime.now().difference(createdAt);

  String get timeAgoDisplay {
    final diff = elapsedTime;
    if (diff.inSeconds < 45) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    }
    return '${diff.inDays}d ago';
  }

  factory WaiterRequestModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) {
      if (val == null) return DateTime.now();
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString()) ?? DateTime.now();
    }

    DateTime? parseNullableDate(dynamic val) {
      if (val == null) return null;
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString());
    }

    final tableJson = json['table'];
    String tableNum = json['table_code']?.toString() ?? json['table_number']?.toString() ?? '';
    String areaName = json['area']?.toString() ?? 'Main Dining';

    if (tableJson is Map<String, dynamic>) {
      tableNum = tableJson['table_code']?.toString() ??
          tableJson['table_number']?.toString() ??
          tableNum;
      if (tableJson['area'] is Map) {
        areaName = tableJson['area']['area_name']?.toString() ??
            tableJson['area']['name']?.toString() ??
            areaName;
      } else {
        areaName = tableJson['area']?.toString() ??
            tableJson['floor']?.toString() ??
            areaName;
      }
    }

    if (tableNum.isEmpty) {
      tableNum = 'T-${json['table_id'] ?? json['id'] ?? '1'}';
    }

    final waiterJson = json['waiter'];
    String? wName = json['waiter_name']?.toString();
    if (waiterJson is Map<String, dynamic>) {
      wName = waiterJson['name']?.toString() ?? wName;
    }

    return WaiterRequestModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      tableId: json['table_id'] is int
          ? json['table_id']
          : int.tryParse(json['table_id'].toString()) ?? 0,
      tableNumber: tableNum,
      area: areaName,
      status: json['status']?.toString().toLowerCase() ?? 'pending',
      note: json['note']?.toString() ?? json['reason']?.toString(),
      type: json['type']?.toString().toLowerCase() ?? 'call',
      createdAt: parseDate(json['created_at']),
      attendedAt: parseNullableDate(json['attended_at']),
      completedAt: parseNullableDate(json['completed_at']),
      waiterId: json['waiter_id'] is int
          ? json['waiter_id']
          : int.tryParse(json['waiter_id']?.toString() ?? ''),
      waiterName: wName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'table_id': tableId,
      'table_number': tableNumber,
      'area': area,
      'status': status,
      'note': note,
      'type': type,
      'created_at': createdAt.toIso8601String(),
      'attended_at': attendedAt?.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
      'waiter_id': waiterId,
      'waiter_name': waiterName,
    };
  }

  WaiterRequestModel copyWith({
    int? id,
    int? tableId,
    String? tableNumber,
    String? area,
    String? status,
    String? note,
    String? type,
    DateTime? createdAt,
    DateTime? attendedAt,
    DateTime? completedAt,
    int? waiterId,
    String? waiterName,
  }) {
    return WaiterRequestModel(
      id: id ?? this.id,
      tableId: tableId ?? this.tableId,
      tableNumber: tableNumber ?? this.tableNumber,
      area: area ?? this.area,
      status: status ?? this.status,
      note: note ?? this.note,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      attendedAt: attendedAt ?? this.attendedAt,
      completedAt: completedAt ?? this.completedAt,
      waiterId: waiterId ?? this.waiterId,
      waiterName: waiterName ?? this.waiterName,
    );
  }
}
