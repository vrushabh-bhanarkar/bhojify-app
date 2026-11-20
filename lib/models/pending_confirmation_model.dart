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
      varName = json['variation']['name']?.toString();
    }

    return PendingConfirmationItem(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      name: json['name']?.toString() ?? json['item_name']?.toString() ?? 'Item',
      quantity: json['quantity'] is int ? json['quantity'] : int.tryParse(json['quantity']?.toString() ?? '') ?? 1,
      price: json['price'] is num ? (json['price'] as num).toDouble() : double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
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
  final String status; // 'waiting_for_confirmation', 'in_kitchen', 'cancelled'
  final String? guestNotes;
  final int guestCount;
  final double total;
  final List<PendingConfirmationItem> items;
  final DateTime createdAt;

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
  });

  bool get isWaitingConfirmation =>
      status.toLowerCase() == 'waiting_for_confirmation' ||
      status.toLowerCase() == 'pending' ||
      status.toLowerCase() == 'new_order';

  factory PendingConfirmationModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['order_items'] ?? json['kot_items'] ?? [];
    List<PendingConfirmationItem> itemsList = [];
    if (rawItems is List) {
      itemsList = rawItems
          .whereType<Map<String, dynamic>>()
          .map((e) => PendingConfirmationItem.fromJson(e))
          .toList();
    }

    double calcTotal = 0.0;
    if (json['total'] is num) {
      calcTotal = (json['total'] as num).toDouble();
    } else {
      calcTotal = itemsList.fold(0.0, (sum, i) => sum + i.subtotal);
    }

    DateTime parsedDate = DateTime.now();
    if (json['created_at'] != null) {
      parsedDate = DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now();
    }

    return PendingConfirmationModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      orderId: json['order_id'] is int ? json['order_id'] : int.tryParse(json['order_id']?.toString() ?? '') ?? 0,
      orderNumber: json['order_number']?.toString() ?? '#ORD-${json['order_id'] ?? json['id']}',
      tableId: json['table_id'] is int ? json['table_id'] : int.tryParse(json['table_id']?.toString() ?? '') ?? 0,
      tableNumber: json['table_number']?.toString() ?? json['table_code']?.toString() ?? 'Table',
      kotId: json['kot_id'] is int ? json['kot_id'] : int.tryParse(json['kot_id']?.toString() ?? '') ?? (json['id'] ?? 0),
      kotNumber: json['kot_number']?.toString() ?? 'KOT-${json['kot_id'] ?? json['id']}',
      status: json['status']?.toString() ?? 'waiting_for_confirmation',
      guestNotes: json['guest_notes']?.toString() ?? json['notes']?.toString() ?? json['special_instructions']?.toString(),
      guestCount: json['guest_count'] is int ? json['guest_count'] : int.tryParse(json['guest_count']?.toString() ?? '') ?? 1,
      total: calcTotal,
      items: itemsList,
      createdAt: parsedDate,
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
