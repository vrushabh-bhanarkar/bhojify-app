import '../../models/waiter_model.dart';
import '../../models/waiter_request_model.dart';
import '../../models/order_model.dart';
import '../../models/table_model.dart';
import '../../models/menu_item_model.dart';
import '../../models/bootstrap_data_model.dart';

class MockRestaurantData {
  MockRestaurantData._();

  static List<WaiterModel> getInitialWaiters() {
    return [
      const WaiterModel(
        id: 1,
        name: 'Marco Rossi',
        email: 'marco.rossi@bistro.com',
        code: 'W-01',
        phone: '+1 555-0192',
        status: 'active',
        assignedTablesCount: 4,
        activeOrdersCount: 2,
      ),
      const WaiterModel(
        id: 2,
        name: 'Elena Rostova',
        email: 'elena.rostova@bistro.com',
        code: 'W-02',
        phone: '+1 555-0143',
        status: 'active',
        assignedTablesCount: 3,
        activeOrdersCount: 1,
      ),
      const WaiterModel(
        id: 3,
        name: 'David Chen',
        email: 'david.chen@bistro.com',
        code: 'W-03',
        phone: '+1 555-0177',
        status: 'active',
        assignedTablesCount: 3,
        activeOrdersCount: 0,
      ),
      const WaiterModel(
        id: 4,
        name: 'Sophie Laurent',
        email: 'sophie.laurent@bistro.com',
        code: 'W-04',
        phone: '+1 555-0188',
        status: 'active',
        assignedTablesCount: 2,
        activeOrdersCount: 1,
      ),
    ];
  }

  static List<DiningTableModel> getInitialTables() {
    return [
      const DiningTableModel(
        id: 1,
        tableNumber: 'T-01',
        area: 'Main Hall',
        capacity: 2,
        status: 'occupied',
        waiterId: 1,
        waiterName: 'Marco Rossi',
        backupWaiterId: 2,
        backupWaiterName: 'Elena Rostova',
        activeOrderId: 101,
      ),
      const DiningTableModel(
        id: 2,
        tableNumber: 'T-02',
        area: 'Main Hall',
        capacity: 4,
        status: 'calling',
        waiterId: 1,
        waiterName: 'Marco Rossi',
        backupWaiterId: 2,
        backupWaiterName: 'Elena Rostova',
        activeOrderId: 102,
        activeWaiterRequestId: 501,
      ),
      const DiningTableModel(
        id: 3,
        tableNumber: 'T-03',
        area: 'Main Hall',
        capacity: 4,
        status: 'vacant',
        waiterId: 1,
        waiterName: 'Marco Rossi',
        backupWaiterId: 3,
        backupWaiterName: 'David Chen',
      ),
      const DiningTableModel(
        id: 4,
        tableNumber: 'T-04',
        area: 'Terrace Garden',
        capacity: 6,
        status: 'calling',
        waiterId: 2,
        waiterName: 'Elena Rostova',
        backupWaiterId: 1,
        backupWaiterName: 'Marco Rossi',
        activeOrderId: 103,
        activeWaiterRequestId: 502,
      ),
      const DiningTableModel(
        id: 5,
        tableNumber: 'T-05',
        area: 'Terrace Garden',
        capacity: 4,
        status: 'occupied',
        waiterId: 2,
        waiterName: 'Elena Rostova',
        backupWaiterId: 1,
        backupWaiterName: 'Marco Rossi',
        activeOrderId: 104,
      ),
      const DiningTableModel(
        id: 6,
        tableNumber: 'T-06',
        area: 'Terrace Garden',
        capacity: 2,
        status: 'vacant',
        waiterId: 2,
        waiterName: 'Elena Rostova',
      ),
      const DiningTableModel(
        id: 7,
        tableNumber: 'VIP-1',
        area: 'VIP Lounge',
        capacity: 8,
        status: 'occupied',
        waiterId: 3,
        waiterName: 'David Chen',
        backupWaiterId: 4,
        backupWaiterName: 'Sophie Laurent',
        activeOrderId: 105,
      ),
      const DiningTableModel(
        id: 8,
        tableNumber: 'VIP-2',
        area: 'VIP Lounge',
        capacity: 10,
        status: 'vacant',
        waiterId: 3,
        waiterName: 'David Chen',
        backupWaiterId: 4,
        backupWaiterName: 'Sophie Laurent',
      ),
      const DiningTableModel(
        id: 9,
        tableNumber: 'B-01',
        area: 'Cocktail Bar',
        capacity: 2,
        status: 'occupied',
        waiterId: 4,
        waiterName: 'Sophie Laurent',
      ),
      const DiningTableModel(
        id: 10,
        tableNumber: 'B-02',
        area: 'Cocktail Bar',
        capacity: 2,
        status: 'vacant',
        waiterId: 4,
        waiterName: 'Sophie Laurent',
      ),
    ];
  }

  static List<WaiterRequestModel> getInitialRequests() {
    final now = DateTime.now();
    return [
      WaiterRequestModel(
        id: 501,
        tableId: 2,
        tableNumber: 'T-02',
        area: 'Main Hall',
        status: 'pending',
        type: 'call',
        note: 'Customer requested dining cutlery and extra napkins',
        createdAt: now.subtract(const Duration(minutes: 2)),
        waiterId: 1,
        waiterName: 'Marco Rossi',
      ),
      WaiterRequestModel(
        id: 502,
        tableId: 4,
        tableNumber: 'T-04',
        area: 'Terrace Garden',
        status: 'pending',
        type: 'bill',
        note: 'Customer requested check / bill split (Cash & Card)',
        createdAt: now.subtract(const Duration(minutes: 5)),
        waiterId: 2,
        waiterName: 'Elena Rostova',
      ),
      WaiterRequestModel(
        id: 503,
        tableId: 1,
        tableNumber: 'T-01',
        area: 'Main Hall',
        status: 'attended',
        type: 'water',
        note: 'Chilled sparkling water refill',
        createdAt: now.subtract(const Duration(minutes: 12)),
        attendedAt: now.subtract(const Duration(minutes: 6)),
        waiterId: 1,
        waiterName: 'Marco Rossi',
      ),
      WaiterRequestModel(
        id: 504,
        tableId: 7,
        tableNumber: 'VIP-1',
        area: 'VIP Lounge',
        status: 'completed',
        type: 'service',
        note: 'Wine tasting pairing assistance',
        createdAt: now.subtract(const Duration(minutes: 28)),
        attendedAt: now.subtract(const Duration(minutes: 22)),
        completedAt: now.subtract(const Duration(minutes: 15)),
        waiterId: 3,
        waiterName: 'David Chen',
      ),
    ];
  }

  static List<CategoryModel> getInitialCategories() {
    return const [
      CategoryModel(id: 1, name: 'Starters & Tapas', icon: 'tapas'),
      CategoryModel(id: 2, name: 'Artisan Pizzas', icon: 'pizza'),
      CategoryModel(id: 3, name: 'Chef Mains', icon: 'main'),
      CategoryModel(id: 4, name: 'Signature Drinks', icon: 'cocktail'),
      CategoryModel(id: 5, name: 'Desserts', icon: 'dessert'),
    ];
  }

  static List<MenuItemModel> getInitialMenuItems() {
    return const [
      MenuItemModel(
        id: 101,
        categoryId: 1,
        categoryName: 'Starters & Tapas',
        name: 'Crispy Calamari Fritti',
        price: 14.50,
        description: 'Lightly battered with lemon-caper remoulade and sea salt',
      ),
      MenuItemModel(
        id: 102,
        categoryId: 1,
        categoryName: 'Starters & Tapas',
        name: 'Truffle Parmesan Fries',
        price: 9.00,
        description: 'Hand-cut fries, white truffle oil, shaved aged parmesan',
      ),
      MenuItemModel(
        id: 103,
        categoryId: 1,
        categoryName: 'Starters & Tapas',
        name: 'Burrata Pugliese',
        price: 16.00,
        description: 'Heirloom tomatoes, basil pesto glaze, toasted focaccia',
      ),
      MenuItemModel(
        id: 201,
        categoryId: 2,
        categoryName: 'Artisan Pizzas',
        name: 'Margherita D.O.P.',
        price: 18.00,
        description: 'San Marzano tomatoes, buffalo mozzarella, fresh basil',
      ),
      MenuItemModel(
        id: 202,
        categoryId: 2,
        categoryName: 'Artisan Pizzas',
        name: 'Diavola & Hot Honey',
        price: 21.50,
        description: 'Spicy calabrese salami, fior di latte, chili blossom honey',
      ),
      MenuItemModel(
        id: 301,
        categoryId: 3,
        categoryName: 'Chef Mains',
        name: 'Prime Ribeye Steak 350g',
        price: 38.00,
        description: 'Charred broccolini, rosemary jus, confit garlic butter',
      ),
      MenuItemModel(
        id: 302,
        categoryId: 3,
        categoryName: 'Chef Mains',
        name: 'Pan-Seared Scottish Salmon',
        price: 29.50,
        description: 'Wild saffron risotto, buttered asparagus, citrus emulsion',
      ),
      MenuItemModel(
        id: 401,
        categoryId: 4,
        categoryName: 'Signature Drinks',
        name: 'Smoked Bourbon Old Fashioned',
        price: 14.00,
        description: 'Makers Mark, angostura bitters, orange peel, oak smoke',
      ),
      MenuItemModel(
        id: 402,
        categoryId: 4,
        categoryName: 'Signature Drinks',
        name: 'Passionfruit Elderflower Spritz',
        price: 11.50,
        description: 'Prosecco, St. Germain elderflower, fresh passionfruit',
      ),
      MenuItemModel(
        id: 501,
        categoryId: 5,
        categoryName: 'Desserts',
        name: 'Classic Espresso Tiramisu',
        price: 10.00,
        description: 'Savoiardi soaked in illy espresso, mascarpone crema',
      ),
    ];
  }

  static List<OrderModel> getInitialOrders() {
    final now = DateTime.now();
    return [
      OrderModel(
        id: 101,
        uuid: 'ord-uuid-001',
        orderNumber: 'ORD-#101',
        tableId: 1,
        tableNumber: 'T-01',
        waiterId: 1,
        waiterName: 'Marco Rossi',
        waiterResponse: 'accepted',
        waiterResponseAt: now.subtract(const Duration(minutes: 18)),
        orderStatus: 'preparing',
        totalAmount: 43.50,
        guestCount: 2,
        notes: 'Guest has shellfish allergy',
        items: const [
          OrderItemModel(id: 1, name: 'Crispy Calamari Fritti', quantity: 1, price: 14.50),
          OrderItemModel(id: 2, name: 'Margherita D.O.P.', quantity: 1, price: 18.00),
          OrderItemModel(id: 3, name: 'Passionfruit Spritz', quantity: 1, price: 11.00),
        ],
        createdAt: now.subtract(const Duration(minutes: 20)),
      ),
      OrderModel(
        id: 102,
        uuid: 'ord-uuid-002',
        orderNumber: 'ORD-#102',
        tableId: 2,
        tableNumber: 'T-02',
        waiterId: 1,
        waiterName: 'Marco Rossi',
        waiterResponse: 'pending', // Pending acceptance by waiter!
        waiterResponseAt: null,
        orderStatus: 'pending',
        totalAmount: 59.50,
        guestCount: 3,
        notes: 'Serve steaks medium-rare',
        items: const [
          OrderItemModel(id: 4, name: 'Prime Ribeye Steak 350g', quantity: 1, price: 38.00),
          OrderItemModel(id: 5, name: 'Diavola & Hot Honey', quantity: 1, price: 21.50),
        ],
        createdAt: now.subtract(const Duration(minutes: 3)),
      ),
      OrderModel(
        id: 103,
        uuid: 'ord-uuid-003',
        orderNumber: 'ORD-#103',
        tableId: 4,
        tableNumber: 'T-04',
        waiterId: 2,
        waiterName: 'Elena Rostova',
        waiterResponse: 'accepted',
        waiterResponseAt: now.subtract(const Duration(minutes: 35)),
        orderStatus: 'ready_to_serve',
        totalAmount: 67.50,
        guestCount: 4,
        notes: 'Birthday celebration table',
        items: const [
          OrderItemModel(id: 6, name: 'Pan-Seared Scottish Salmon', quantity: 2, price: 29.50),
          OrderItemModel(id: 7, name: 'Burrata Pugliese', quantity: 1, price: 16.00),
          OrderItemModel(id: 8, name: 'Classic Espresso Tiramisu', quantity: 1, price: 10.00),
        ],
        createdAt: now.subtract(const Duration(minutes: 40)),
      ),
      OrderModel(
        id: 104,
        uuid: 'ord-uuid-004',
        orderNumber: 'ORD-#104',
        tableId: 5,
        tableNumber: 'T-05',
        waiterId: 2,
        waiterName: 'Elena Rostova',
        waiterResponse: 'accepted',
        waiterResponseAt: now.subtract(const Duration(minutes: 10)),
        orderStatus: 'preparing',
        totalAmount: 32.50,
        guestCount: 2,
        items: const [
          OrderItemModel(id: 9, name: 'Diavola & Hot Honey', quantity: 1, price: 21.50),
          OrderItemModel(id: 10, name: 'Passionfruit Spritz', quantity: 1, price: 11.00),
        ],
        createdAt: now.subtract(const Duration(minutes: 12)),
      ),
    ];
  }

  static BootstrapDataModel getBootstrapData() {
    return BootstrapDataModel(
      branch: {
        'id': 1,
        'name': 'RestPOS Downtown Central',
        'address': 'https://resteraunt.n2nhostings.com',
        'phone': '+1 (555) 987-6543',
        'currency': '\$',
        'tax_percent': 8.5,
      },
      waiters: getInitialWaiters(),
      tables: getInitialTables(),
      categories: getInitialCategories(),
      menuItems: getInitialMenuItems(),
      recentOrders: getInitialOrders(),
    );
  }
}
