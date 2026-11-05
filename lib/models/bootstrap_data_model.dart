import 'waiter_model.dart';
import 'table_model.dart';
import 'menu_item_model.dart';
import 'order_model.dart';

class BootstrapDataModel {
  final Map<String, dynamic> branch;
  final List<WaiterModel> waiters;
  final List<DiningTableModel> tables;
  final List<CategoryModel> categories;
  final List<MenuItemModel> menuItems;
  final List<OrderModel> recentOrders;

  const BootstrapDataModel({
    this.branch = const {},
    this.waiters = const [],
    this.tables = const [],
    this.categories = const [],
    this.menuItems = const [],
    this.recentOrders = const [],
  });

  factory BootstrapDataModel.fromJson(Map<String, dynamic> json) {
    // Parse waiters
    List<WaiterModel> waitersList = [];
    final rawWaiters = json['waiters'] ?? json['staff'] ?? [];
    if (rawWaiters is List) {
      waitersList = rawWaiters
          .whereType<Map<String, dynamic>>()
          .map((e) => WaiterModel.fromJson(e))
          .toList();
    }

    // Parse tables
    List<DiningTableModel> tablesList = [];
    final rawTables = json['tables'] ?? [];
    if (rawTables is List) {
      tablesList = rawTables
          .whereType<Map<String, dynamic>>()
          .map((e) => DiningTableModel.fromJson(e))
          .toList();
    }

    // Parse categories
    List<CategoryModel> categoriesList = [];
    final rawCategories = json['categories'] ?? [];
    if (rawCategories is List) {
      categoriesList = rawCategories
          .whereType<Map<String, dynamic>>()
          .map((e) => CategoryModel.fromJson(e))
          .toList();
    }

    // Parse menu items
    List<MenuItemModel> itemsList = [];
    final rawItems = json['items'] ?? json['menu_items'] ?? json['products'] ?? [];
    if (rawItems is List) {
      itemsList = rawItems
          .whereType<Map<String, dynamic>>()
          .map((e) => MenuItemModel.fromJson(e))
          .toList();
    }

    // Parse recent orders
    List<OrderModel> ordersList = [];
    final rawOrders = json['orders'] ?? json['recent_orders'] ?? [];
    if (rawOrders is List) {
      ordersList = rawOrders
          .whereType<Map<String, dynamic>>()
          .map((e) => OrderModel.fromJson(e))
          .toList();
    }

    return BootstrapDataModel(
      branch: (json['branch'] is Map<String, dynamic>)
          ? json['branch'] as Map<String, dynamic>
          : {},
      waiters: waitersList,
      tables: tablesList,
      categories: categoriesList,
      menuItems: itemsList,
      recentOrders: ordersList,
    );
  }
}
