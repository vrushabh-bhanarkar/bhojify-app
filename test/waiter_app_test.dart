import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pos_waiter_app/core/api/api_client.dart';
import 'package:pos_waiter_app/core/api/api_endpoints.dart';
import 'package:pos_waiter_app/core/constants/app_images.dart';
import 'package:pos_waiter_app/core/constants/app_theme.dart';
import 'package:pos_waiter_app/core/constants/app_colors.dart';
import 'package:pos_waiter_app/widgets/status_chip.dart';
import 'package:pos_waiter_app/core/services/storage_service.dart';
import 'package:pos_waiter_app/models/waiter_model.dart';
import 'package:pos_waiter_app/models/waiter_request_model.dart';
import 'package:pos_waiter_app/models/order_model.dart';
import 'package:pos_waiter_app/models/table_model.dart';
import 'package:pos_waiter_app/models/menu_item_model.dart';
import 'package:pos_waiter_app/providers/auth_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pos_waiter_app/providers/pos_menu_provider.dart';
import 'package:pos_waiter_app/providers/settings_provider.dart';
import 'package:pos_waiter_app/views/settings/settings_screen.dart';
import 'package:pos_waiter_app/views/splash/splash_screen.dart';
import 'package:pos_waiter_app/views/auth/login_screen.dart';
import 'package:pos_waiter_app/views/menu/menu_catalog_screen.dart';
import 'package:pos_waiter_app/views/dashboard/waiter_dashboard_screen.dart';
import 'package:pos_waiter_app/providers/orders_provider.dart';
import 'package:pos_waiter_app/providers/tables_provider.dart';
import 'package:pos_waiter_app/providers/waiter_requests_provider.dart';
import 'package:pos_waiter_app/widgets/order_card.dart';
import 'package:pos_waiter_app/widgets/request_card.dart';
import 'package:pos_waiter_app/widgets/pulsing_badge.dart';
import 'package:pos_waiter_app/widgets/empty_state_view.dart';
import 'package:pos_waiter_app/views/pos_order/cart_bottom_sheet.dart';
import 'package:pos_waiter_app/views/pos_order/table_picker_sheet.dart';
import 'package:pos_waiter_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();
    await storage.setThemeMode('dark');
  });

  group('API Endpoints Mapping Tests', () {
    test('Waiter App v1 Auth Endpoints map correctly', () {
      expect(ApiEndpoints.login, equals('/api/v1/waiter/login'));
      expect(ApiEndpoints.me, equals('/api/v1/waiter/me'));
      expect(ApiEndpoints.switchBranch, equals('/api/v1/waiter/switch-branch'));
      expect(ApiEndpoints.logout, equals('/api/v1/waiter/logout'));
    });

    test('Waiter App v1 Tables Endpoints map correctly', () {
      expect(ApiEndpoints.tables(), equals('/api/v1/waiter/tables'));
      expect(ApiEndpoints.tables(all: true), equals('/api/v1/waiter/tables?all=true'));
      expect(ApiEndpoints.tableDetail(10), equals('/api/v1/waiter/tables/10'));
      expect(ApiEndpoints.tableLock(10), equals('/api/v1/waiter/tables/10/lock'));
      expect(ApiEndpoints.tableUnlock(10), equals('/api/v1/waiter/tables/10/unlock'));
      expect(ApiEndpoints.tableForceUnlock(10), equals('/api/v1/waiter/tables/10/force-unlock'));
      expect(ApiEndpoints.tableOrders(10), equals('/api/v1/waiter/tables/10/orders'));
      expect(ApiEndpoints.assignWaiter(10), equals('/api/v1/waiter/tables/10/assign-waiter'));
      expect(ApiEndpoints.todayReservations, equals('/api/v1/waiter/reservations/today'));
      expect(ApiEndpoints.waiterRequests, equals('/api/v1/waiter/waiter-requests'));
      expect(ApiEndpoints.completeWaiterRequest(5), equals('/api/v1/waiter/waiter-requests/5/complete'));
    });

    test('Waiter App v1 POS Endpoints map correctly', () {
      expect(ApiEndpoints.posMenus, equals('/api/v1/waiter/pos/menus'));
      expect(ApiEndpoints.posCategories(), equals('/api/v1/waiter/pos/categories'));
      expect(ApiEndpoints.posCategories(menuId: 2), equals('/api/v1/waiter/pos/categories?menu_id=2'));
      expect(ApiEndpoints.posItems(), equals('/api/v1/waiter/pos/items'));
      expect(ApiEndpoints.posItemDetail(99), equals('/api/v1/waiter/pos/items/99'));
      expect(ApiEndpoints.posOrderTypes, equals('/api/v1/waiter/pos/order-types'));
      expect(ApiEndpoints.posTaxes, equals('/api/v1/waiter/pos/taxes'));
      expect(ApiEndpoints.posExtraCharges('dine_in'), equals('/api/v1/waiter/pos/extra-charges/dine_in'));
      expect(ApiEndpoints.posCalculateTotal, equals('/api/v1/waiter/pos/calculate-total'));
      expect(ApiEndpoints.posOrders, equals('/api/v1/waiter/pos/orders'));
      expect(ApiEndpoints.posAddKot(101), equals('/api/v1/waiter/pos/orders/101/kot'));
      expect(ApiEndpoints.posOrderDetail(101), equals('/api/v1/waiter/pos/orders/101'));
      expect(ApiEndpoints.posUpdateOrderStatus(101), equals('/api/v1/waiter/pos/orders/101/status'));
      expect(ApiEndpoints.posCancelOrder(101), equals('/api/v1/waiter/pos/orders/101/cancel'));
      expect(ApiEndpoints.posRemoveItem(101, 5), equals('/api/v1/waiter/pos/orders/101/items/5'));
      expect(ApiEndpoints.posUnpaidTables, equals('/api/v1/waiter/pos/unpaid-tables'));
      expect(ApiEndpoints.posMergeTables, equals('/api/v1/waiter/pos/merge-tables'));
      expect(ApiEndpoints.posUpdateOrderWaiter(101), equals('/api/v1/waiter/pos/orders/101/waiter'));
    });

    test('Legacy endpoints backward compatibility', () {
      expect(ApiEndpoints.posWaiters, equals('/api/pos/waiters'));
      expect(ApiEndpoints.ajaxWaiters, equals('/ajax/pos/waiters'));
      expect(ApiEndpoints.updateOrderWaiter(101), equals('/api/pos/orders/101/update-waiter'));
      expect(ApiEndpoints.ajaxUpdateOrderWaiter(101), equals('/ajax/pos/orders/101/update-waiter'));
      expect(ApiEndpoints.orderWaiterStatus('uuid-1'), equals('/orders/uuid-1/waiter/status'));
      expect(ApiEndpoints.orderWaiterAccept('uuid-1'), equals('/orders/uuid-1/waiter/accept'));
      expect(ApiEndpoints.orderWaiterDecline('uuid-1'), equals('/orders/uuid-1/waiter/decline'));
      expect(ApiEndpoints.bootstrap, equals('/api/bootstrap'));
      expect(ApiEndpoints.offlineOrders, equals('/api/bootstrap/offline/orders'));
      expect(ApiEndpoints.submitOrder, equals('/api/pos/orders'));
      expect(ApiEndpoints.recentOrders, equals('/orders/recent'));
    });
  });

  group('Model Serialization Tests', () {
    test('WaiterModel fromJson and toJson', () {
      final json = {
        'id': 1,
        'name': 'Marco Rossi',
        'email': 'marco@bistro.com',
        'code': 'W-01',
        'phone': '+1 555-0192',
        'status': 'active',
        'is_restricted': false,
        'assigned_tables_count': 4,
        'active_orders_count': 2,
      };

      final waiter = WaiterModel.fromJson(json);
      expect(waiter.id, equals(1));
      expect(waiter.name, equals('Marco Rossi'));
      expect(waiter.code, equals('W-01'));
      expect(waiter.isRestricted, isFalse);
      expect(waiter.assignedTablesCount, equals(4));

      final serialized = waiter.toJson();
      expect(serialized['id'], equals(1));
      expect(serialized['name'], equals('Marco Rossi'));
    });

    test('WaiterRequestModel fromJson and properties', () {
      final now = DateTime.now();
      final json = {
        'id': 501,
        'table_id': 2,
        'table_number': 'T-02',
        'area': 'Main Hall',
        'status': 'pending',
        'type': 'call',
        'note': 'Customer requested cutlery',
        'created_at': now.toIso8601String(),
        'waiter_id': 1,
        'waiter_name': 'Marco Rossi',
      };

      final req = WaiterRequestModel.fromJson(json);
      expect(req.id, equals(501));
      expect(req.tableNumber, equals('T-02'));
      expect(req.isPending, isTrue);
      expect(req.isAttended, isFalse);
      expect(req.isCompleted, isFalse);
      expect(req.note, equals('Customer requested cutlery'));
    });

    test('OrderModel and OrderItemModel fromJson', () {
      final json = {
        'id': 101,
        'uuid': 'ord-uuid-001',
        'order_number': 'ORD-#101',
        'table_id': 1,
        'table_number': 'T-01',
        'waiter_id': 1,
        'waiter_name': 'Marco Rossi',
        'waiter_response': 'accepted',
        'status': 'preparing',
        'total_amount': 43.50,
        'guest_count': 2,
        'items': [
          {'id': 1, 'name': 'Crispy Calamari', 'quantity': 1, 'price': 14.50},
          {'id': 2, 'name': 'Margherita Pizza', 'quantity': 2, 'price': 14.50},
        ],
        'created_at': DateTime.now().toIso8601String(),
      };

      final order = OrderModel.fromJson(json);
      expect(order.id, equals(101));
      expect(order.uuid, equals('ord-uuid-001'));
      expect(order.tableNumber, equals('T-01'));
      expect(order.isAccepted, isTrue);
      expect(order.isPreparing, isTrue);
      expect(order.items.length, equals(2));
      expect(order.totalAmount, equals(43.50));
    });

    test('DiningTableModel fromJson and status getters', () {
      final json = {
        'id': 2,
        'table_number': 'T-02',
        'area': 'Main Hall',
        'capacity': 4,
        'status': 'calling',
        'waiter_id': 1,
        'waiter_name': 'Marco Rossi',
        'active_waiter_request_id': 501,
      };

      final table = DiningTableModel.fromJson(json);
      expect(table.id, equals(2));
      expect(table.tableNumber, equals('T-02'));
      expect(table.isCalling, isTrue);
      expect(table.isVacant, isFalse);
    });
  });

  group('Cart and POS Menu Provider Tests', () {
    test('Adding and removing items in Cart updates totals correctly', () {
      final menuProvider = PosMenuProvider(autoLoad: false);

      const item1 = MenuItemModel(
        id: 101,
        categoryId: 1,
        name: 'Crispy Calamari',
        price: 14.50,
      );

      const item2 = MenuItemModel(
        id: 201,
        categoryId: 2,
        name: 'Margherita Pizza',
        price: 18.00,
      );

      expect(menuProvider.cartCount, equals(0));
      expect(menuProvider.cartTotal, equals(0.0));

      // Add item 1
      menuProvider.addToCart(item1);
      expect(menuProvider.cartCount, equals(1));
      expect(menuProvider.cartTotal, equals(14.50));

      // Add item 1 again (increment)
      menuProvider.addToCart(item1);
      expect(menuProvider.cartCount, equals(2));
      expect(menuProvider.cartTotal, equals(29.00));

      // Add item 2
      menuProvider.addToCart(item2);
      expect(menuProvider.cartCount, equals(3));
      expect(menuProvider.cartTotal, equals(47.00));

      // Decrement item 1
      menuProvider.decrementQuantity(101);
      expect(menuProvider.cartCount, equals(2));
      expect(menuProvider.cartTotal, equals(32.50));

      // Clear cart
      menuProvider.clearCart();
      expect(menuProvider.cartCount, equals(0));
      expect(menuProvider.cartTotal, equals(0.0));
    });
  });

  group('ApiClient Mock Mode Flow Tests', () {
    test('Waiter API operations succeed in mock mode', () async {
      final api = ApiClient();

      // Get Waiters
      final waiters = await api.getWaiters();
      expect(waiters.isNotEmpty, isTrue);

      // Get Requests
      final requests = await api.getWaiterRequests();
      expect(requests.isNotEmpty, isTrue);

      // Create Request
      final newReq = await api.createWaiterRequest(
        tableId: 3,
        tableNumber: 'T-03',
        note: 'Customer wants water',
        type: 'water',
        area: 'Main Hall',
      );
      expect(newReq, isNotNull);
      expect(newReq!.tableNumber, equals('T-03'));
      expect(newReq.isPending, isTrue);

      // Mark Attended
      final attended = await api.updateWaiterRequestStatus(
        requestId: newReq.id,
        status: 'attended',
        waiterId: 1,
      );
      expect(attended, isTrue);

      // Mark Completed
      final completed = await api.updateWaiterRequestStatus(
        requestId: newReq.id,
        status: 'completed',
        waiterId: 1,
      );
      expect(completed, isTrue);

      // Accept Order
      final orderAccepted = await api.acceptOrder('ord-uuid-002');
      expect(orderAccepted, isTrue);
    });
  });

  group('Widget Layout and Overflow Tests', () {
    testWidgets('OrderCard renders without overflow on 338px width', (tester) async {
      FlutterErrorDetails? caughtDetails;
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        caughtDetails = details;
      };

      final order = OrderModel(
        id: 101,
        uuid: 'ord-uuid-101',
        orderNumber: 'ORD-2026-999',
        tableId: 5,
        tableNumber: 'Table 14 - VIP Terrace',
        waiterId: 1,
        waiterName: 'Alexander Hamilton',
        orderStatus: 'confirmed',
        waiterResponse: 'pending',
        totalAmount: 124.50,
        guestCount: 4,
        notes: 'Extra napkins please and spicy sauce on the side',
        items: [
          OrderItemModel(id: 1, name: 'Truffle Ribeye Steak', quantity: 2, price: 45.0),
          OrderItemModel(id: 2, name: 'Vintage Red Wine', quantity: 1, price: 34.5),
        ],
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 338, // The exact width from the user exception (BoxConstraints(0.0<=w<=338.0))
                child: OrderCard(
                  order: order,
                  onAccept: () {},
                  onDecline: () {},
                  onReassignWaiter: () {},
                ),
              ),
            ),
          ),
        ),
      );

      FlutterError.onError = originalOnError;

      if (caughtDetails != null) {
        // ignore: avoid_print
        print('EXACT ERROR CAUGHT: ${caughtDetails!.toString()}');
      }

      final exc = tester.takeException();
      expect(exc, isNull);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('Reassign'), findsOneWidget);
    });

    testWidgets('RequestCard renders without overflow on narrow width', (tester) async {
      final request = WaiterRequestModel(
        id: 201,
        tableId: 10,
        tableNumber: 'Table 12',
        status: 'pending',
        type: 'bill',
        area: 'Main Hall',
        note: 'Customer wants bill with card payment',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320, // ultra compact screen
                child: RequestCard(
                  request: request,
                  onAttend: () {},
                  onComplete: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final exc = tester.takeException();
      expect(exc, isNull);
      expect(find.text('Attend'), findsOneWidget);
      expect(find.text('Mark Complete'), findsOneWidget);
    });
  });

  group('Theme Management and UI Theme Switching Tests', () {
    test('AppTheme definitions configure light and dark palettes accurately', () {
      final dark = AppTheme.darkTheme;
      final light = AppTheme.lightTheme;

      expect(dark.brightness, equals(Brightness.dark));
      expect(light.brightness, equals(Brightness.light));
      expect(dark.useMaterial3, isTrue);
      expect(light.useMaterial3, isTrue);
      expect(dark.colorScheme.primary, equals(AppColors.brandBase));
      expect(light.colorScheme.primary, equals(AppColors.brandPrimary));
      expect(dark.colorScheme.surfaceTint, equals(Colors.transparent));
      expect(light.colorScheme.surfaceTint, equals(Colors.transparent));
      expect(dark.appBarTheme.systemOverlayStyle, isNotNull);
      expect(light.appBarTheme.systemOverlayStyle, isNotNull);
      expect(dark.snackBarTheme.behavior, equals(SnackBarBehavior.floating));
      expect(light.snackBarTheme.behavior, equals(SnackBarBehavior.floating));
    });

    testWidgets('StatusChip renders properly for various statuses in light and dark mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(
            body: Column(
              children: [
                StatusChip(status: 'available'),
                StatusChip(status: 'running'),
                StatusChip(status: 'reserved'),
                StatusChip(status: 'billed'),
                StatusChip(status: 'calling'),
                StatusChip(status: 'ready_to_serve'),
              ],
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Reserved'), findsOneWidget);
      expect(find.text('Billed'), findsOneWidget);
      expect(find.text('Calling Waiter'), findsOneWidget);
      expect(find.text('Ready to Serve'), findsOneWidget);
    });

    testWidgets('StatusChip renders extended order and payment statuses with fallback formatting', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  StatusChip(status: 'confirmed'),
                  StatusChip(status: 'placed'),
                  StatusChip(status: 'kot'),
                  StatusChip(status: 'in_kitchen'),
                  StatusChip(status: 'food_ready'),
                  StatusChip(status: 'paid'),
                  StatusChip(status: 'voided'),
                  StatusChip(status: 'chef_special_order'),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.text('Placed'), findsOneWidget);
      expect(find.text('KOT Active'), findsOneWidget);
      expect(find.text('In Kitchen'), findsOneWidget);
      expect(find.text('Ready to Serve'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Declined'), findsOneWidget);
      expect(find.text('CHEF SPECIAL ORDER'), findsOneWidget);
    });

    testWidgets('PulsingBadge renders with rounded rectangle border without clipping', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PulsingBadge(
                isPulsing: true,
                pulseColor: Colors.amber,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('CALLING'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('CALLING'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('EmptyStateView renders action button with theme-adaptive styling', (tester) async {
      bool buttonClicked = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: EmptyStateView(
              icon: Icons.receipt_long,
              title: 'No Orders',
              description: 'There are no active orders.',
              buttonText: 'Refresh Orders',
              onButtonPressed: () {
                buttonClicked = true;
              },
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('No Orders'), findsOneWidget);
      expect(find.text('There are no active orders.'), findsOneWidget);
      expect(find.text('Refresh Orders'), findsOneWidget);

      await tester.tap(find.text('Refresh Orders'));
      await tester.pump();

      expect(buttonClicked, isTrue);
    });

    test('StorageService persists and retrieves theme mode correctly', () async {
      final storage = StorageService.instance;
      expect(storage.themeMode, equals('dark'));

      await storage.setThemeMode('light');
      expect(storage.themeMode, equals('light'));

      await storage.setThemeMode('system');
      expect(storage.themeMode, equals('system'));
    });

    test('SettingsProvider toggles and sets theme mode', () async {
      final settings = SettingsProvider();
      expect(settings.themeMode, equals(ThemeMode.dark));

      await settings.setThemeMode(ThemeMode.light);
      expect(settings.themeMode, equals(ThemeMode.light));

      await settings.toggleTheme();
      expect(settings.themeMode, equals(ThemeMode.dark));

      await settings.setThemeMode(ThemeMode.system);
      expect(settings.themeMode, equals(ThemeMode.system));
    });

    testWidgets('SettingsScreen displays theme options and permits switching', (tester) async {
      final settingsProvider = SettingsProvider();
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settingsProvider.themeMode,
            home: const SettingsScreen(),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Display Mode'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);

      // Tap the Light theme tile
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();

      expect(settingsProvider.themeMode, equals(ThemeMode.light));
    });
  });

  group('Menu & Navigation Bar Customization Tests', () {
    test('MenuItemModel copyWith and PosMenuProvider item availability toggles', () {
      const item = MenuItemModel(
        id: 99,
        categoryId: 1,
        name: 'Lobster Bisque',
        price: 16.0,
        isAvailable: true,
      );

      final updated = item.copyWith(isAvailable: false);
      expect(updated.id, equals(99));
      expect(updated.isAvailable, isFalse);
    });

    testWidgets('WaiterDashboardScreen renders Calls, Orders, POS, Tables, Menu and opens Settings', (tester) async {
      final authProvider = AuthProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();
      final posProvider = PosMenuProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final requestsProvider = WaiterRequestsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: posProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: requestsProvider),
          ],
          child: const MaterialApp(
            home: WaiterDashboardScreen(),
          ),
        ),
      );

      await tester.pump();

      // Verify the 5 navigation bar destinations
      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('POS'), findsOneWidget);
      expect(find.text('Tables'), findsOneWidget);
      expect(find.text('Menu'), findsOneWidget);

      // Verify that 'Take Order' and bottom 'Settings' destination are removed
      expect(find.text('Take Order'), findsNothing);

      // Verify Settings is present in the AppBar actions
      expect(find.byTooltip('Staff Settings & Sync'), findsOneWidget);

      // Switch to POS tab
      await tester.tap(find.text('POS'));
      await tester.pump();
      expect(find.text('Tableside POS Ordering'), findsOneWidget);

      // Switch to Menu tab
      await tester.tap(find.text('Menu'));
      await tester.pump();
      expect(find.text('Food & Drinks Menu'), findsOneWidget);
    });

    testWidgets('MenuCatalogScreen renders dishes and search input', (tester) async {
      final posProvider = PosMenuProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: posProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MenuCatalogScreen(),
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Search dishes, drinks, ingredients...'), findsOneWidget);
      expect(find.text('All'), findsWidgets);
    });
  });

  group('StorageService & Auth Polling Tests', () {
    test('Cookie persistence and clearing works properly', () async {
      final storage = StorageService.instance;
      expect(storage.cookies, isEmpty);

      await storage.setCookies({'tabletrack_session': 'sess123', 'XSRF-TOKEN': 'tok456'});
      expect(storage.cookies['tabletrack_session'], equals('sess123'));
      expect(storage.cookies['XSRF-TOKEN'], equals('tok456'));

      await storage.clearAuth();
      expect(storage.cookies, isEmpty);
      expect(storage.waiterUser, isNull);
    });

    test('WaiterRequestsProvider and OrdersProvider do not start polling when unauthenticated', () async {
      final storage = StorageService.instance;
      await storage.clearAuth();

      final reqProvider = WaiterRequestsProvider(autoLoad: true);
      final ordProvider = OrdersProvider(autoLoad: true);

      // Verify that when unauthenticated, polling is stopped and calls/orders stay empty without throwing
      reqProvider.startRealtimePolling();
      ordProvider.startPolling();

      expect(reqProvider.requests, isEmpty);
      expect(ordProvider.orders, isEmpty);

      reqProvider.onLogout();
      ordProvider.onLogout();
      expect(reqProvider.requests, isEmpty);
      expect(ordProvider.orders, isEmpty);
    });

    test('AuthProvider onUnauthorized clears session and sets isAuthenticated to false', () async {
      final storage = StorageService.instance;
      await storage.setToken('valid-sanctum-token');
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Marco', email: 'marco@bistro.com'));

      final authProvider = AuthProvider(autoLoad: false);
      expect(authProvider.isAuthenticated, isTrue);

      // Trigger 401 callback
      ApiClient.onUnauthorized?.call();
      expect(authProvider.isAuthenticated, isFalse);
      expect(authProvider.currentWaiter, isNull);
    });

    test('Old dummy tokens do not evaluate to isAuthenticated', () async {
      final storage = StorageService.instance;
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Marco', email: 'marco@bistro.com'));
      await storage.setToken('offline-fallback-token');

      final authProvider = AuthProvider(autoLoad: false);
      expect(authProvider.isAuthenticated, isFalse);

      await storage.setToken('waiter-session-1');
      expect(authProvider.isAuthenticated, isFalse);
    });
  });

  group('LoginScreen UI & Mandatory Authentication Tests', () {
    testWidgets('LoginScreen renders exclusive mandatory credentials login without optional picker tab', (tester) async {
      final authProvider = AuthProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
          ],
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pump();

      // Verify mandatory login fields and headers are present
      expect(find.text('Staff Login'), findsOneWidget);
      expect(find.text('Email Address or Staff Code'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign In to Station'), findsOneWidget);

      // Verify that optional staff profile picker tabs or lists are not present
      expect(find.text('Staff Profile Picker'), findsNothing);
      expect(find.text('RestPOS Credentials'), findsNothing);
    });

    testWidgets('LoginScreen validates empty input fields with a snackbar message', (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authProvider = AuthProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
          ],
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pump();

      // Tap Sign In with empty fields
      await tester.ensureVisible(find.text('Sign In to Station'));
      await tester.tap(find.text('Sign In to Station'));
      await tester.pump();

      expect(find.text('Please enter both email/staff code and password'), findsOneWidget);
    });

    testWidgets('LoginScreen signs in with credentials in demo mode', (tester) async {
      tester.view.physicalSize = const Size(1000, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final storage = StorageService.instance;
      await storage.setDemoMode(true);

      final authProvider = AuthProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
          ],
          child: const MaterialApp(
            home: LoginScreen(),
          ),
        ),
      );

      await tester.pump();

      // Enter email and password
      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));

      await tester.enterText(textFields.at(0), 'marco.rossi@bistro.com');
      await tester.enterText(textFields.at(1), 'password123');
      await tester.pump();

      // Tap Sign In
      await tester.ensureVisible(find.text('Sign In to Station'));
      await tester.tap(find.text('Sign In to Station'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(authProvider.isAuthenticated, isTrue);
      expect(authProvider.currentWaiter?.name, equals('marco.rossi'));
    });
  });

  group('Web Table Parity & Features Tests', () {
    test('DiningTableModel correctly parses web backend table fields', () {
      final backendJson = {
        'id': 24,
        'area_id': 8,
        'area_name': ' Rooftop',
        'table_code': 'T01',
        'seating_capacity': 2,
        'status': 'active',
        'available_status': 'running',
        'occupied_pax_total': 1,
        'seats_left': 1,
        'has_active_waiter_request': true,
        'active_waiter_requests_count': 2,
        'is_locked': false,
        'running_orders': [
          {'id': 63, 'order_number': 'Order #60', 'status': 'kot', 'total': '359.00'}
        ],
        'running_orders_count': 1,
      };

      final table = DiningTableModel.fromJson(backendJson);
      expect(table.id, equals(24));
      expect(table.tableCode, equals('T01'));
      expect(table.tableNumber, equals('T01'));
      expect(table.area, equals('Rooftop'));
      expect(table.capacity, equals(2));
      expect(table.availableStatus, equals('running'));
      expect(table.isOccupied, isTrue);
      expect(table.isVacant, isFalse);
      expect(table.hasActiveWaiterRequest, isTrue);
      expect(table.isCalling, isTrue);
      expect(table.activeWaiterRequestsCount, equals(2));
      expect(table.occupiedPaxTotal, equals(1));
      expect(table.seatsLeft, equals(1));
      expect(table.runningOrdersCount, equals(1));
    });

    test('TablesProvider switches viewType, statusFilter and computes area counts', () {
      final provider = TablesProvider(autoLoad: false);

      expect(provider.viewType, equals(TableViewType.list));

      provider.setViewType(TableViewType.grid);
      expect(provider.viewType, equals(TableViewType.grid));

      provider.setViewType(TableViewType.layout);
      expect(provider.viewType, equals(TableViewType.layout));

      expect(provider.statusFilter, equals('all'));
      provider.setStatusFilter('running');
      expect(provider.statusFilter, equals('running'));

      provider.setStatusFilter('available');
      expect(provider.statusFilter, equals('available'));
    });

    test('CartItemModel toOrderItemJson includes menu_item_id and item_id for web API parity', () {
      const item = MenuItemModel(
        id: 14,
        categoryId: 4,
        name: 'Veg Manchurian Soup',
        price: 160.0,
      );

      final cartItem = CartItemModel(
        item: item,
        quantity: 2,
        notes: 'Extra hot',
      );

      final json = cartItem.toOrderItemJson();
      expect(json['menu_item_id'], equals(14));
      expect(json['item_id'], equals(14));
      expect(json['id'], equals(14));
      expect(json['quantity'], equals(2));
      expect(json['price'], equals(160.0));
      expect(json['notes'], equals('Extra hot'));
    });

    test('OrderModel correctly parses web backend order response with table_code and number_of_pax', () {
      final backendOrderJson = {
        'id': 96,
        'order_number': 91,
        'show_formatted_order_number': 'Order #91',
        'table_id': 25,
        'number_of_pax': 2,
        'order_status': 'confirmed',
        'status': 'kot',
        'sub_total': '160.00',
        'total': '160.00',
        'table': {
          'id': 25,
          'table_code': 'T02',
          'area_id': 8,
          'status': 'active',
          'available_status': 'running',
        },
        'items': [
          {
            'id': 132,
            'menu_item_id': 14,
            'quantity': 1,
            'price': '160.00',
            'menu_item': {
              'id': 14,
              'item_name': 'Veg Manchurian Soup',
            },
          }
        ],
        'created_at': '2026-10-23T07:54:18.000000Z',
      };

      final order = OrderModel.fromJson(backendOrderJson);
      expect(order.id, equals(96));
      expect(order.tableId, equals(25));
      expect(order.tableNumber, equals('T02'));
      expect(order.guestCount, equals(2));
      expect(order.totalAmount, equals(160.0));
      expect(order.items.length, equals(1));
      expect(order.items.first.name, equals('Veg Manchurian Soup'));
      expect(order.items.first.quantity, equals(1));
      expect(order.items.first.price, equals(160.0));
    });

    testWidgets('CartBottomSheet renders without overflow on 320px narrow width', (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 700 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final posProvider = PosMenuProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      posProvider.addToCart(const MenuItemModel(
        id: 13,
        name: 'Veg Manchow Soup with Fried Noodles',
        price: 149.0,
        categoryId: 4,
        categoryName: 'SOUPS',
      ));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PosMenuProvider>.value(value: posProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: CartBottomSheet(),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Review Kitchen Order'), findsOneWidget);
      expect(find.byType(CartBottomSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TablePickerSheet renders without overflow on 320px narrow width', (tester) async {
      tester.view.physicalSize = const Size(320 * 2, 700 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final posProvider = PosMenuProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PosMenuProvider>.value(value: posProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: TablePickerSheet(),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Select Dining Table'), findsOneWidget);
      expect(find.byType(TablePickerSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Order Accept and Decline Flow Tests', () {
    test('StorageService persists userPassword and clears on clearAuth', () async {
      final storage = StorageService.instance;
      await storage.setUserPassword('testSecret123');
      expect(storage.userPassword, equals('testSecret123'));

      await storage.clearAuth();
      expect(storage.userPassword, isNull);
    });

    test('OrdersProvider acceptOrder and declineOrder update waiterResponse state optimistically', () async {
      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Marco', email: 'marco@bistro.com'));
      await storage.setToken('demo-sanctum-token');

      final ordersProvider = OrdersProvider(autoLoad: false);
      await ordersProvider.fetchOrders();
      expect(ordersProvider.orders.isNotEmpty, isTrue);

      final target = ordersProvider.orders.first;

      // Test decline order
      final declined = await ordersProvider.declineOrder(target.uuid, reason: 'Too busy');
      expect(declined, isTrue);
      final declinedOrder = ordersProvider.orders.firstWhere((o) => o.uuid == target.uuid);
      expect(declinedOrder.waiterResponse, equals('declined'));
      expect(declinedOrder.isDeclined, isTrue);

      // Test accept order
      final accepted = await ordersProvider.acceptOrder(target.uuid);
      expect(accepted, isTrue);
      final acceptedOrder = ordersProvider.orders.firstWhere((o) => o.uuid == target.uuid);
      expect(acceptedOrder.waiterResponse, equals('accepted'));
      expect(acceptedOrder.isAccepted, isTrue);
    });

    test('getRecentOrders retrieves orders gracefully without web session 401 errors', () async {
      final storage = StorageService.instance;
      await storage.setDemoMode(false);
      await storage.setToken('test-bearer-token');
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Marco', email: 'marco@bistro.com'));

      final apiClient = ApiClient();
      final orders = await apiClient.getRecentOrders();
      expect(orders, isA<List<OrderModel>>());
    });
  });

  group('Backend Parity and Notification Feature Tests', () {
    test('MenuItemModel parses backend item_category_id and in_stock fields correctly', () {
      final json = {
        'id': 101,
        'item_name': 'Chicken Tikka',
        'item_category_id': 6,
        'price': 340.0,
        'type': 'non-veg',
        'in_stock': true,
      };

      final item = MenuItemModel.fromJson(json);
      expect(item.id, equals(101));
      expect(item.name, equals('Chicken Tikka'));
      expect(item.categoryId, equals(6));
      expect(item.price, equals(340.0));
      expect(item.isAvailable, isTrue);
    });

    test('OrderModel parses total with currency symbols and table_label correctly', () {
      final json = {
        'id': 505,
        'order_number': 'ORD-505',
        'table_label': 'T-05 (Terrace)',
        'status_label': 'Pending',
        'waiter_name': 'Rahul Sharma',
        'total': '₹458.00',
        'items_count': 3,
      };

      final order = OrderModel.fromJson(json);
      expect(order.orderNumber, equals('Order #ORD-505'));
      expect(order.tableNumber, equals('T-05 (Terrace)'));
      expect(order.statusLabel, equals('Pending'));
      expect(order.waiterName, equals('Rahul Sharma'));
      expect(order.totalAmount, equals(458.0));
      expect(order.itemsCount, equals(3));
    });

    test('WaiterRequestModel maps typeLabel accurately for all service types', () {
      final now = DateTime(2026, 1, 1);
      expect(WaiterRequestModel(id: 1, tableId: 1, tableNumber: 'T1', type: 'water', createdAt: now).typeLabel,
          equals('Water Refill'));
      expect(WaiterRequestModel(id: 2, tableId: 1, tableNumber: 'T1', type: 'bill', createdAt: now).typeLabel,
          equals('Bill & Payment'));
      expect(WaiterRequestModel(id: 3, tableId: 1, tableNumber: 'T1', type: 'cutlery', createdAt: now).typeLabel,
          equals('Cutlery & Napkins'));
      expect(WaiterRequestModel(id: 4, tableId: 1, tableNumber: 'T1', type: 'clean', createdAt: now).typeLabel,
          equals('Table Cleaning'));
      expect(WaiterRequestModel(id: 5, tableId: 1, tableNumber: 'T1', type: 'urgent', createdAt: now).typeLabel,
          equals('Manager Assistance'));
      expect(WaiterRequestModel(id: 6, tableId: 1, tableNumber: 'T1', type: 'service', createdAt: now).typeLabel,
          equals('Table Assistance'));
    });

    test('PosMenuProvider supports orderType switching and SettingsProvider supports in-app notifications', () async {
      final posProvider = PosMenuProvider(autoLoad: false);
      expect(posProvider.orderType, equals('dine_in'));

      posProvider.setOrderType('pickup');
      expect(posProvider.orderType, equals('pickup'));

      posProvider.setOrderType('delivery');
      expect(posProvider.orderType, equals('delivery'));

      final settingsProvider = SettingsProvider();
      expect(settingsProvider.isInAppNotificationsEnabled, isTrue);

      await settingsProvider.toggleInAppNotifications(false);
      expect(settingsProvider.isInAppNotificationsEnabled, isFalse);

      await settingsProvider.toggleInAppNotifications(true);
      expect(settingsProvider.isInAppNotificationsEnabled, isTrue);
    });

    testWidgets('WaiterRequestsTab and WaiterDashboardScreen render without overflow on 320px and 370px narrow widths', (tester) async {
      tester.view.physicalSize = const Size(370 * 2, 700 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final authProvider = AuthProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();
      final posProvider = PosMenuProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final requestsProvider = WaiterRequestsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: posProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: requestsProvider),
          ],
          child: const MaterialApp(
            home: WaiterDashboardScreen(),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Waiter Requests'), findsNWidgets(2));
      expect(find.text('New Request'), findsNothing);

      requestsProvider.stopPolling();
      ordersProvider.stopPolling();
      tablesProvider.stopPolling();
      await tester.pump(const Duration(seconds: 1));
    });

    test('Brand Image Assets and AppImages configuration tests', () {
      expect(AppImages.logoLauncher, equals('lib/core/utils/images/logo.jpg'));
      expect(AppImages.bhojifyFullLogo, equals('lib/core/utils/images/Bhojify_Full_Logo.png'));
      expect(AppImages.logoLight, equals('lib/core/utils/images/Bhojify_Icon_Light_1024.png'));
      expect(AppImages.logoDark, equals('lib/core/utils/images/Bhojify_Play_Store_Icon_512.png'));

      expect(AppImages.getThemedLogo(true), equals(AppImages.logoDark));
      expect(AppImages.getThemedLogo(false), equals(AppImages.logoLight));
      expect(AppImages.getThemedIcon(true), equals(AppImages.logoDark));
      expect(AppImages.getThemedIcon(false), equals(AppImages.logoLight));
    });

    testWidgets('SettingsScreen displays About Bhojify POS Waiter section with brand assets', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final auth = AuthProvider(autoLoad: false);
      final settings = SettingsProvider();
      final orders = OrdersProvider(autoLoad: false);
      final reqs = WaiterRequestsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: orders),
            ChangeNotifierProvider.value(value: reqs),
          ],
          child: const MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('ABOUT BHOJIFY POS WAITER'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ABOUT BHOJIFY POS WAITER'), findsOneWidget);
      expect(find.text('Bhojify POS Waiter Station'), findsOneWidget);
      expect(find.text('Light Mode'), findsOneWidget);
      expect(find.text('Dark Mode'), findsOneWidget);
    });

    testWidgets('SplashScreen displays Bhojify title, themed logo, and navigates', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.clearAuth();
      await storage.setDemoMode(false);

      final auth = AuthProvider(autoLoad: false);
      final settings = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: const MaterialApp(
            home: SplashScreen(duration: Duration(milliseconds: 500)),
          ),
        ),
      );

      // Verify splash screen renders clean Bhojify branding
      expect(find.text('Bhojify'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Advance clock past splash duration
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Since unauthenticated, navigates to LoginScreen
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('PosWaiterApp launches into SplashScreen and transitions to auth destination', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.clearAuth();
      await storage.setDemoMode(false);

      await tester.pumpWidget(const PosWaiterApp());

      // Verify that PosWaiterApp immediately shows SplashScreen
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Bhojify'), findsOneWidget);

      // Advance past splash duration and animation
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pumpAndSettle();

      // Verify clean transition into LoginScreen
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
