import 'package:flutter/material.dart';
import '../../../models/table_model.dart';

enum TableLayoutShape {
  rectangle,
  circle,
  sofa,
  booth,
}

enum TableLayoutStatus {
  vacant,
  busy,
  newOrder,
  waiterCall,
  billRequested,
  reserved,
}

extension TableLayoutStatusExt on TableLayoutStatus {
  Color get borderColor {
    switch (this) {
      case TableLayoutStatus.vacant:
        return const Color(0xFF3E4759); // Muted slate border
      case TableLayoutStatus.busy:
        return const Color(0xFF22C55E); // Neon emerald green
      case TableLayoutStatus.newOrder:
        return const Color(0xFF06B6D4); // Neon cyan-blue
      case TableLayoutStatus.waiterCall:
        return const Color(0xFFF59E0B); // Amber / orange
      case TableLayoutStatus.billRequested:
        return const Color(0xFFEF4444); // Coral red
      case TableLayoutStatus.reserved:
        return const Color(0xFF8B5CF6); // Purple
    }
  }

  Color get statusTextColor {
    switch (this) {
      case TableLayoutStatus.vacant:
        return const Color(0xFF9CA3AF);
      case TableLayoutStatus.busy:
        return const Color(0xFF4ADE80);
      case TableLayoutStatus.newOrder:
        return const Color(0xFF38BDF8);
      case TableLayoutStatus.waiterCall:
        return const Color(0xFFFBBF24);
      case TableLayoutStatus.billRequested:
        return const Color(0xFFF87171);
      case TableLayoutStatus.reserved:
        return const Color(0xFFA78BFA);
    }
  }

  String get label {
    switch (this) {
      case TableLayoutStatus.vacant:
        return 'VACANT';
      case TableLayoutStatus.busy:
        return 'BUSY';
      case TableLayoutStatus.newOrder:
        return 'NEW ORDER';
      case TableLayoutStatus.waiterCall:
        return 'CALLING';
      case TableLayoutStatus.billRequested:
        return 'BILL DUE';
      case TableLayoutStatus.reserved:
        return 'RESERVED';
    }
  }

  List<BoxShadow> get boxShadows {
    if (this == TableLayoutStatus.vacant) {
      return const []; // No outer glow for vacant
    }
    final glowColor = borderColor.withValues(alpha: 0.35);
    return [
      BoxShadow(
        color: glowColor,
        blurRadius: 10,
        spreadRadius: 1,
      ),
    ];
  }
}

class RestaurantTableData {
  final int id;
  final String tableCode;
  final int capacity;
  final TableLayoutShape shape;
  final TableLayoutStatus status;
  final double x;
  final double y;
  final double width;
  final double height;
  final bool hasNotification;
  final double? amount;
  final String area;
  final DiningTableModel? diningTable;

  const RestaurantTableData({
    required this.id,
    required this.tableCode,
    required this.capacity,
    required this.shape,
    required this.status,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.hasNotification = false,
    this.amount,
    required this.area,
    this.diningTable,
  });

  RestaurantTableData copyWith({
    int? id,
    String? tableCode,
    int? capacity,
    TableLayoutShape? shape,
    TableLayoutStatus? status,
    double? x,
    double? y,
    double? width,
    double? height,
    bool? hasNotification,
    double? amount,
    String? area,
    DiningTableModel? diningTable,
  }) {
    return RestaurantTableData(
      id: id ?? this.id,
      tableCode: tableCode ?? this.tableCode,
      capacity: capacity ?? this.capacity,
      shape: shape ?? this.shape,
      status: status ?? this.status,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      hasNotification: hasNotification ?? this.hasNotification,
      amount: amount ?? this.amount,
      area: area ?? this.area,
      diningTable: diningTable ?? this.diningTable,
    );
  }
}

class TableLayoutMockData {
  /// Reproduces Rooftop Area with T01 - T10
  static List<RestaurantTableData> get rooftopTables => [
        const RestaurantTableData(
          id: 101,
          tableCode: 'T01',
          capacity: 2,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.busy,
          x: 24,
          y: 28,
          width: 86,
          height: 72,
          amount: 945.20,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 102,
          tableCode: 'T02',
          capacity: 2,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.newOrder,
          x: 148,
          y: 28,
          width: 86,
          height: 72,
          hasNotification: true,
          amount: 1250.00,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 103,
          tableCode: 'T03',
          capacity: 2,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.vacant,
          x: 272,
          y: 28,
          width: 86,
          height: 72,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 104,
          tableCode: 'T04',
          capacity: 4,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.busy,
          x: 396,
          y: 28,
          width: 96,
          height: 74,
          amount: 2480.00,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 105,
          tableCode: 'T05',
          capacity: 4,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.waiterCall,
          x: 532,
          y: 28,
          width: 96,
          height: 74,
          hasNotification: true,
          amount: 1890.50,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 106,
          tableCode: 'T06',
          capacity: 6,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.busy,
          x: 24,
          y: 160,
          width: 120,
          height: 76,
          amount: 4120.00,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 107,
          tableCode: 'T07',
          capacity: 2,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.billRequested,
          x: 184,
          y: 160,
          width: 86,
          height: 72,
          amount: 1640.00,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 108,
          tableCode: 'T08',
          capacity: 8,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.reserved,
          x: 308,
          y: 160,
          width: 144,
          height: 76,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 109,
          tableCode: 'T09',
          capacity: 4,
          shape: TableLayoutShape.booth,
          status: TableLayoutStatus.busy,
          x: 492,
          y: 160,
          width: 104,
          height: 76,
          amount: 3200.00,
          area: 'Rooftop',
        ),
        const RestaurantTableData(
          id: 110,
          tableCode: 'T10',
          capacity: 10,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.vacant,
          x: 24,
          y: 290,
          width: 170,
          height: 76,
          area: 'Rooftop',
        ),
      ];

  /// Reproduces Bar Area with B1 - B8
  static List<RestaurantTableData> get barTables => [
        const RestaurantTableData(
          id: 201,
          tableCode: 'B1',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.busy,
          x: 24,
          y: 28,
          width: 76,
          height: 76,
          amount: 720.00,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 202,
          tableCode: 'B2',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.newOrder,
          x: 136,
          y: 28,
          width: 76,
          height: 76,
          hasNotification: true,
          amount: 1150.00,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 203,
          tableCode: 'B3',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.vacant,
          x: 248,
          y: 28,
          width: 76,
          height: 76,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 204,
          tableCode: 'B4',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.busy,
          x: 360,
          y: 28,
          width: 76,
          height: 76,
          amount: 860.00,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 205,
          tableCode: 'B5',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.waiterCall,
          x: 472,
          y: 28,
          width: 76,
          height: 76,
          hasNotification: true,
          amount: 980.00,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 206,
          tableCode: 'B6',
          capacity: 4,
          shape: TableLayoutShape.rectangle,
          status: TableLayoutStatus.vacant,
          x: 584,
          y: 28,
          width: 96,
          height: 74,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 207,
          tableCode: 'B7',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.busy,
          x: 136,
          y: 160,
          width: 76,
          height: 76,
          amount: 1420.00,
          area: 'Bar',
        ),
        const RestaurantTableData(
          id: 208,
          tableCode: 'B8',
          capacity: 2,
          shape: TableLayoutShape.circle,
          status: TableLayoutStatus.reserved,
          x: 360,
          y: 160,
          width: 76,
          height: 76,
          area: 'Bar',
        ),
      ];

  /// Reproduces Sofa Seating with S1 - S4
  static List<RestaurantTableData> get sofaTables => [
        const RestaurantTableData(
          id: 301,
          tableCode: 'S1',
          capacity: 6,
          shape: TableLayoutShape.sofa,
          status: TableLayoutStatus.busy,
          x: 24,
          y: 28,
          width: 136,
          height: 78,
          amount: 5120.00,
          area: 'Sofa Seating',
        ),
        const RestaurantTableData(
          id: 302,
          tableCode: 'S2',
          capacity: 6,
          shape: TableLayoutShape.sofa,
          status: TableLayoutStatus.newOrder,
          x: 204,
          y: 28,
          width: 136,
          height: 78,
          hasNotification: true,
          amount: 3850.00,
          area: 'Sofa Seating',
        ),
        const RestaurantTableData(
          id: 303,
          tableCode: 'S3',
          capacity: 8,
          shape: TableLayoutShape.sofa,
          status: TableLayoutStatus.vacant,
          x: 384,
          y: 28,
          width: 154,
          height: 78,
          area: 'Sofa Seating',
        ),
        const RestaurantTableData(
          id: 304,
          tableCode: 'S4',
          capacity: 8,
          shape: TableLayoutShape.sofa,
          status: TableLayoutStatus.reserved,
          x: 574,
          y: 28,
          width: 154,
          height: 78,
          area: 'Sofa Seating',
        ),
      ];

  static Map<String, List<RestaurantTableData>> get allAreas => {
        'Rooftop': rooftopTables,
        'Bar': barTables,
        'Sofa Seating': sofaTables,
      };

  /// Converts live DiningTableModel into RestaurantTableData with automatic layout coordinates
  static List<RestaurantTableData> fromDiningTables(List<DiningTableModel> tables, String areaName) {
    final areaTables = tables.where((t) => t.area.toLowerCase() == areaName.toLowerCase()).toList();
    if (areaTables.isEmpty) return [];

    final result = <RestaurantTableData>[];
    const double colWidth = 176.0;
    const double rowHeight = 132.0;
    const int cols = 4;

    for (int i = 0; i < areaTables.length; i++) {
      final t = areaTables[i];
      final col = i % cols;
      final row = i ~/ cols;

      TableLayoutStatus status = TableLayoutStatus.vacant;
      if (t.isCalling) {
        status = TableLayoutStatus.waiterCall;
      } else if (t.hasBillRequested) {
        status = TableLayoutStatus.billRequested;
      } else if (t.hasNewOrder) {
        status = TableLayoutStatus.newOrder;
      } else if (t.isReserved) {
        status = TableLayoutStatus.reserved;
      } else if (t.isOccupied) {
        status = TableLayoutStatus.busy;
      }

      TableLayoutShape shape = TableLayoutShape.rectangle;
      final backendShape = t.layoutShape?.toLowerCase().trim();
      if (backendShape == 'round' || backendShape == 'circle') {
        shape = TableLayoutShape.circle;
      } else if (backendShape == 'sofa') {
        shape = TableLayoutShape.sofa;
      } else if (backendShape == 'booth') {
        shape = TableLayoutShape.booth;
      } else if (backendShape == 'square' || backendShape == 'rectangle' || backendShape == 'rect') {
        shape = TableLayoutShape.rectangle;
      } else {
        final nameLower = t.tableCode.toLowerCase();
        if (nameLower.startsWith('b') || areaName.toLowerCase().contains('bar')) {
          shape = TableLayoutShape.circle;
        } else if (nameLower.startsWith('s') || areaName.toLowerCase().contains('sofa')) {
          shape = TableLayoutShape.sofa;
        }
      }

      double width = t.layoutWidth != null && t.layoutWidth! > 0
          ? t.layoutWidth!.clamp(56.0, 260.0)
          : 86;
      double height = t.layoutHeight != null && t.layoutHeight! > 0
          ? t.layoutHeight!.clamp(56.0, 220.0)
          : 72;
      if (t.layoutWidth == null || t.layoutWidth! <= 0 || t.layoutHeight == null || t.layoutHeight! <= 0) {
        if (shape == TableLayoutShape.circle) {
          width = 76;
          height = 76;
        } else if (shape == TableLayoutShape.sofa) {
          width = t.capacity >= 8 ? 144 : 124;
          height = 78;
        } else {
          if (t.capacity <= 2) {
            width = 86;
            height = 72;
          } else if (t.capacity <= 4) {
            width = 96;
            height = 74;
          } else if (t.capacity <= 6) {
            width = 120;
            height = 76;
          } else {
            width = 150;
            height = 76;
          }
        }
      }

      final double posX = t.posX ?? (24 + (col * colWidth));
      final double posY = t.posY ?? (28 + (row * rowHeight));

      double? amount;
      if (t.activeOrder != null) {
        final raw = t.activeOrder!['total_amount'] ?? t.activeOrder!['total'] ?? t.activeOrder!['amount'];
        if (raw != null) amount = double.tryParse(raw.toString());
      } else if (t.runningOrders.isNotEmpty && t.runningOrders.first is Map) {
        final ro = t.runningOrders.first as Map;
        final raw = ro['total_amount'] ?? ro['total'] ?? ro['amount'];
        if (raw != null) amount = double.tryParse(raw.toString());
      }

      result.add(
        RestaurantTableData(
          id: t.id,
          tableCode: t.tableCode,
          capacity: t.capacity,
          shape: shape,
          status: status,
          x: posX,
          y: posY,
          width: width,
          height: height,
          hasNotification: t.isCalling || t.hasNewOrder,
          amount: amount,
          area: t.area,
          diningTable: t,
        ),
      );
    }

    return result;
  }
}
