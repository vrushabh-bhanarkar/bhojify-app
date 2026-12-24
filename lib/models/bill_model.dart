import '../core/utils/date_time_utils.dart';

class BillItemModel {
  final int id;
  final String name;
  final int quantity;
  final double price;
  final String? notes;
  final String? variation;
  final List<String> modifiers;

  const BillItemModel({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    this.notes,
    this.variation,
    this.modifiers = const [],
  });

  double get subtotal => price * quantity;

  factory BillItemModel.fromJson(Map<String, dynamic> json) {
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

    return BillItemModel(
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
      if (modifiers.isNotEmpty) 'modifiers': modifiers,
    };
  }
}

class BillPaymentRecord {
  final String method; // 'cash', 'card', 'upi', 'wallet'
  final double amount;
  final DateTime timestamp;

  const BillPaymentRecord({
    required this.method,
    required this.amount,
    required this.timestamp,
  });

  factory BillPaymentRecord.fromJson(Map<String, dynamic> json) {
    return BillPaymentRecord(
      method: json['method']?.toString().toLowerCase() ?? 'cash',
      amount: json['amount'] is num ? (json['amount'] as num).toDouble() : double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0,
      timestamp: parseServerDateTime(json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'method': method,
      'amount': amount,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class BillModel {
  final int orderId;
  final String orderNumber;
  final int tableId;
  final String tableNumber;
  final int guestCount;
  final double subtotal;
  final double discount;
  final List<String> appliedOffers;
  final double tax;
  final Map<String, double> taxBreakdown;
  final double tipPercent;
  final double tipAmount;
  final double total;
  final double paidAmount;
  final double balanceDue;
  final String status; // 'billed', 'payment_due', 'paid'
  final List<BillItemModel> items;
  final List<BillPaymentRecord> payments;

  const BillModel({
    required this.orderId,
    this.orderNumber = '#Order',
    this.tableId = 0,
    this.tableNumber = 'Table',
    this.guestCount = 1,
    required this.subtotal,
    this.discount = 0.0,
    this.appliedOffers = const [],
    this.tax = 0.0,
    this.taxBreakdown = const {},
    this.tipPercent = 0.0,
    this.tipAmount = 0.0,
    required this.total,
    this.paidAmount = 0.0,
    required this.balanceDue,
    this.status = 'billed',
    this.items = const [],
    this.payments = const [],
  });

  bool get isFullyPaid => balanceDue <= 0.001 || status.toLowerCase() == 'paid';
  bool get isPartiallyPaid => paidAmount > 0.001 && balanceDue > 0.001;

  BillModel copyWith({
    int? orderId,
    String? orderNumber,
    int? tableId,
    String? tableNumber,
    int? guestCount,
    double? subtotal,
    double? discount,
    List<String>? appliedOffers,
    double? tax,
    Map<String, double>? taxBreakdown,
    double? tipPercent,
    double? tipAmount,
    double? total,
    double? paidAmount,
    double? balanceDue,
    String? status,
    List<BillItemModel>? items,
    List<BillPaymentRecord>? payments,
  }) {
    return BillModel(
      orderId: orderId ?? this.orderId,
      orderNumber: orderNumber ?? this.orderNumber,
      tableId: tableId ?? this.tableId,
      tableNumber: tableNumber ?? this.tableNumber,
      guestCount: guestCount ?? this.guestCount,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      appliedOffers: appliedOffers ?? this.appliedOffers,
      tax: tax ?? this.tax,
      taxBreakdown: taxBreakdown ?? this.taxBreakdown,
      tipPercent: tipPercent ?? this.tipPercent,
      tipAmount: tipAmount ?? this.tipAmount,
      total: total ?? this.total,
      paidAmount: paidAmount ?? this.paidAmount,
      balanceDue: balanceDue ?? this.balanceDue,
      status: status ?? this.status,
      items: items ?? this.items,
      payments: payments ?? this.payments,
    );
  }

  factory BillModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['order_items'] ?? [];
    List<BillItemModel> itemsList = [];
    if (rawItems is List) {
      itemsList = rawItems
          .whereType<Map<String, dynamic>>()
          .map((e) => BillItemModel.fromJson(e))
          .toList();
    }

    final rawPayments = json['payments'] ?? [];
    List<BillPaymentRecord> paymentsList = [];
    if (rawPayments is List) {
      paymentsList = rawPayments
          .whereType<Map<String, dynamic>>()
          .map((e) => BillPaymentRecord.fromJson(e))
          .toList();
    }

    double parseNum(dynamic val) {
      if (val is num) return val.toDouble();
      if (val == null) return 0.0;
      final cleaned = val.toString().replaceAll(RegExp(r'[^\d.]'), '');
      return double.tryParse(cleaned) ?? 0.0;
    }

    final sub = parseNum(json['subtotal'] ?? json['sub_total'] ?? (itemsList.fold<double>(0.0, (sum, i) => sum + i.subtotal)));
    final disc = parseNum(json['discount'] ?? json['discount_amount']);
    final tx = parseNum(json['tax'] ?? json['tax_amount'] ?? json['total_tax']);
    final tipA = parseNum(json['tip_amount'] ?? json['tip']);
    final tipP = parseNum(json['tip_percent'] ?? json['tip_percentage']);

    double tot = parseNum(json['total'] ?? json['total_amount'] ?? json['grand_total']);
    if (tot <= 0.001) {
      tot = (sub - disc + tx + tipA).clamp(0.0, double.infinity);
    }

    double paid = parseNum(json['paid_amount'] ?? json['amount_paid']);
    if (paid <= 0.001 && paymentsList.isNotEmpty) {
      paid = paymentsList.fold(0.0, (s, p) => s + p.amount);
    }

    final rawBalance = json['balance_due'] ??
        json['amount_due'] ??
        json['due_amount'] ??
        json['due'] ??
        json['balance'];
    double bal = parseNum(rawBalance);
    if (rawBalance == null) {
      bal = (tot - paid).clamp(0.0, double.infinity);
    }

    List<String> offers = [];
    if (json['applied_offers'] is List) {
      offers = (json['applied_offers'] as List).map((o) => o.toString()).toList();
    } else if (json['offer_name'] != null) {
      offers = [json['offer_name'].toString()];
    }

    Map<String, double> taxes = {};
    if (json['taxes'] is Map) {
      (json['taxes'] as Map).forEach((k, v) {
        taxes[k.toString()] = parseNum(v);
      });
    } else if (tx > 0) {
      taxes['CGST (2.5%)'] = tx / 2;
      taxes['SGST (2.5%)'] = tx / 2;
    }

    final rawStatus = (json['payment_status'] ?? json['status'])?.toString().toLowerCase();
    final resolvedStatus = (rawStatus == 'paid' || bal <= 0.001)
        ? 'paid'
        : (paid > 0.001 ? 'payment_due' : (rawStatus ?? 'billed'));

    return BillModel(
      orderId: json['order_id'] is int
          ? json['order_id']
          : int.tryParse((json['order_id'] ?? json['id'])?.toString() ?? '') ?? 0,
      orderNumber: json['order_number']?.toString() ?? '#ORD-${json['order_id'] ?? json['id'] ?? ''}',
      tableId: json['table_id'] is int ? json['table_id'] : int.tryParse(json['table_id']?.toString() ?? '') ?? 0,
      tableNumber: json['table_number']?.toString() ?? json['table_code']?.toString() ?? 'Table',
      guestCount: json['guest_count'] is int ? json['guest_count'] : int.tryParse(json['guest_count']?.toString() ?? '') ?? 1,
      subtotal: sub,
      discount: disc,
      appliedOffers: offers,
      tax: tx,
      taxBreakdown: taxes,
      tipPercent: tipP,
      tipAmount: tipA,
      total: tot,
      paidAmount: paid,
      balanceDue: bal,
      status: resolvedStatus,
      items: itemsList,
      payments: paymentsList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'order_id': orderId,
      'order_number': orderNumber,
      'table_id': tableId,
      'table_number': tableNumber,
      'guest_count': guestCount,
      'subtotal': subtotal,
      'discount': discount,
      'applied_offers': appliedOffers,
      'tax': tax,
      'taxes': taxBreakdown,
      'tip_percent': tipPercent,
      'tip_amount': tipAmount,
      'total': total,
      'paid_amount': paidAmount,
      'balance_due': balanceDue,
      'status': status,
      'items': items.map((i) => i.toJson()).toList(),
      'payments': payments.map((p) => p.toJson()).toList(),
    };
  }
}
