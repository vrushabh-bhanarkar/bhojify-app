import '../core/utils/date_time_utils.dart';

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

  NotificationSummaryModel copyWith({
    int? callWaiterCount,
    int? requestBillCount,
    int? needsConfirmationCount,
    int? readyToServeCount,
    List<ReadyToServeItem>? readyToServe,
    List<NeedsConfirmationItem>? needsConfirmation,
    List<dynamic>? requests,
    DateTime? serverTime,
  }) {
    return NotificationSummaryModel(
      callWaiterCount: callWaiterCount ?? this.callWaiterCount,
      requestBillCount: requestBillCount ?? this.requestBillCount,
      needsConfirmationCount: needsConfirmationCount ?? this.needsConfirmationCount,
      readyToServeCount: readyToServeCount ?? this.readyToServeCount,
      readyToServe: readyToServe ?? this.readyToServe,
      needsConfirmation: needsConfirmation ?? this.needsConfirmation,
      requests: requests ?? this.requests,
      serverTime: serverTime ?? this.serverTime,
    );
  }

  factory NotificationSummaryModel.fromJson(Map<String, dynamic> rawJson) {
    final json = (rawJson['data'] is Map)
        ? Map<String, dynamic>.from(rawJson['data'] as Map)
        : rawJson;

    final counts = json['counts'] is Map
        ? json['counts'] as Map
        : (json['summary'] is Map ? json['summary'] as Map : {});
    final cw = counts['call_waiter'] is int
        ? counts['call_waiter'] as int
        : int.tryParse(counts['call_waiter']?.toString() ?? '') ??
            int.tryParse(counts['call_waiter_count']?.toString() ?? '') ??
            int.tryParse(counts['waiter_calls']?.toString() ?? '') ??
            int.tryParse(counts['calls']?.toString() ?? '') ??
            0;
    final rb = counts['request_bill'] is int
        ? counts['request_bill'] as int
        : int.tryParse(counts['request_bill']?.toString() ?? '') ??
            int.tryParse(counts['request_bill_count']?.toString() ?? '') ??
            int.tryParse(counts['bill_requests']?.toString() ?? '') ??
            int.tryParse(counts['bills']?.toString() ?? '') ??
            0;
    final nc = counts['needs_confirmation'] is int
        ? counts['needs_confirmation'] as int
        : int.tryParse(counts['needs_confirmation']?.toString() ?? '') ??
            int.tryParse(counts['needs_confirmation_count']?.toString() ?? '') ??
            int.tryParse(counts['pending_confirmations']?.toString() ?? '') ??
            int.tryParse(counts['unconfirmed_orders']?.toString() ?? '') ??
            0;
    final rts = counts['ready_to_serve'] is int
        ? counts['ready_to_serve'] as int
        : int.tryParse(counts['ready_to_serve']?.toString() ?? '') ??
            int.tryParse(counts['ready_to_serve_count']?.toString() ?? '') ??
            int.tryParse(counts['ready_food']?.toString() ?? '') ??
            int.tryParse(counts['food_ready']?.toString() ?? '') ??
            0;

    final rtsList = <ReadyToServeItem>[];
    final rawRts = json['ready_to_serve'] ?? json['ready_food'] ?? json['food_ready'] ?? json['ready_to_serve_items'];
    if (rawRts is List) {
      for (final it in rawRts) {
        if (it is Map) {
          rtsList.add(ReadyToServeItem.fromJson(Map<String, dynamic>.from(it)));
        }
      }
    }

    final ncList = <NeedsConfirmationItem>[];
    final rawNc = json['needs_confirmation'] ?? json['pending_confirmations'] ?? json['unconfirmed_orders'] ?? json['pending_orders'];
    if (rawNc is List) {
      for (final it in rawNc) {
        if (it is Map) {
          ncList.add(NeedsConfirmationItem.fromJson(Map<String, dynamic>.from(it)));
        }
      }
    }

    final reqList = json['requests'] is List
        ? json['requests'] as List
        : (json['waiter_requests'] is List ? json['waiter_requests'] as List : []);

    final DateTime sTime = parseServerDateTime(json['server_time']);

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
