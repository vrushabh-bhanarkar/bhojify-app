import '../core/utils/date_time_utils.dart';

class PendingConfirmationItem {
  final int id;
  final String name;
  final int quantity;
  final double price;
  final String? notes;
  final String? variation;
  final List<String> modifiers;

  const PendingConfirmationItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    this.notes,
    this.variation,
    this.modifiers = const [],
  });

  double get subtotal => price * quantity;

  factory PendingConfirmationItem.fromJson(Map<String, dynamic> json) {
    String itemName = json['name']?.toString() ?? json['item_name']?.toString() ?? '';
    if (itemName.isEmpty && json['menu_item'] is Map) {
      itemName = json['menu_item']['item_name']?.toString() ??
          json['menu_item']['name']?.toString() ??
          '';
    }
    if (itemName.isEmpty) itemName = 'Item';

    List<String> mods = [];
    if (json['modifiers'] is List) {
      mods = (json['modifiers'] as List).map((m) {
        if (m is Map) return m['name']?.toString() ?? '';
        return m.toString();
      }).where((s) => s.isNotEmpty).toList();
    }

    String? varName = json['variation']?.toString() ??
        json['variant']?.toString() ??
        json['variant_name']?.toString();
    if (json['variation'] is Map) {
      varName = json['variation']['name']?.toString() ??
          json['variation']['variant_name']?.toString();
    }

    final rawPrice = json['price'] ?? json['unit_price'];
    final rawAmount = json['amount'];
    final qty = json['quantity'] is int
        ? json['quantity'] as int
        : int.tryParse(json['quantity']?.toString() ?? '') ?? 1;

    double resolvedPrice = 0.0;
    if (rawPrice is num) {
      resolvedPrice = rawPrice.toDouble();
    } else if (rawPrice != null) {
      resolvedPrice = double.tryParse(rawPrice.toString()) ?? 0.0;
    } else if (rawAmount != null) {
      final amt = rawAmount is num
          ? rawAmount.toDouble()
          : double.tryParse(rawAmount.toString()) ?? 0.0;
      resolvedPrice = qty > 1 ? (amt / qty) : amt;
    }

    final rawNote = (json['notes'] ?? json['note'])?.toString().trim();

    return PendingConfirmationItem(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: itemName,
      quantity: qty,
      price: resolvedPrice,
      notes: (rawNote != null && rawNote.isNotEmpty) ? rawNote : null,
      variation: varName,
      modifiers: mods,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'price': price,
      'notes': notes,
      if (variation != null) 'variation': variation,
      'modifiers': modifiers,
    };
  }
}

class PendingConfirmationModel {
  final int id;
  final int orderId;
  final String orderNumber;
  final int tableId;
  final String tableNumber;
  final int kotId;
  final String kotNumber;
  final String status; // 'pending_confirmation', 'waiting_for_confirmation', 'in_kitchen', 'cancelled'
  final String? guestNotes;
  final int guestCount;
  final double total;
  final List<PendingConfirmationItem> items;
  final DateTime createdAt;
  final int waitingSeconds;
  final String? placedVia;
  final String? areaName;
  final String? customerName;

  const PendingConfirmationModel({
    required this.id,
    this.orderId = 0,
    this.orderNumber = '#New Order',
    this.tableId = 0,
    this.tableNumber = 'Table',
    required this.kotId,
    this.kotNumber = 'KOT-1',
    this.status = 'waiting_for_confirmation',
    this.guestNotes,
    this.guestCount = 1,
    this.total = 0.0,
    required this.items,
    required this.createdAt,
    this.waitingSeconds = 0,
    this.placedVia,
    this.areaName,
    this.customerName,
  });

  bool get isWaitingConfirmation {
    final s = status.toLowerCase().trim();
    return s == 'waiting_for_confirmation' ||
        s == 'waiting confirmation' ||
        s == 'pending_confirmation' ||
        s == 'pending confirmation' ||
        s == 'pending' ||
        s == 'new_order';
  }

  factory PendingConfirmationModel.fromJson(Map<String, dynamic> json) {
    final orderMap = json['order'] is Map ? Map<String, dynamic>.from(json['order'] as Map) : null;
    final tableMap = json['table'] is Map
        ? Map<String, dynamic>.from(json['table'] as Map)
        : (orderMap != null && orderMap['table'] is Map
            ? Map<String, dynamic>.from(orderMap['table'] as Map)
            : null);
    final kotMap = json['kot'] is Map ? Map<String, dynamic>.from(json['kot'] as Map) : null;

    final rawItems = json['items'] ??
        json['order_items'] ??
        json['kot_items'] ??
        orderMap?['items'] ??
        orderMap?['order_items'] ??
        [];
    List<PendingConfirmationItem> itemsList = [];
    if (rawItems is List) {
      itemsList = rawItems
          .whereType<Map>()
          .map((e) => PendingConfirmationItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    double parseNum(dynamic v) {
      if (v is num) return v.toDouble();
      if (v != null) return double.tryParse(v.toString()) ?? 0.0;
      return 0.0;
    }

    double calcTotal = parseNum(
      json['total'] ?? json['total_amount'] ?? orderMap?['total_amount'] ?? orderMap?['total'],
    );
    if (calcTotal <= 0.0) {
      final roundTotal = parseNum(json['round_total']);
      final orderTotal = parseNum(json['order_total']);
      calcTotal = roundTotal > 0 ? roundTotal : orderTotal;
    }
    if (calcTotal <= 0.0 && itemsList.isNotEmpty) {
      calcTotal = itemsList.fold(0.0, (sum, i) => sum + i.subtotal);
    }

    final rawDate = json['created_at'] ??
        kotMap?['created_at'] ??
        orderMap?['created_at'] ??
        json['date_time'] ??
        orderMap?['date_time'];
    final DateTime parsedDate = parseServerDateTime(rawDate);

    int parseInt(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;

    final idVal = parseInt(json['id'] ?? kotMap?['id']);
    final orderIdVal = parseInt(json['order_id'] ?? orderMap?['id']);
    final tableIdVal = parseInt(json['table_id'] ?? tableMap?['id'] ?? orderMap?['table_id']);
    final kotIdVal = parseInt(json['kot_id'] ?? kotMap?['id'] ?? json['id']);
    final placedViaVal = json['placed_via']?.toString().trim();
    final areaNameVal = json['area_name']?.toString().trim();
    final customerNameVal = json['customer_name']?.toString().trim();

    String? rawTableNum = json['table_number']?.toString().trim() ??
        json['table_code']?.toString().trim() ??
        tableMap?['table_code']?.toString().trim() ??
        tableMap?['table_number']?.toString().trim() ??
        orderMap?['table_number']?.toString().trim();
    if (rawTableNum != null && (rawTableNum.isEmpty || rawTableNum == 'null')) {
      rawTableNum = null;
    }

    final String tableNumVal;
    if (rawTableNum != null) {
      tableNumVal = rawTableNum;
    } else if (customerNameVal != null && customerNameVal.isNotEmpty) {
      final via = (placedViaVal != null && placedViaVal.isNotEmpty)
          ? '${placedViaVal.toUpperCase()} • '
          : '';
      tableNumVal = '$via$customerNameVal';
    } else if (placedViaVal != null && placedViaVal.isNotEmpty) {
      tableNumVal = '${placedViaVal.toUpperCase()} Order';
    } else {
      tableNumVal = 'Table';
    }

    final orderNumVal = json['order_number']?.toString() ??
        orderMap?['order_number']?.toString() ??
        '#ORD-${orderIdVal > 0 ? orderIdVal : idVal}';

    final rawKotNum = (json['kot_number'] ?? kotMap?['kot_number'])?.toString().trim();
    final String kotNumVal;
    if (rawKotNum != null && rawKotNum.isNotEmpty && rawKotNum != 'null') {
      kotNumVal = RegExp(r'^\d+$').hasMatch(rawKotNum) ? 'KOT-$rawKotNum' : rawKotNum;
    } else {
      kotNumVal = 'KOT-${kotIdVal > 0 ? kotIdVal : idVal}';
    }

    return PendingConfirmationModel(
      id: idVal,
      orderId: orderIdVal,
      orderNumber: orderNumVal,
      tableId: tableIdVal,
      tableNumber: tableNumVal,
      kotId: kotIdVal,
      kotNumber: kotNumVal,
      status: json['status']?.toString() ?? kotMap?['status']?.toString() ?? 'waiting_for_confirmation',
      guestNotes: json['guest_notes']?.toString() ??
          json['notes']?.toString() ??
          json['special_instructions']?.toString() ??
          orderMap?['notes']?.toString(),
      guestCount: parseInt(json['guest_count'] ?? json['number_of_pax'] ?? orderMap?['number_of_pax'] ?? orderMap?['guest_count'] ?? 1).clamp(1, 99),
      total: calcTotal,
      items: itemsList,
      createdAt: parsedDate,
      waitingSeconds: parseInt(json['waiting_seconds']),
      placedVia: (placedViaVal != null && placedViaVal.isNotEmpty) ? placedViaVal : null,
      areaName: (areaNameVal != null && areaNameVal.isNotEmpty) ? areaNameVal : null,
      customerName: (customerNameVal != null && customerNameVal.isNotEmpty) ? customerNameVal : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'order_id': orderId,
      'order_number': orderNumber,
      'table_id': tableId,
      'table_number': tableNumber,
      'kot_id': kotId,
      'kot_number': kotNumber,
      'status': status,
      'guest_notes': guestNotes,
      'guest_count': guestCount,
      'total': total,
      'items': items.map((e) => e.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}
