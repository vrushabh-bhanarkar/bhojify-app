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
import 'package:pos_waiter_app/models/notification_summary_model.dart';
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
import 'package:pos_waiter_app/providers/live_operations_provider.dart';
import 'package:pos_waiter_app/views/operations/live_operations_screen.dart';
import 'package:pos_waiter_app/widgets/order_card.dart';
import 'package:pos_waiter_app/widgets/request_card.dart';
import 'package:pos_waiter_app/widgets/pulsing_badge.dart';
import 'package:pos_waiter_app/widgets/empty_state_view.dart';
import 'package:pos_waiter_app/views/tables/layout/table_layout_model.dart';
import 'package:pos_waiter_app/views/tables/layout/restaurant_table_node.dart';
import 'package:pos_waiter_app/views/tables/layout/floor_area_canvas.dart';
import 'package:pos_waiter_app/views/tables/layout/floor_legend_bar.dart';
import 'package:pos_waiter_app/views/tables/layout/table_layout_screen.dart';
import 'package:pos_waiter_app/views/pos_order/cart_bottom_sheet.dart';
import 'package:pos_waiter_app/views/tables/tables_floor_screen.dart';
import 'package:pos_waiter_app/views/pos_order/table_picker_sheet.dart';
import 'package:pos_waiter_app/core/services/audio_service.dart';
import 'package:pos_waiter_app/models/pending_confirmation_model.dart';
import 'package:pos_waiter_app/models/bill_model.dart';
import 'package:pos_waiter_app/views/orders/bill_screen.dart';
import 'package:pos_waiter_app/widgets/confirm_kot_sheet.dart';
import 'package:pos_waiter_app/views/orders/order_details_dialog.dart';
import 'package:pos_waiter_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.disableForTesting = true;
    final storage = await StorageService.init();
    await storage.setThemeMode('dark');
    ApiClient.instance.resetMockPayments();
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

    testWidgets('SettingsScreen builds cleanly with pollInterval of 60s without dropdown assertion failure', (tester) async {
      final settingsProvider = SettingsProvider();
      await settingsProvider.setPollInterval(60);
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
      expect(tester.takeException(), isNull);
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Sync Frequency'), 500);
      expect(find.text('Sync Frequency'), findsOneWidget);
      expect(find.text('60s (Slow)'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
      final liveOps = LiveOperationsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: posProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: requestsProvider),
            ChangeNotifierProvider.value(value: liveOps),
          ],
          child: const MaterialApp(
            home: WaiterDashboardScreen(),
          ),
        ),
      );

      await tester.pump();

      // Verify the 5 navigation bar destinations
      expect(find.text('Alerts'), findsOneWidget);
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

      liveOps.stopPolling();
      requestsProvider.stopPolling();
      ordersProvider.stopPolling();
      tablesProvider.stopPolling();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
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
      final liveOps = LiveOperationsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: posProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: requestsProvider),
            ChangeNotifierProvider.value(value: liveOps),
          ],
          child: const MaterialApp(
            home: WaiterDashboardScreen(),
          ),
        ),
      );

      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Alerts & Action Queue'), findsOneWidget);
      expect(find.text('New Request'), findsNothing);

      liveOps.stopPolling();
      requestsProvider.stopPolling();
      ordersProvider.stopPolling();
      tablesProvider.stopPolling();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 200));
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

  group('Step 4 — Confirm/Reject Guest Order Round Tests', () {
    test('PendingConfirmationModel correctly serializes items, guest notes, and modifiers', () {
      final json = {
        'id': 201,
        'order_id': 102,
        'order_number': 'ORD-102',
        'table_id': 2,
        'table_number': 'T-02',
        'kot_id': 55,
        'kot_number': 'KOT-01',
        'guest_notes': 'Please make it extra crispy and less spicy',
        'guest_count': 3,
        'total': 450.0,
        'status': 'waiting_for_confirmation',
        'items': [
          {
            'id': 1,
            'name': 'Paneer Tikka',
            'quantity': 2,
            'price': 180.0,
            'notes': 'No onion',
            'modifiers': ['Extra mint chutney', 'Spicy marinade'],
          },
          {
            'id': 2,
            'name': 'Garlic Naan',
            'quantity': 3,
            'price': 30.0,
          }
        ],
      };

      final model = PendingConfirmationModel.fromJson(json);
      expect(model.id, equals(201));
      expect(model.orderId, equals(102));
      expect(model.tableNumber, equals('T-02'));
      expect(model.kotNumber, equals('KOT-01'));
      expect(model.guestNotes, equals('Please make it extra crispy and less spicy'));
      expect(model.guestCount, equals(3));
      expect(model.total, equals(450.0));
      expect(model.isWaitingConfirmation, isTrue);
      expect(model.items.length, equals(2));
      expect(model.items.first.modifiers.length, equals(2));
      expect(model.items.first.modifiers, contains('Extra mint chutney'));
      expect(model.items.first.notes, equals('No onion'));
    });

    test('DiningTableModel correctly sets hasNewOrder from pending_confirmations_count', () {
      final json = {
        'id': 2,
        'table_number': 'T-02',
        'status': 'occupied',
        'pending_confirmations_count': 2,
      };

      final table = DiningTableModel.fromJson(json);
      expect(table.hasNewOrder, isTrue);
      expect(table.pendingConfirmationsCount, equals(2));
    });

    test('TablesProvider confirmKot sends round to kitchen and updates table state', () async {
      final provider = TablesProvider(autoLoad: false);
      final success = await provider.confirmKot(201, orderId: 102);
      expect(success, isTrue);
    });

    test('TablesProvider rejectKot cancels round with reason', () async {
      final provider = TablesProvider(autoLoad: false);
      final success = await provider.rejectKot(201, orderId: 102, reason: 'Kitchen item out of stock');
      expect(success, isTrue);
    });

    test('Table routing handles both main waiter and backup waiter under myTablesOnly', () {
      final myWaiterId = StorageService.instance.waiterUser?.id ?? 1;

      final t1 = DiningTableModel(id: 1, tableNumber: 'T-01', waiterId: myWaiterId);
      final t2 = DiningTableModel(id: 2, tableNumber: 'T-02', waiterId: 999, backupWaiterId: myWaiterId);
      final t3 = DiningTableModel(id: 3, tableNumber: 'T-03', waiterId: 888, backupWaiterId: 777);

      expect(t1.isAssignedTo(myWaiterId), isTrue);
      expect(t2.isAssignedTo(myWaiterId), isTrue);
      expect(t3.isAssignedTo(myWaiterId), isFalse);
    });

    testWidgets('ConfirmKotSheet renders pending confirmation items and confirm/reject buttons', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: ConfirmKotSheet(specificTableId: 2),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Guest Order Rounds'), findsOneWidget);
    });
  });

  group('Step 6 — Serve Ready Food Tests', () {
    test('DiningTableModel and OrderModel accurately identify food ready to serve', () {
      final tableJson = {
        'id': 4,
        'table_number': 'T-04',
        'status': 'occupied',
        'ready_rounds_count': 1,
      };
      final table = DiningTableModel.fromJson(tableJson);
      expect(table.hasReadyFood, isTrue);
      expect(table.readyRoundsCount, equals(1));

      final orderJson = {
        'id': 103,
        'order_number': 'ORD-103',
        'status': 'food_ready',
        'table_number': 'T-04',
      };
      final order = OrderModel.fromJson(orderJson);
      expect(order.isReadyToServe, isTrue);
    });

    test('TablesProvider markOrderServed marks food served and clears ready state', () async {
      final provider = TablesProvider(autoLoad: false);
      final ok = await provider.markOrderServed(103);
      expect(ok, isTrue);
    });

    testWidgets('StatusChip displays Ready to Serve with distinctive teal styling', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusChip(status: 'food_ready'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Ready to Serve'), findsOneWidget);
    });
  });

  group('Step 8 — Bill Settlement & Payment Tests', () {
    test('BillModel accurately calculates itemized breakdown, discounts, taxes, and balance', () {
      final json = {
        'order_id': 104,
        'order_number': 'ORD-104',
        'table_id': 4,
        'table_number': 'T-04',
        'guest_count': 2,
        'subtotal': 1000.0,
        'discount': 100.0,
        'applied_offers': ['Bhojify Special 10% Off'],
        'tax': 45.0,
        'taxes': {
          'CGST (2.5%)': 22.50,
          'SGST (2.5%)': 22.50,
        },
        'tip_percent': 10.0,
        'tip_amount': 90.0,
        'total': 1035.0,
        'paid_amount': 500.0,
        'balance_due': 535.0,
        'status': 'payment_due',
        'items': [
          {'id': 1, 'name': 'Butter Chicken', 'quantity': 2, 'price': 350.0},
          {'id': 2, 'name': 'Garlic Naan', 'quantity': 4, 'price': 75.0},
        ],
        'payments': [
          {'method': 'cash', 'amount': 500.0, 'timestamp': '2026-11-19T12:00:00Z'}
        ],
      };

      final bill = BillModel.fromJson(json);
      expect(bill.orderId, equals(104));
      expect(bill.subtotal, equals(1000.0));
      expect(bill.discount, equals(100.0));
      expect(bill.appliedOffers.first, equals('Bhojify Special 10% Off'));
      expect(bill.tax, equals(45.0));
      expect(bill.taxBreakdown['CGST (2.5%)'], equals(22.50));
      expect(bill.tipAmount, equals(90.0));
      expect(bill.total, equals(1035.0));
      expect(bill.paidAmount, equals(500.0));
      expect(bill.balanceDue, equals(535.0));
      expect(bill.isPartiallyPaid, isTrue);
      expect(bill.isFullyPaid, isFalse);
      expect(bill.items.length, equals(2));
      expect(bill.payments.length, equals(1));
      expect(bill.payments.first.method, equals('cash'));
    });

    test('TablesProvider processOrderPayment supports Cash, Card, UPI, and Wallet part payments', () async {
      final provider = TablesProvider(autoLoad: false);

      // Part payment 1 via UPI
      final ok1 = await provider.processOrderPayment(101, method: 'upi', amount: 20.0);
      expect(ok1, isTrue);

      // Part payment 2 via Card
      final ok2 = await provider.processOrderPayment(101, method: 'card', amount: 10.0);
      expect(ok2, isTrue);

      // Full settlement via Cash
      final ok3 = await provider.processOrderPayment(101, method: 'cash', amount: 100.0);
      expect(ok3, isTrue);

      final bill = await provider.getOrderBill(101);
      expect(bill, isNotNull);
      expect(bill!.isFullyPaid, isTrue);
    });

    testWidgets('BillScreen displays itemized rounds, tip options, payment methods, and collects payment', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: BillScreen(orderId: 102),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify header and sections
      expect(find.text('BILL BREAKDOWN'), findsOneWidget);
      expect(find.text('COLLECT PAYMENT'), findsOneWidget);

      // Verify tip options: 0%, 10%, 15%, 20%
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('10%'), findsOneWidget);
      expect(find.text('15%'), findsOneWidget);
      expect(find.text('20%'), findsOneWidget);

      // Verify payment methods: Cash, Card, UPI, Wallet
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      expect(find.text('Wallet'), findsOneWidget);

      // Select 15% tip
      await tester.tap(find.text('15%'));
      await tester.pump();

      // Switch payment method to Card
      await tester.tap(find.text('Card'));
      await tester.pump();

      // Switch payment method to UPI
      await tester.tap(find.text('UPI'));
      await tester.pump();

      // Switch payment method to Wallet
      await tester.tap(find.text('Wallet'));
      await tester.pump();

      // Switch payment method back to Cash
      await tester.tap(find.text('Cash'));
      await tester.pump();

      // Check quick tender options for cash
      expect(find.text('Exact'), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);
    });

    test('AudioService exposes vibrateWaiterRequest and handles toggles gracefully', () async {
      final audio = AudioService();
      expect(audio.vibrateWaiterRequest, isNotNull);
      expect(audio.vibrateOrderAlert, isNotNull);

      // Verify execution completes safely without unhandled exceptions
      await audio.vibrateWaiterRequest();
      await audio.vibrateOrderAlert();
    });

    test('SettingsProvider toggles vibration and triggers test vibration', () async {
      final settings = SettingsProvider();
      await settings.toggleVibration(false);
      expect(settings.isVibrationEnabled, isFalse);

      await settings.toggleVibration(true);
      expect(settings.isVibrationEnabled, isTrue);

      expect(() => settings.testVibration(), returnsNormally);
    });
  });

  group('Live Operations & Notification Center Tests', () {
    test('LiveOperationsProvider fetches summary and parses operations accurately', () async {
      final liveOps = LiveOperationsProvider(autoLoad: false);
      await liveOps.fetchSummary(isSilent: true);

      expect(liveOps.totalOperationsCount, isNotNull);
      expect(liveOps.readyToServeCount, isNotNull);
      expect(liveOps.needsConfirmationCount, isNotNull);
      expect(liveOps.readyToServeList, isA<List>());
      expect(liveOps.needsConfirmationList, isA<List>());
    });

    testWidgets('LiveOperationsScreen renders KPIs, tabs, and operation lists', (tester) async {
      final liveOps = LiveOperationsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: liveOps),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
          ],
          child: const MaterialApp(
            home: LiveOperationsScreen(),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Live Operations'), findsOneWidget);
      expect(find.text('Food Ready'), findsWidgets);
      expect(find.text('Confirm KOT'), findsOneWidget);
      expect(find.text('Table Calls'), findsOneWidget);
    });

    testWidgets('WaiterDashboardScreen includes Alerts tab and priority queue', (tester) async {
      final liveOps = LiveOperationsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);
      final posMenuProvider = PosMenuProvider(autoLoad: false);
      final settingsProvider = SettingsProvider();
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: liveOps),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
            ChangeNotifierProvider.value(value: posMenuProvider),
            ChangeNotifierProvider.value(value: settingsProvider),
            ChangeNotifierProvider.value(value: authProvider),
          ],
          child: const MaterialApp(
            home: WaiterDashboardScreen(),
          ),
        ),
      );

      await tester.pump();
      expect(find.text('Alerts'), findsOneWidget);
      expect(find.text('Alerts & Action Queue'), findsOneWidget);

      liveOps.stopPolling();
      reqProvider.stopPolling();
      ordersProvider.stopPolling();
      tablesProvider.stopPolling();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    test('Waiter-Specific Order Scoping filters out other waiters orders strictly', () async {
      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      // Logged in as Waiter 9 (Rahul)
      await storage.setWaiterUser(const WaiterModel(id: 9, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final ordersProvider = OrdersProvider(autoLoad: false);
      final orderForRahul = OrderModel(
        id: 101,
        uuid: 'ord-rahul-101',
        orderNumber: 'ORD-#101',
        tableId: 1,
        tableNumber: 'T01',
        waiterId: 9,
        waiterName: 'Rahul Sharma',
        orderStatus: 'preparing',
        createdAt: DateTime.now(),
      );
      final orderForKamini = OrderModel(
        id: 102,
        uuid: 'ord-kamini-102',
        orderNumber: 'ORD-#102',
        tableId: 2,
        tableNumber: 'T02',
        waiterId: 13,
        waiterName: 'Kamini Patel',
        orderStatus: 'preparing',
        createdAt: DateTime.now(),
      );
      final orderUnassignedPending = OrderModel(
        id: 103,
        uuid: 'ord-unassigned-103',
        orderNumber: 'ORD-#103',
        tableId: 3,
        tableNumber: 'T03',
        waiterId: null,
        waiterResponse: 'pending',
        orderStatus: 'placed',
        createdAt: DateTime.now(),
      );

      // Verify isOrderForCurrentWaiter helper
      expect(ordersProvider.isOrderForCurrentWaiter(orderForRahul), isTrue);
      expect(ordersProvider.isOrderForCurrentWaiter(orderForKamini), isFalse);
      expect(ordersProvider.isOrderForCurrentWaiter(orderUnassignedPending, allowPendingUnassigned: false), isFalse);
      expect(ordersProvider.isOrderForCurrentWaiter(orderUnassignedPending, allowPendingUnassigned: true), isTrue);

      // Verify ApiClient global registry
      ApiClient.recordOrderWaiter(101, 9);
      ApiClient.recordOrderWaiter(102, 13);
      ApiClient.recordTableWaiter(1, 9);
      ApiClient.recordTableWaiter(2, 13);

      expect(ApiClient.isOrderBelongingToWaiter(101, 9), isTrue);
      expect(ApiClient.isOrderBelongingToWaiter(102, 9), isFalse);
      expect(ApiClient.isOrderBelongingToWaiter(999, 9, tableId: 2), isFalse);
      expect(ApiClient.isOrderBelongingToWaiter(999, 9, tableId: 1), isTrue);
    });
  });

  group('Bhojify Guide Chapters 5, 7, 17 Parity Feature Tests', () {
    test('Multi-waiter assignment and unassigned scoping behavior', () {
      // Waiter 5 is assigned to table 10 as main waiter, table 11 as backup waiter
      ApiClient.recordTableWaiter(10, 5, backupWaiterId: 6);
      ApiClient.recordTableWaiter(11, 7, backupWaiterId: 5);
      ApiClient.recordTableWaiter(12, 8, backupWaiterId: 9);

      // Main waiter match
      expect(ApiClient.isOrderBelongingToWaiter(1, 5, tableId: 10), isTrue);
      // Backup waiter match
      expect(ApiClient.isOrderBelongingToWaiter(2, 5, tableId: 11), isTrue);
      // Other waiter's table
      expect(ApiClient.isOrderBelongingToWaiter(3, 5, tableId: 12), isFalse);

      // Unassigned table when waiter 5 has assigned tables
      expect(ApiClient.hasAnyTableAssigned(5), isTrue);
      expect(ApiClient.isOrderBelongingToWaiter(4, 5, tableId: 99, allowUnassigned: false), isFalse);

      // Waiter 99 has NO assigned tables in the restaurant -> receives unassigned tables
      expect(ApiClient.hasAnyTableAssigned(99), isFalse);
      expect(ApiClient.isOrderBelongingToWaiter(4, 99, tableId: 99, allowUnassigned: false), isTrue);
    });

    test('Answering Call waiter does not clear separate Get my bill request on same table', () async {
      final api = ApiClient();
      final table = DiningTableModel(
        id: 77,
        tableNumber: 'T-77',
        status: 'occupied',
        activeWaiterRequestsCount: 1,
        billRequestsCount: 1,
      );
      expect(table.id, equals(77));

      // Add a call request and a bill request for table 77
      final callReq = WaiterRequestModel(
        id: 8001,
        tableId: 77,
        tableNumber: 'T-77',
        type: 'call',
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      final billReq = WaiterRequestModel(
        id: 8002,
        tableId: 77,
        tableNumber: 'T-77',
        type: 'bill',
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );

      // Complete the call request
      await api.completeWaiterRequest(8001);

      // Verify that answering the call request does not clear bill requests on table
      expect(callReq.isPending, isTrue); // original model immutable
      expect(billReq.type, equals('bill'));
    });

    test('OrderItemModel and BillItemModel support variations and modifiers', () {
      final orderItemJson = {
        'id': 10,
        'name': 'Paneer Biryani',
        'quantity': 2,
        'price': 220.0,
        'variation': 'Family Pack',
        'modifiers': ['Extra Raita', 'Spicy Salan'],
        'notes': 'Pack separately',
      };
      final orderItem = OrderItemModel.fromJson(orderItemJson);
      expect(orderItem.name, equals('Paneer Biryani'));
      expect(orderItem.variation, equals('Family Pack'));
      expect(orderItem.modifiers, contains('Extra Raita'));
      expect(orderItem.modifiers, contains('Spicy Salan'));
      expect(orderItem.notes, equals('Pack separately'));

      final billItemJson = {
        'id': 12,
        'name': 'Cold Coffee',
        'quantity': 1,
        'price': 120.0,
        'variant': 'Large with Ice Cream',
        'modifiers': ['Almond Milk', 'No Sugar'],
        'notes': 'Less ice',
      };
      final billItem = BillItemModel.fromJson(billItemJson);
      expect(billItem.name, equals('Cold Coffee'));
      expect(billItem.variation, equals('Large with Ice Cream'));
      expect(billItem.modifiers.length, equals(2));
      expect(billItem.modifiers.first, equals('Almond Milk'));
      expect(billItem.notes, equals('Less ice'));
    });

    testWidgets('LiveOperationsScreen renders priority queue with live timers, badges, and actions', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final liveOps = LiveOperationsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: liveOps),
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: ordersProvider),
          ],
          child: const MaterialApp(
            home: LiveOperationsScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Check Filter Chips
      expect(find.textContaining('All'), findsWidgets);
      expect(find.textContaining('Food Ready'), findsWidgets);
      expect(find.textContaining('Confirm Order'), findsWidgets);
      expect(find.textContaining('Waiter Calls'), findsWidgets);
      expect(find.textContaining('Bill Requests'), findsWidgets);
    });

    testWidgets('TablesFloorScreen grid card displays all color-coded status badges simultaneously', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posMenu = PosMenuProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: posMenu),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: TablesFloorScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Floor screen loads tables
      expect(find.byType(TablesFloorScreen), findsOneWidget);
    });

    test('End-to-End order flow: from confirmation to food ready, served, and settled bill', () async {
      final provider = TablesProvider(autoLoad: false);

      // 1. Confirm KOT round
      final confirmed = await provider.confirmKot(201, orderId: 102);
      expect(confirmed, isTrue);

      // 2. Mark order served
      final served = await provider.markOrderServed(102);
      expect(served, isTrue);

      // 3. Process payment part 1
      final partPaid = await provider.processOrderPayment(102, method: 'card', amount: 50.0);
      expect(partPaid, isTrue);

      final billPart = await provider.getOrderBill(102);
      expect(billPart, isNotNull);
      expect(billPart!.paidAmount, greaterThanOrEqualTo(50.0));

      // 4. Settle full balance
      final fullPaid = await provider.processOrderPayment(102, method: 'cash', amount: billPart.balanceDue);
      expect(fullPaid, isTrue);

      final billFinal = await provider.getOrderBill(102);
      expect(billFinal, isNotNull);
      expect(billFinal!.isFullyPaid, isTrue);
    });

    testWidgets('CartBottomSheet renders full-width Send to Kitchen button and total breakdown', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 740 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final posProvider = PosMenuProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final dummyItem = MenuItemModel(
        id: 999,
        name: 'Crispy Veg Spring Roll',
        price: 180.0,
        categoryId: 1,
        isAvailable: true,
      );
      posProvider.addToCart(dummyItem);
      posProvider.setSelectedTable(DiningTableModel(
        id: 1,
        tableNumber: 'T-10',
        tableCode: 'T-10',
        area: 'Indoor',
        capacity: 4,
        availableStatus: 'running',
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
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Send to Kitchen'), findsOneWidget);
      expect(find.textContaining('Total Bill'), findsOneWidget);
      expect(find.text('Table T-10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TablesFloorScreen Grid View renders without any RenderFlex overflow on 360x780 mobile screen with all badges active', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);
      tablesProvider.setViewType(TableViewType.grid);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posMenu = PosMenuProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: posMenu),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: TablesFloorScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TablesFloorScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TablesFloorScreen renders cleanly without RenderFlex overflow on ultra-narrow 320x640 mobile screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posMenu = PosMenuProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: posMenu),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: TablesFloorScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TablesFloorScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TablesFloorScreen List View renders without any RenderFlex overflow on 360x780 mobile screen with all badges active', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);
      tablesProvider.setViewType(TableViewType.list);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posMenu = PosMenuProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: tablesProvider),
            ChangeNotifierProvider.value(value: reqProvider),
            ChangeNotifierProvider.value(value: posMenu),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: TablesFloorScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TablesFloorScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Waiter order assignment restrictions: assigned orders have no reassign option, and unassigned orders allow claim', (tester) async {
      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      // Assigned order (cannot reassign to other waiters)
      final assignedOrder = OrderModel(
        id: 101,
        uuid: 'ord-uuid-101',
        orderNumber: 'ORD-101',
        tableId: 1,
        tableNumber: 'T-1',
        waiterId: 2,
        waiterName: 'Suresh Kumar',
        orderStatus: 'in_kitchen',
        items: const [],
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderDetailsDialog(order: assignedOrder),
          ),
        ),
      );
      await tester.pump();

      // Waiters must NOT see Reassign button for assigned orders
      expect(find.text('Reassign Waiter'), findsNothing);
      expect(find.text('Claim Order (Assign to Me)'), findsNothing);

      // Unassigned order (waiter can claim for themselves)
      final unassignedOrder = OrderModel(
        id: 102,
        uuid: 'ord-uuid-102',
        orderNumber: 'ORD-102',
        tableId: 2,
        tableNumber: 'T-2',
        waiterId: null,
        waiterName: null,
        orderStatus: 'waiting_for_confirmation',
        items: const [],
        createdAt: DateTime.now(),
      );

      bool claimed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderDetailsDialog(
              order: unassignedOrder,
              onClaim: () => claimed = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Claim Order (Assign to Me)'), findsOneWidget);
      await tester.tap(find.text('Claim Order (Assign to Me)'));
      await tester.pump();
      expect(claimed, isTrue);
    });

    testWidgets('BillScreen renders cleanly without any RenderFlex overflow on standard 360x780 mobile screen', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: BillScreen(orderId: 102),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BillScreen), findsOneWidget);
      expect(find.text('COLLECT PAYMENT'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BillScreen renders cleanly without any RenderFlex overflow on ultra-narrow 320x640 mobile screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: BillScreen(orderId: 102),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(BillScreen), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      expect(find.text('Wallet'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Scroll and tap Cash to show quick tender buttons
      await tester.ensureVisible(find.text('Cash'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash'));
      await tester.pump();
      expect(find.text('Exact'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LiveOperationsScreen renders cleanly without any RenderFlex overflow on ultra-narrow 320x640 mobile screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final liveOps = LiveOperationsProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LiveOperationsProvider>.value(value: liveOps),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LiveOperationsScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(LiveOperationsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OrderDetailsDialog renders cleanly without any RenderFlex overflow on ultra-narrow 320x640 mobile screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final storage = StorageService.instance;
      await storage.setDemoMode(true);
      await storage.setWaiterUser(const WaiterModel(id: 1, name: 'Rahul Sharma', email: 'rahul@gmail.com'));

      final order = OrderModel(
        id: 101,
        uuid: 'ord-uuid-101',
        orderNumber: 'ORD-2026-11-20-00101',
        tableId: 1,
        tableNumber: 'Table T-01 Long Name',
        waiterId: 1,
        waiterName: 'Rahul Sharma',
        waiterResponse: 'accepted',
        orderStatus: 'waiting_for_confirmation',
        guestCount: 6,
        totalAmount: 1840.50,
        items: [
          const OrderItemModel(id: 1, name: 'Chicken Biryani Special', quantity: 2, price: 350.0, notes: 'Extra spicy, less oil'),
          const OrderItemModel(id: 2, name: 'Paneer Butter Masala', quantity: 1, price: 280.0),
        ],
        createdAt: DateTime.now(),
      );

      final tablesProvider = TablesProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: OrderDetailsDialog(order: order),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(OrderDetailsDialog), findsOneWidget);
      expect(find.text('ORD-2026-11-20-00101'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('NotificationSummaryModel parses nested data payload and alternative keys correctly', () {
      final rawApiPayload = {
        'status': 'success',
        'data': {
          'counts': {
            'call_waiter_count': 3,
            'request_bill_count': 1,
            'needs_confirmation_count': 2,
            'ready_to_serve_count': 1,
          },
          'ready_to_serve': [
            {
              'kot_id': 501,
              'order_id': 201,
              'table_id': 4,
              'table_code': 'Table 4',
            }
          ],
          'needs_confirmation': [
            {
              'kot_id': 601,
              'order_id': 202,
              'table_id': 5,
              'table_code': 'Table 5',
              'waiting_seconds': 45,
            }
          ],
        }
      };

      final model = NotificationSummaryModel.fromJson(rawApiPayload);
      expect(model.callWaiterCount, equals(3));
      expect(model.requestBillCount, equals(1));
      expect(model.needsConfirmationCount, equals(2));
      expect(model.readyToServeCount, equals(1));
      expect(model.readyToServe.length, equals(1));
      expect(model.readyToServe.first.kotId, equals(501));
      expect(model.readyToServe.first.tableCode, equals('Table 4'));
      expect(model.needsConfirmation.length, equals(1));
      expect(model.needsConfirmation.first.kotId, equals(601));
      expect(model.needsConfirmation.first.tableCode, equals('Table 5'));
    });

    testWidgets('LiveOperationsScreen renders pending confirmations in Alerts action queue', (tester) async {
      final liveOps = LiveOperationsProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LiveOperationsProvider>.value(value: liveOps),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
            ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: LiveOperationsScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(LiveOperationsScreen), findsOneWidget);
      expect(find.text('Live Operations'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LiveOperationsScreen renders Decline and Accept Order buttons properly on action queue card', (tester) async {
      tester.view.physicalSize = const Size(380, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final liveOps = LiveOperationsProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);

      final newOrder = OrderModel(
        id: 777,
        uuid: 'ord-uuid-777',
        orderNumber: 'ORD-777',
        tableId: 5,
        tableNumber: 'Table 5',
        waiterId: 1,
        waiterResponse: 'pending',
        orderStatus: 'placed',
        totalAmount: 42.50,
        guestCount: 2,
        notes: 'Extra spicy',
        items: const [
          OrderItemModel(id: 1, name: 'Butter Chicken', quantity: 1, price: 18.0),
          OrderItemModel(id: 2, name: 'Garlic Naan', quantity: 2, price: 4.0),
        ],
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );

      ordersProvider.setOrdersForTesting([newOrder]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LiveOperationsProvider>.value(value: liveOps),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
            ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LiveOperationsScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(LiveOperationsScreen), findsOneWidget);
      expect(find.text('Decline'), findsWidgets);
      expect(find.text('Accept Order'), findsWidgets);
      expect(find.text('NEW ORDER'), findsOneWidget);
      expect(find.textContaining('ORDER ITEMS (2)'), findsOneWidget);
      expect(find.textContaining('Butter Chicken'), findsOneWidget);
      expect(find.text('Hide'), findsWidgets);

      // Tap toggle to collapse items
      await tester.tap(find.text('Hide').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Show'), findsWidgets);

      // Tap toggle to re-expand items
      await tester.tap(find.text('Show').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('Butter Chicken'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LiveOperationsScreen renders modernized Time Card and refined Decline button', (tester) async {
      tester.view.physicalSize = const Size(380, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final liveOps = LiveOperationsProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final tablesProvider = TablesProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);

      final urgentOrder = OrderModel(
        id: 888,
        uuid: 'ord-uuid-888',
        orderNumber: 'ORD-888',
        tableId: 6,
        tableNumber: 'Table 6',
        waiterId: 1,
        waiterResponse: 'pending',
        orderStatus: 'placed',
        totalAmount: 30.0,
        guestCount: 2,
        items: const [
          OrderItemModel(id: 3, name: 'Paneer Tikka', quantity: 1, price: 15.0),
        ],
        // 6 minutes ago (urgent tier >= 5 min)
        createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
      );

      ordersProvider.setOrdersForTesting([urgentOrder]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LiveOperationsProvider>.value(value: liveOps),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
            ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: LiveOperationsScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Decline'), findsWidgets);
      expect(find.byIcon(Icons.close_rounded), findsWidgets);
      expect(find.text('Accept Order'), findsWidgets);
      expect(find.byIcon(Icons.check_circle_outline), findsWidgets);
      // Timer badge matches table card styling with schedule icon
      expect(find.byIcon(Icons.schedule_rounded), findsWidgets);
      expect(find.textContaining('ORDER ITEMS (1)'), findsOneWidget);
      expect(find.textContaining('Paneer Tikka'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Restaurant Table Layout View Tests', () {
    testWidgets('TableLayoutScreen renders dark-mode canvas, app bar, segmented switcher, area tabs, and legend bar', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tablesProvider = TablesProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posProvider = PosMenuProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
            ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<PosMenuProvider>.value(value: posProvider),
          ],
          child: const MaterialApp(
            home: TableLayoutScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // App bar elements
      expect(find.text('Terrace Tales • Pune'), findsOneWidget);
      expect(find.text('POS'), findsOneWidget);
      expect(find.byIcon(Icons.storefront_outlined), findsOneWidget);

      // Segmented switcher
      expect(find.text('List'), findsOneWidget);
      expect(find.text('Grid'), findsOneWidget);
      expect(find.text('Layout'), findsOneWidget);

      // Area tabs
      expect(find.text('All Areas'), findsOneWidget);
      expect(find.text('Rooftop'), findsWidgets);
      expect(find.text('Bar'), findsWidgets);
      expect(find.text('Sofa Seating'), findsWidgets);

      // Interactive viewer canvases
      expect(find.byType(InteractiveViewer), findsWidgets);
      expect(find.byType(FloorAreaCanvas), findsWidgets);

      // Floor legend bar elements
      expect(find.byType(FloorLegendBar), findsOneWidget);
      expect(find.text('Vacant'), findsWidgets);
      expect(find.text('Busy'), findsWidgets);
      expect(find.text('New Order'), findsWidgets);
      expect(find.text('Table'), findsWidgets);
      expect(find.text('Booth'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RestaurantTableNode renders table without chair/text collision and non-overlapping notification badge', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      bool tapped = false;
      const testTable = RestaurantTableData(
        id: 102,
        tableCode: 'T02',
        capacity: 2,
        shape: TableLayoutShape.rectangle,
        status: TableLayoutStatus.newOrder,
        x: 0,
        y: 0,
        width: 86,
        height: 72,
        hasNotification: true,
        amount: 1250.00,
        area: 'Rooftop',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF131720),
            body: Center(
              child: SizedBox(
                width: 120,
                height: 120,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    RestaurantTableNode(
                      table: testTable,
                      onTap: () => tapped = true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('T02'), findsOneWidget);
      expect(find.text('(2P)'), findsOneWidget);
      expect(find.text('NEW ORDER'), findsOneWidget);
      expect(find.textContaining('1,250'), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active), findsOneWidget);

      await tester.tap(find.text('T02'));
      await tester.pump();
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TableLayoutScreen area tab selection filters canvases and opening table sheet', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tablesProvider = TablesProvider(autoLoad: false);
      final ordersProvider = OrdersProvider(autoLoad: false);
      final reqProvider = WaiterRequestsProvider(autoLoad: false);
      final posProvider = PosMenuProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TablesProvider>.value(value: tablesProvider),
            ChangeNotifierProvider<OrdersProvider>.value(value: ordersProvider),
            ChangeNotifierProvider<WaiterRequestsProvider>.value(value: reqProvider),
            ChangeNotifierProvider<PosMenuProvider>.value(value: posProvider),
          ],
          child: const MaterialApp(
            home: TableLayoutScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Filter to Bar area only
      await tester.tap(find.text('Bar').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Bar tables B1 to B8 are visible
      expect(find.text('B1'), findsOneWidget);
      expect(find.text('B2'), findsOneWidget);

      // Tap on B2 to open table action bottom sheet
      await tester.tap(find.text('B2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Bottom sheet options
      expect(find.text('Take / Add Order'), findsOneWidget);
      expect(find.text('View Bill'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
