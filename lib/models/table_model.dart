class DiningTableModel {
  final int id;
  final String tableNumber;
  final String tableCode;
  final int? areaId;
  final String area;
  final int capacity;
  final String status; // 'available', 'running', 'reserved', 'inactive', 'vacant'
  final String availableStatus; // 'available', 'running', 'reserved'
  final int? waiterId;
  final String? waiterName;
  final int? backupWaiterId;
  final String? backupWaiterName;
  final int? activeOrderId;
  final int? activeWaiterRequestId;
  final int guestCount;
  final int occupiedPaxTotal;
  final int seatsLeft;
  final bool isLocked;
  final bool isLockedByMe;
  final String? lockedBy;
  final int? lockedByUserId;
  final String? lockedAt;
  final bool hasActiveWaiterRequest;
  final int activeWaiterRequestsCount;
  final int billRequestsCount;
  final int pendingConfirmationsCount;
  final int readyRoundsCount;
  final bool isReservationActive;
  final List<dynamic> runningOrders;
  final int runningOrdersCount;
  final Map<String, dynamic>? activeOrder;

  const DiningTableModel({
    required this.id,
    required this.tableNumber,
    String? tableCode,
    this.areaId,
    this.area = 'Main Dining',
    this.capacity = 4,
    this.status = 'available',
    String? availableStatus,
    this.waiterId,
    this.waiterName,
    this.backupWaiterId,
    this.backupWaiterName,
    this.activeOrderId,
    this.activeWaiterRequestId,
    this.guestCount = 0,
    this.occupiedPaxTotal = 0,
    this.seatsLeft = 4,
    this.isLocked = false,
    this.isLockedByMe = false,
    this.lockedBy,
    this.lockedByUserId,
    this.lockedAt,
    this.hasActiveWaiterRequest = false,
    this.activeWaiterRequestsCount = 0,
    this.billRequestsCount = 0,
    this.pendingConfirmationsCount = 0,
    this.readyRoundsCount = 0,
    this.isReservationActive = false,
    this.runningOrders = const [],
    this.runningOrdersCount = 0,
    this.activeOrder,
  })  : tableCode = tableCode ?? tableNumber,
        availableStatus = availableStatus ?? status;

  bool get isVacant =>
      availableStatus == 'available' ||
      status == 'vacant' ||
      status == 'available';

  bool get isRunning =>
      availableStatus == 'running' ||
      status == 'running' ||
      activeOrderId != null ||
      runningOrders.isNotEmpty ||
      runningOrdersCount > 0;

  bool get isOccupied =>
      availableStatus == 'running' ||
      status == 'running' ||
      status == 'occupied' ||
      activeOrderId != null ||
      runningOrders.isNotEmpty ||
      runningOrdersCount > 0;

  bool get isCalling =>
      hasActiveWaiterRequest ||
      activeWaiterRequestsCount > 0 ||
      status == 'calling' ||
      activeWaiterRequestId != null;

  bool get isReserved =>
      availableStatus == 'reserved' ||
      status == 'reserved' ||
      isReservationActive;

  bool isAssignedTo(int? wid) => wid != null && (waiterId == wid || backupWaiterId == wid);

  bool get hasNewOrder =>
      pendingConfirmationsCount > 0 ||
      runningOrders.any((o) =>
          o is Map &&
          ['waiting_for_confirmation', 'waiting confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered']
              .contains((o['order_status'] ?? o['status'])?.toString().toLowerCase())) ||
      (activeOrder != null &&
          ['waiting_for_confirmation', 'waiting confirmation', 'new_order', 'placed', 'pending', 'submitted', 'ordered']
              .contains((activeOrder!['order_status'] ?? activeOrder!['status'])?.toString().toLowerCase()));

  bool get hasReadyFood =>
      readyRoundsCount > 0 ||
      runningOrders.any((o) =>
          o is Map &&
          ['ready', 'food_ready', 'food ready', 'ready_to_serve', 'ready to serve']
              .contains((o['order_status'] ?? o['status'])?.toString().toLowerCase())) ||
      (activeOrder != null &&
          ['ready', 'food_ready', 'food ready', 'ready_to_serve', 'ready to serve']
              .contains((activeOrder!['order_status'] ?? activeOrder!['status'])?.toString().toLowerCase()));

  bool get hasBillRequested =>
      billRequestsCount > 0 ||
      runningOrders.any((o) =>
          o is Map &&
          ['billed', 'payment_due', 'bill_requested']
              .contains((o['order_status'] ?? o['status'])?.toString().toLowerCase())) ||
      (activeOrder != null &&
          ['billed', 'payment_due', 'bill_requested']
              .contains((activeOrder!['order_status'] ?? activeOrder!['status'])?.toString().toLowerCase()));

  factory DiningTableModel.fromJson(Map<String, dynamic> json) {
    // Extract lock info
    bool locked = false;
    bool lockedByMe = json['is_locked_by_me'] == true;
    String? lockedUser;
    int? lockedUid;
    String? lockedAtTime = json['locked_at']?.toString();

    if (json['is_locked'] == true || json['locked'] == true) {
      locked = true;
    }
    if (json['locked_by'] != null) {
      if (json['locked_by'] is Map) {
        locked = true;
        lockedUser = json['locked_by']['name']?.toString();
        lockedUid = json['locked_by']['id'] is int
            ? json['locked_by']['id']
            : int.tryParse(json['locked_by']['id'].toString());
      } else if (json['locked_by'].toString().isNotEmpty &&
          json['locked_by'].toString() != 'null') {
        locked = true;
        lockedUser = json['locked_by'].toString();
        lockedUid = int.tryParse(json['locked_by'].toString());
      }
    }
    if (json['session'] != null && json['session'] is Map) {
      final s = json['session'];
      locked = true;
      lockedUser = s['locked_by_name']?.toString() ?? s['user_name']?.toString();
      lockedUid = s['locked_by_user_id'] is int
          ? s['locked_by_user_id']
          : int.tryParse(s['locked_by_user_id']?.toString() ?? '');
      lockedAtTime ??= s['locked_at']?.toString();
    }
    if (json['session_lock'] != null && json['session_lock'] is Map) {
      locked = true;
      lockedUser = json['session_lock']['user_name']?.toString() ??
          json['session_lock']['waiter_name']?.toString();
      lockedUid = json['session_lock']['user_id'] is int
          ? json['session_lock']['user_id']
          : int.tryParse(json['session_lock']['user_id']?.toString() ?? '');
    }

    // Extract running orders
    List<dynamic> running = [];
    if (json['running_orders'] is List) {
      running = json['running_orders'];
    } else if (json['unpaid_orders'] is List) {
      running = json['unpaid_orders'];
    } else if (json['orders'] is List) {
      running = json['orders'];
    }

    final int runningCount = json['running_orders_count'] is int
        ? json['running_orders_count']
        : int.tryParse(json['running_orders_count']?.toString() ?? '') ?? running.length;

    int? orderId = json['active_order_id'] is int
        ? json['active_order_id']
        : int.tryParse(json['active_order_id']?.toString() ?? '');

    Map<String, dynamic>? activeOrderMap;
    if (json['active_order'] is Map<String, dynamic>) {
      activeOrderMap = json['active_order'] as Map<String, dynamic>;
      orderId ??= activeOrderMap['id'] is int
          ? activeOrderMap['id']
          : int.tryParse(activeOrderMap['id']?.toString() ?? '');
    } else if (orderId == null && running.isNotEmpty && running.first is Map) {
      orderId = running.first['id'] is int
          ? running.first['id']
          : int.tryParse(running.first['id']?.toString() ?? '');
    }

    // Extract guests / pax
    int guests = json['guest_count'] is int
        ? json['guest_count']
        : int.tryParse(json['guest_count']?.toString() ??
                json['guests']?.toString() ??
                json['occupied_pax_total']?.toString() ??
                '0') ??
            0;

    int occPax = json['occupied_pax_total'] is int
        ? json['occupied_pax_total']
        : int.tryParse(json['occupied_pax_total']?.toString() ?? '') ?? guests;

    int cap = json['capacity'] is int
        ? json['capacity']
        : int.tryParse(json['capacity']?.toString() ??
                json['seating_capacity']?.toString() ??
                '4') ??
            4;

    int sLeft = json['seats_left'] is int
        ? json['seats_left']
        : int.tryParse(json['seats_left']?.toString() ?? '') ?? (cap - occPax).clamp(0, cap);

    // Extract table code / number
    final rawCode = json['table_code']?.toString().trim() ??
        json['table_number']?.toString().trim() ??
        json['number']?.toString().trim() ??
        json['name']?.toString().trim() ??
        'T-${json['id']}';

    // Status: web sends available_status = 'running', 'available', 'reserved'
    String availStatus = json['available_status']?.toString().toLowerCase().trim() ?? '';
    if (availStatus.isEmpty) {
      final st = json['status']?.toString().toLowerCase().trim() ?? 'available';
      availStatus = (st == 'active' ? (running.isNotEmpty ? 'running' : 'available') : st);
    }

    // Extract assigned waiter
    int? wId = json['waiter_id'] is int
        ? json['waiter_id']
        : int.tryParse(json['waiter_id']?.toString() ?? '');
    String? wName = json['waiter_name']?.toString();

    if (json['assigned_waiter'] is Map) {
      wId ??= json['assigned_waiter']['id'] is int
          ? json['assigned_waiter']['id']
          : int.tryParse(json['assigned_waiter']['id']?.toString() ?? '');
      wName ??= json['assigned_waiter']['name']?.toString();
    } else if (json['waiter'] is Map) {
      wId ??= json['waiter']['id'] is int
          ? json['waiter']['id']
          : int.tryParse(json['waiter']['id']?.toString() ?? '');
      wName ??= json['waiter']['name']?.toString();
    }

    final hasReq = json['has_active_waiter_request'] == true ||
        (json['active_waiter_requests_count'] != null &&
            (int.tryParse(json['active_waiter_requests_count'].toString()) ?? 0) > 0) ||
        json['active_waiter_request_id'] != null;

    final reqCount = json['active_waiter_requests_count'] is int
        ? json['active_waiter_requests_count'] as int
        : int.tryParse(json['active_waiter_requests_count']?.toString() ?? '') ?? (hasReq ? 1 : 0);

    int billRequestsCount = json['bill_requests_count'] is int
        ? json['bill_requests_count'] as int
        : json['has_pending_bill_request'] == true || json['bill_requested'] == true
            ? 1
            : int.tryParse(json['bill_requests_count']?.toString() ?? '') ?? 0;

    int pendingConfirmationsCount = json['pending_confirmation_count'] is int
        ? json['pending_confirmation_count'] as int
        : json['pending_confirmations_count'] is int
            ? json['pending_confirmations_count'] as int
            : int.tryParse(json['pending_confirmation_count']?.toString() ??
                json['pending_confirmations_count']?.toString() ??
                '') ?? 0;

    int readyRoundsCount = json['ready_to_serve_count'] is int
        ? json['ready_to_serve_count'] as int
        : json['ready_rounds_count'] is int
            ? json['ready_rounds_count'] as int
            : int.tryParse(json['ready_to_serve_count']?.toString() ??
                json['ready_rounds_count']?.toString() ??
                '') ?? 0;

    for (final ro in running) {
      if (ro is Map) {
        final st = ro['status']?.toString().toLowerCase() ?? '';
        final ost = ro['order_status']?.toString().toLowerCase() ?? '';
        if (st == 'waiting_for_confirmation' || ost == 'waiting_for_confirmation' || st == 'new_order') {
          pendingConfirmationsCount++;
        }
        if (st == 'ready' || st == 'food_ready' || ost == 'food_ready' || st == 'ready_to_serve') {
          readyRoundsCount++;
        }
        if (st == 'billed' || st == 'payment_due' || st == 'bill_requested') {
          billRequestsCount++;
        }
      }
    }

    return DiningTableModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      tableNumber: rawCode,
      tableCode: rawCode,
      areaId: json['area_id'] is int ? json['area_id'] : int.tryParse(json['area_id']?.toString() ?? ''),
      area: (json['area_name']?.toString() ?? json['area']?.toString() ?? 'Main Dining').trim(),
      capacity: cap,
      status: availStatus,
      availableStatus: availStatus,
      waiterId: wId,
      waiterName: wName,
      backupWaiterId: json['backup_waiter_id'] is int
          ? json['backup_waiter_id']
          : int.tryParse(json['backup_waiter_id']?.toString() ?? ''),
      backupWaiterName: json['backup_waiter_name']?.toString() ??
          (json['backup_waiter'] is Map ? json['backup_waiter']['name']?.toString() : null),
      activeOrderId: orderId,
      activeWaiterRequestId: json['active_waiter_request_id'] is int
          ? json['active_waiter_request_id']
          : int.tryParse(json['active_waiter_request_id']?.toString() ?? ''),
      guestCount: guests,
      occupiedPaxTotal: occPax,
      seatsLeft: sLeft,
      isLocked: locked,
      isLockedByMe: lockedByMe,
      lockedBy: lockedUser,
      lockedByUserId: lockedUid,
      lockedAt: lockedAtTime,
      hasActiveWaiterRequest: hasReq,
      activeWaiterRequestsCount: reqCount,
      billRequestsCount: billRequestsCount,
      pendingConfirmationsCount: pendingConfirmationsCount,
      readyRoundsCount: readyRoundsCount,
      isReservationActive: json['is_reservation_active'] == true,
      runningOrders: running,
      runningOrdersCount: runningCount,
      activeOrder: activeOrderMap,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'table_number': tableNumber,
      'table_code': tableCode,
      'area_id': areaId,
      'area': area,
      'capacity': capacity,
      'status': status,
      'available_status': availableStatus,
      'waiter_id': waiterId,
      'waiter_name': waiterName,
      'backup_waiter_id': backupWaiterId,
      'backup_waiter_name': backupWaiterName,
      'active_order_id': activeOrderId,
      'active_waiter_request_id': activeWaiterRequestId,
      'guest_count': guestCount,
      'occupied_pax_total': occupiedPaxTotal,
      'seats_left': seatsLeft,
      'is_locked': isLocked,
      'is_locked_by_me': isLockedByMe,
      'locked_by': lockedBy,
      'locked_by_user_id': lockedByUserId,
      'locked_at': lockedAt,
      'has_active_waiter_request': hasActiveWaiterRequest,
      'active_waiter_requests_count': activeWaiterRequestsCount,
      'bill_requests_count': billRequestsCount,
      'pending_confirmations_count': pendingConfirmationsCount,
      'ready_rounds_count': readyRoundsCount,
      'is_reservation_active': isReservationActive,
      'running_orders': runningOrders,
      'running_orders_count': runningOrdersCount,
      'active_order': activeOrder,
    };
  }

  DiningTableModel copyWith({
    int? id,
    String? tableNumber,
    String? tableCode,
    int? areaId,
    String? area,
    int? capacity,
    String? status,
    String? availableStatus,
    int? waiterId,
    String? waiterName,
    int? backupWaiterId,
    String? backupWaiterName,
    int? activeOrderId,
    int? activeWaiterRequestId,
    int? guestCount,
    int? occupiedPaxTotal,
    int? seatsLeft,
    bool? isLocked,
    bool? isLockedByMe,
    String? lockedBy,
    int? lockedByUserId,
    String? lockedAt,
    bool? hasActiveWaiterRequest,
    int? activeWaiterRequestsCount,
    int? billRequestsCount,
    int? pendingConfirmationsCount,
    int? readyRoundsCount,
    bool? isReservationActive,
    List<dynamic>? runningOrders,
    int? runningOrdersCount,
    Map<String, dynamic>? activeOrder,
  }) {
    return DiningTableModel(
      id: id ?? this.id,
      tableNumber: tableNumber ?? this.tableNumber,
      tableCode: tableCode ?? this.tableCode,
      areaId: areaId ?? this.areaId,
      area: area ?? this.area,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      availableStatus: availableStatus ?? this.availableStatus,
      waiterId: waiterId ?? this.waiterId,
      waiterName: waiterName ?? this.waiterName,
      backupWaiterId: backupWaiterId ?? this.backupWaiterId,
      backupWaiterName: backupWaiterName ?? this.backupWaiterName,
      activeOrderId: activeOrderId ?? this.activeOrderId,
      activeWaiterRequestId: activeWaiterRequestId ?? this.activeWaiterRequestId,
      guestCount: guestCount ?? this.guestCount,
      occupiedPaxTotal: occupiedPaxTotal ?? this.occupiedPaxTotal,
      seatsLeft: seatsLeft ?? this.seatsLeft,
      isLocked: isLocked ?? this.isLocked,
      isLockedByMe: isLockedByMe ?? this.isLockedByMe,
      lockedBy: lockedBy ?? this.lockedBy,
      lockedByUserId: lockedByUserId ?? this.lockedByUserId,
      lockedAt: lockedAt ?? this.lockedAt,
      hasActiveWaiterRequest: hasActiveWaiterRequest ?? this.hasActiveWaiterRequest,
      activeWaiterRequestsCount: activeWaiterRequestsCount ?? this.activeWaiterRequestsCount,
      billRequestsCount: billRequestsCount ?? this.billRequestsCount,
      pendingConfirmationsCount: pendingConfirmationsCount ?? this.pendingConfirmationsCount,
      readyRoundsCount: readyRoundsCount ?? this.readyRoundsCount,
      isReservationActive: isReservationActive ?? this.isReservationActive,
      runningOrders: runningOrders ?? this.runningOrders,
      runningOrdersCount: runningOrdersCount ?? this.runningOrdersCount,
      activeOrder: activeOrder ?? this.activeOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiningTableModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
