class ReadyToServeItem {
  final int kotId;
  final int orderId;
  final int tableId;
  final String tableCode;
  final DateTime receivedAt;

  const ReadyToServeItem({
    required this.kotId,
    required this.orderId,
    required this.tableId,
    required this.tableCode,
    required this.receivedAt,
  });

  factory ReadyToServeItem.fromJson(Map<String, dynamic> json) {
    return ReadyToServeItem(
      kotId: json['kot_id'] is int ? json['kot_id'] : int.tryParse(json['kot_id']?.toString() ?? '') ?? 0,
      orderId: json['order_id'] is int ? json['order_id'] : int.tryParse(json['order_id']?.toString() ?? '') ?? 0,
      tableId: json['table_id'] is int ? json['table_id'] : int.tryParse(json['table_id']?.toString() ?? '') ?? 0,
      tableCode: json['table_code']?.toString() ?? 'Table',
      receivedAt: DateTime.now(),
    );
  }
}

class NeedsConfirmationItem {
  final int kotId;
  final int orderId;
  final int tableId;
  final String tableCode;
  final int waitingSeconds;
  final DateTime receivedAt;

  const NeedsConfirmationItem({
    required this.kotId,
    required this.orderId,
    required this.tableId,
    required this.tableCode,
    required this.waitingSeconds,
    required this.receivedAt,
  });

  factory NeedsConfirmationItem.fromJson(Map<String, dynamic> json) {
    return NeedsConfirmationItem(
      kotId: json['kot_id'] is int ? json['kot_id'] : int.tryParse(json['kot_id']?.toString() ?? '') ?? 0,
      orderId: json['order_id'] is int ? json['order_id'] : int.tryParse(json['order_id']?.toString() ?? '') ?? 0,
      tableId: json['table_id'] is int ? json['table_id'] : int.tryParse(json['table_id']?.toString() ?? '') ?? 0,
      tableCode: json['table_code']?.toString() ?? 'Table',
      waitingSeconds: json['waiting_seconds'] is int ? json['waiting_seconds'] : int.tryParse(json['waiting_seconds']?.toString() ?? '') ?? 0,
      receivedAt: DateTime.now(),
    );
  }
}

class NotificationSummaryModel {
  final int callWaiterCount;
  final int requestBillCount;
  final int needsConfirmationCount;
  final int readyToServeCount;
  final List<ReadyToServeItem> readyToServe;
  final List<NeedsConfirmationItem> needsConfirmation;
  final List<dynamic> requests;
  final DateTime serverTime;

  NotificationSummaryModel({
    this.callWaiterCount = 0,
    this.requestBillCount = 0,
    this.needsConfirmationCount = 0,
    this.readyToServeCount = 0,
    this.readyToServe = const [],
    this.needsConfirmation = const [],
    this.requests = const [],
    DateTime? serverTime,
  }) : serverTime = serverTime ?? DateTime.now();

  int get totalCount => callWaiterCount + requestBillCount + needsConfirmationCount + readyToServeCount;

  factory NotificationSummaryModel.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] is Map ? json['counts'] as Map : {};
    final cw = counts['call_waiter'] is int
        ? counts['call_waiter'] as int
        : int.tryParse(counts['call_waiter']?.toString() ?? '') ?? 0;
    final rb = counts['request_bill'] is int
        ? counts['request_bill'] as int
        : int.tryParse(counts['request_bill']?.toString() ?? '') ?? 0;
    final nc = counts['needs_confirmation'] is int
        ? counts['needs_confirmation'] as int
        : int.tryParse(counts['needs_confirmation']?.toString() ?? '') ?? 0;
    final rts = counts['ready_to_serve'] is int
        ? counts['ready_to_serve'] as int
        : int.tryParse(counts['ready_to_serve']?.toString() ?? '') ?? 0;

    final rtsList = <ReadyToServeItem>[];
    if (json['ready_to_serve'] is List) {
      for (final it in json['ready_to_serve']) {
        if (it is Map<String, dynamic>) {
          rtsList.add(ReadyToServeItem.fromJson(it));
        }
      }
    }

    final ncList = <NeedsConfirmationItem>[];
    if (json['needs_confirmation'] is List) {
      for (final it in json['needs_confirmation']) {
        if (it is Map<String, dynamic>) {
          ncList.add(NeedsConfirmationItem.fromJson(it));
        }
      }
    }

    final reqList = json['requests'] is List ? json['requests'] as List : [];

    DateTime sTime = DateTime.now();
    if (json['server_time'] != null) {
      sTime = DateTime.tryParse(json['server_time'].toString()) ?? DateTime.now();
    }

    return NotificationSummaryModel(
      callWaiterCount: cw,
      requestBillCount: rb,
      needsConfirmationCount: nc > 0 ? nc : ncList.length,
      readyToServeCount: rts > 0 ? rts : rtsList.length,
      readyToServe: rtsList,
      needsConfirmation: ncList,
      requests: reqList,
      serverTime: sTime,
    );
  }
}
