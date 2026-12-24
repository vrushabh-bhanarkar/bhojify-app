import '../core/utils/date_time_utils.dart';

class OrderItemModel {
  final int id;
  final String name;
  final int quantity;
  final double price;
  final String? notes;
  final String? variation;
  final List<String> modifiers;

  const OrderItemModel({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    this.notes,
    this.variation,
    this.modifiers = const [],
  });

  double get subtotal => price * quantity;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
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

    return OrderItemModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: itemName,
      quantity: json['quantity'] is int
          ? json['quantity']
          : int.tryParse(json['quantity'].toString()) ?? 1,
      price: json['price'] is num
          ? (json['price'] as num).toDouble()
          : double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      notes: json['notes']?.toString() ?? json['note']?.toString(),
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
      if (modifiers.isNotEmpty) 'modifiers': modifiers,
    };
  }
}

class OrderModel {
  final int id;
  final String uuid;
  final String orderNumber;
  final int tableId;
  final String tableNumber;
  final int? waiterId;
  final String? waiterName;
  final String waiterResponse; // 'pending', 'accepted', 'declined'
  final DateTime? waiterResponseAt;
  final String orderStatus; // 'pending', 'accepted', 'preparing', 'ready_to_serve', 'served', 'completed', 'cancelled'
  final String? paymentStatus; // 'unpaid', 'pending', 'paid', 'completed'
  final double totalAmount;
  final int guestCount;
  final String? notes;
  final List<OrderItemModel> items;
  final int? itemsCountOverride;
  final String? statusLabel;
  final String? viewUrl;
  final String? posDetailUrl;
  final DateTime createdAt;

  const OrderModel({
    required this.id,
    required this.uuid,
    required this.orderNumber,
    required this.tableId,
    required this.tableNumber,
    this.waiterId,
    this.waiterName,
    this.waiterResponse = 'pending',
    this.waiterResponseAt,
    this.orderStatus = 'pending',
    this.paymentStatus,
    this.totalAmount = 0.0,
    this.guestCount = 1,
    this.notes,
    this.items = const [],
    this.itemsCountOverride,
    this.statusLabel,
    this.viewUrl,
    this.posDetailUrl,
    required this.createdAt,
  });

  int get itemsCount => items.isNotEmpty ? items.length : (itemsCountOverride ?? 0);

  bool get isPendingAcceptance => waiterResponse.toLowerCase() == 'pending';
  bool get isAccepted => waiterResponse.toLowerCase() == 'accepted';
  bool get isDeclined => waiterResponse.toLowerCase() == 'declined';
  bool get isReadyToServe =>
      orderStatus.toLowerCase() == 'ready_to_serve' ||
      orderStatus.toLowerCase() == 'ready' ||
      orderStatus.toLowerCase() == 'food_ready' ||
      orderStatus.toLowerCase() == 'food ready';
  bool get isWaitingConfirmation =>
      orderStatus.toLowerCase() == 'waiting_for_confirmation' ||
      orderStatus.toLowerCase() == 'waiting confirmation' ||
      orderStatus.toLowerCase() == 'pending_confirmation' ||
      orderStatus.toLowerCase() == 'pending confirmation' ||
      orderStatus.toLowerCase() == 'new_order';
  bool get isPreparing =>
      orderStatus.toLowerCase() == 'preparing' ||
      orderStatus.toLowerCase() == 'in_kitchen' ||
      orderStatus.toLowerCase() == 'in kitchen';
  bool get isBilled =>
      orderStatus.toLowerCase() == 'billed' ||
      orderStatus.toLowerCase() == 'payment_due' ||
      orderStatus.toLowerCase() == 'bill_requested';
  bool get isPaid =>
      orderStatus.toLowerCase() == 'paid' ||
      (paymentStatus?.toLowerCase() == 'paid') ||
      (paymentStatus?.toLowerCase() == 'completed');
  bool get isServed => orderStatus.toLowerCase() == 'served';
  bool get isCompleted =>
      orderStatus.toLowerCase() == 'completed' ||
      orderStatus.toLowerCase() == 'paid';

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic val) => parseServerDateTime(val);

    DateTime? parseNullableDate(dynamic val) => parseNullableServerDateTime(val);

    // Extract table info
    final parsedTableId = json['table_id'] is int
        ? json['table_id'] as int
        : int.tryParse(json['table_id']?.toString() ?? '') ?? 0;
    String tNum = json['table_label']?.toString() ??
        json['table_number']?.toString() ??
        json['table_code']?.toString() ??
        '';
    final tableObj = json['table'];
    if (tableObj is Map<String, dynamic>) {
      tNum = tableObj['table_code']?.toString() ??
          tableObj['table_number']?.toString() ??
          tNum;
    }
    if (tNum.isEmpty || tNum == 'null') {
      tNum = '';
    }
    if (tNum.isEmpty) {
      if (parsedTableId > 0) {
        tNum = 'T-$parsedTableId';
      } else {
        final oType = (json['order_type'] ?? '').toString().trim().toLowerCase();
        final cName = json['customer_name']?.toString().trim();
        final pVia = json['placed_via']?.toString().trim();
        if (oType == 'pickup' || oType == 'takeaway') {
          tNum = oType == 'pickup' ? 'Pickup' : 'Takeaway';
        } else if (oType == 'delivery') {
          tNum = 'Delivery';
        } else if (cName != null && cName.isNotEmpty) {
          tNum = cName;
        } else if (pVia != null && pVia.isNotEmpty) {
          tNum = '${pVia.toUpperCase()} Order';
        } else {
          tNum = 'Takeaway';
        }
      }
    }

    // Extract waiter info
    int? wId = json['waiter_id'] is int
        ? json['waiter_id']
        : int.tryParse(json['waiter_id']?.toString() ?? '');
    String? wName = json['waiter_name']?.toString();
    final waiterObj = json['waiter'];
    if (waiterObj is Map<String, dynamic>) {
      wId = waiterObj['id'] is int
          ? waiterObj['id']
          : int.tryParse(waiterObj['id']?.toString() ?? '') ?? wId;
      wName = waiterObj['name']?.toString() ?? wName;
    }

    // Extract items (including nested KOT items when top-level items are omitted)
    final rawItems = json['items'] ?? json['order_items'] ?? json['kot_items'] ?? [];
    List<OrderItemModel> itemsList = [];
    if (rawItems is List) {
      itemsList = rawItems
          .whereType<Map>()
          .map((e) => OrderItemModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    if (itemsList.isEmpty) {
      final rawKots = json['kots'] ?? json['kot'];
      if (rawKots is List) {
        for (final k in rawKots) {
          if (k is Map) {
            final kItems = k['items'] ?? k['kot_items'] ?? k['order_items'];
            if (kItems is List) {
              for (final it in kItems) {
                if (it is Map) {
                  itemsList.add(OrderItemModel.fromJson(Map<String, dynamic>.from(it)));
                }
              }
            }
          }
        }
      } else if (rawKots is Map) {
        final kItems = rawKots['items'] ?? rawKots['kot_items'] ?? rawKots['order_items'];
        if (kItems is List) {
          for (final it in kItems) {
            if (it is Map) {
              itemsList.add(OrderItemModel.fromJson(Map<String, dynamic>.from(it)));
            }
          }
        }
      }
    }

    final rawOrdNum = json['show_formatted_order_number']?.toString() ??
        json['formatted_order_number']?.toString();
    String ordNum;
    if (rawOrdNum != null && rawOrdNum.isNotEmpty) {
      ordNum = rawOrdNum;
    } else if (json['order_number'] != null) {
      final n = json['order_number'].toString();
      ordNum = n.startsWith('#') || n.toLowerCase().startsWith('order') ? n : 'Order #$n';
    } else if (json['order_no'] != null) {
      final n = json['order_no'].toString();
      ordNum = n.startsWith('#') || n.toLowerCase().startsWith('order') ? n : 'Order #$n';
    } else {
      ordNum = 'Order #${json['id'] ?? '1'}';
    }

    final pax = json['guest_count'] ?? json['number_of_pax'] ?? json['pax'];
    final gCount = pax is int ? pax : int.tryParse(pax?.toString() ?? '1') ?? 1;

    // Kitchen lifecycle status: 'placed', 'confirmed', 'preparing', 'food_ready', 'ready_to_serve', 'served', 'completed', 'canceled'
    final kitchenStatus = (json['order_status'] != null && json['order_status'].toString().isNotEmpty)
        ? json['order_status'].toString().toLowerCase()
        : (json['status'] != null && json['status'].toString().toLowerCase() != 'kot'
            ? json['status'].toString().toLowerCase()
            : 'confirmed');

    double parseAmount(dynamic val) {
      if (val is num) return val.toDouble();
      if (val == null) return 0.0;
      final cleaned = val.toString().replaceAll(RegExp(r'[^\d.]'), '');
      return double.tryParse(cleaned) ?? 0.0;
    }

    final rawCount = json['items_count'];
    final int? itemsCountOverride = rawCount is int ? rawCount : int.tryParse(rawCount?.toString() ?? '');

    final parsedTotal = parseAmount(json['total_amount'] ?? json['total'] ?? json['sub_total']);
    final effectiveTotal = parsedTotal > 0
        ? parsedTotal
        : itemsList.fold<double>(0.0, (sum, i) => sum + i.subtotal);

    return OrderModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      uuid: json['uuid']?.toString() ?? json['id'].toString(),
      orderNumber: ordNum,
      tableId: json['table_id'] is int
          ? json['table_id']
          : int.tryParse(json['table_id'].toString()) ?? 0,
      tableNumber: tNum,
      waiterId: wId,
      waiterName: wName,
      waiterResponse: json['waiter_response']?.toString().toLowerCase() ?? 'pending',
      waiterResponseAt: parseNullableDate(json['waiter_response_at']),
      orderStatus: kitchenStatus,
      paymentStatus: json['payment_status']?.toString().toLowerCase(),
      totalAmount: effectiveTotal,
      guestCount: gCount,
      notes: json['notes']?.toString() ?? json['order_note']?.toString() ?? json['special_instructions']?.toString(),
      items: itemsList,
      itemsCountOverride: itemsCountOverride,
      statusLabel: json['status_label']?.toString() ?? json['payment_status_label']?.toString(),
      viewUrl: json['view_url']?.toString(),
      posDetailUrl: json['pos_detail_url']?.toString(),
      createdAt: parseDate(
        json['created_at'] ??
            json['order_date_time'] ??
            json['date_time'] ??
            json['placed_at'] ??
            json['createdAt'],
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'uuid': uuid,
      'order_number': orderNumber,
      'table_id': tableId,
      'table_number': tableNumber,
      'waiter_id': waiterId,
      'waiter_name': waiterName,
      'waiter_response': waiterResponse,
      'waiter_response_at': waiterResponseAt?.toIso8601String(),
      'status': orderStatus,
      if (paymentStatus != null) 'payment_status': paymentStatus,
      'total_amount': totalAmount,
      'guest_count': guestCount,
      'notes': notes,
      'items': items.map((e) => e.toJson()).toList(),
      'items_count': itemsCount,
      'status_label': statusLabel,
      'view_url': viewUrl,
      'pos_detail_url': posDetailUrl,
      'created_at': createdAt.toIso8601String(),
    };
  }

  OrderModel copyWith({
    int? id,
    String? uuid,
    String? orderNumber,
    int? tableId,
    String? tableNumber,
    int? waiterId,
    String? waiterName,
    String? waiterResponse,
    DateTime? waiterResponseAt,
    String? orderStatus,
    String? paymentStatus,
    double? totalAmount,
    int? guestCount,
    String? notes,
    List<OrderItemModel>? items,
    int? itemsCountOverride,
    String? statusLabel,
    String? viewUrl,
    String? posDetailUrl,
    DateTime? createdAt,
  }) {
    return OrderModel(
      id: id ?? this.id,
      uuid: uuid ?? this.uuid,
      orderNumber: orderNumber ?? this.orderNumber,
      tableId: tableId ?? this.tableId,
      tableNumber: tableNumber ?? this.tableNumber,
      waiterId: waiterId ?? this.waiterId,
      waiterName: waiterName ?? this.waiterName,
      waiterResponse: waiterResponse ?? this.waiterResponse,
      waiterResponseAt: waiterResponseAt ?? this.waiterResponseAt,
      orderStatus: orderStatus ?? this.orderStatus,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      totalAmount: totalAmount ?? this.totalAmount,
      guestCount: guestCount ?? this.guestCount,
      notes: notes ?? this.notes,
      items: items ?? this.items,
      itemsCountOverride: itemsCountOverride ?? this.itemsCountOverride,
      statusLabel: statusLabel ?? this.statusLabel,
      viewUrl: viewUrl ?? this.viewUrl,
      posDetailUrl: posDetailUrl ?? this.posDetailUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
