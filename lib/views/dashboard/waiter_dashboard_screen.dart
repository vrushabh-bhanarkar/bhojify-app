import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_images.dart';
import '../../core/services/storage_service.dart';
import '../../widgets/status_chip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tables_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../menu/menu_catalog_screen.dart';
import '../orders/orders_tab.dart';
import '../pos_order/pos_menu_screen.dart';
import '../requests/waiter_requests_tab.dart';
import '../settings/settings_screen.dart';
import '../tables/tables_floor_screen.dart';

class WaiterDashboardScreen extends StatefulWidget {
  const WaiterDashboardScreen({super.key});

  @override
  State<WaiterDashboardScreen> createState() => _WaiterDashboardScreenState();
}

class _WaiterDashboardScreenState extends State<WaiterDashboardScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final reqProvider = context.read<WaiterRequestsProvider>();
        final ordersProvider = context.read<OrdersProvider>();

        // Wire real-time in-app notification callbacks
        reqProvider.onNewRequest = _showWaiterRequestBanner;
        ordersProvider.onNewOrder = _showNewOrderBanner;

        reqProvider.startRealtimePolling();
        ordersProvider.startPolling();
        context.read<TablesProvider>().startPolling();
        context.read<PosMenuProvider>().loadMenu();
      }
    });
  }

  void _showWaiterRequestBanner(dynamic req) {
    if (!mounted) return;
    if (!context.read<SettingsProvider>().isInAppNotificationsEnabled) return;
    final tableNum = req.tableNumber ?? 'Table';
    final typeLabel = req.typeLabel ?? 'Table Assistance';
    final isDark = context.isDarkMode;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        backgroundColor: context.surfaceColor,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AppColors.statusCalling.withAlpha(isDark ? 200 : 160),
            width: 1.5,
          ),
        ),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.statusCalling.withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.notifications_active, color: AppColors.statusCalling, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🔔 New Waiter Request: $tableNum',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$typeLabel • ${req.note ?? 'Customer requested assistance'}',
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'ATTEND',
          textColor: AppColors.statusCalling,
          onPressed: () {
            context.read<WaiterRequestsProvider>().markAttended(req.id);
            _switchTab(0);
          },
        ),
      ),
    );
  }

  void _showNewOrderBanner(dynamic order) {
    if (!mounted) return;
    if (!context.read<SettingsProvider>().isInAppNotificationsEnabled) return;
    final ordNum = order.orderNumber ?? 'New Order';
    final tableNum = order.tableNumber ?? 'Table';
    final isDark = context.isDarkMode;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        backgroundColor: context.surfaceColor,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AppColors.statusPending.withAlpha(isDark ? 200 : 160),
            width: 1.5,
          ),
        ),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.statusPending.withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.restaurant, color: AppColors.statusPending, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🍽️ Order Assignment: $ordNum',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$tableNum • ${order.guestCount} Guests • Needs Acceptance',
                    style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'ACCEPT',
          textColor: isDark ? AppColors.statusCompleted : const Color(0xFF059669),
          onPressed: () {
            context.read<OrdersProvider>().acceptOrder(order.uuid);
            _switchTab(1);
          },
        ),
      ),
    );
  }

  void _showRecentOrdersModal(BuildContext context) {
    final isDark = context.isDarkMode;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<OrdersProvider>(
          builder: (context, ordersProvider, _) {
            final orders = ordersProvider.orders;
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.textMutedColor.withAlpha(80),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Recent Orders',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          Text(
                            'Showing latest ${orders.take(10).length} of ${orders.length} orders',
                            style: TextStyle(fontSize: 12, color: context.textMutedColor),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _switchTab(1);
                        },
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: const Text('View All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(color: context.cardBorderColor, height: 1),
                  const SizedBox(height: 8),
                  Expanded(
                    child: orders.isEmpty
                        ? Center(
                            child: Text(
                              'No recent orders available',
                              style: TextStyle(color: context.textMutedColor),
                            ),
                          )
                        : ListView.separated(
                            itemCount: orders.take(10).length,
                            separatorBuilder: (context, index) => Divider(color: context.cardBorderColor, height: 1),
                            itemBuilder: (context, idx) {
                              final o = orders[idx];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                                leading: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(25),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(60),
                                    ),
                                  ),
                                  child: Text(
                                    o.tableNumber,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                    ),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Text(
                                      o.orderNumber,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (o.statusLabel != null)
                                      StatusChip(status: o.statusLabel!, showDot: false),
                                  ],
                                ),
                                subtitle: Text(
                                  'Waiter: ${o.waiterName ?? 'Unassigned'} • ${o.itemsCount} items',
                                  style: TextStyle(fontSize: 11, color: context.textMutedColor),
                                ),
                                trailing: Text(
                                  '${StorageService.instance.currencySymbol}${o.totalAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _switchTab(1);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final waiter = auth.currentWaiter;
    final pendingCalls = context.watch<WaiterRequestsProvider>().pendingCount;
    final unacceptedOrders = context.watch<OrdersProvider>().unacceptedAssignedCount;
    final cartCount = context.watch<PosMenuProvider>().cartCount;
    final settings = context.watch<SettingsProvider>();
    final isDark = context.isDarkMode;

    final List<Widget> pages = [
      const WaiterRequestsTab(),
      const OrdersTab(),
      const PosMenuScreen(),
      TablesFloorScreen(onNavigateTab: _switchTab),
      MenuCatalogScreen(onNavigateTab: _switchTab, posTabIndex: 2),
    ];

    final titles = [
      'Waiter Requests',
      'Assigned Orders',
      'Tableside POS Ordering',
      'Dining Room Floor Plan',
      'Food & Drinks Menu',
    ];

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        titleSpacing: 16,
        backgroundColor: context.surfaceColor,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: context.cardBorderColor,
            height: 1,
          ),
        ),
        title: Row(
          children: [
            // RestPOS App Icon with gradient container
            Container(
              width: 36,
              height: 36,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [AppColors.surfaceDark, AppColors.cardBorderDark]
                      : [Colors.white, const Color(0xFFF1F5F9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppColors.brandBase.withAlpha(80) : AppColors.brandPrimary.withAlpha(40),
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(20),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                AppImages.getThemedIcon(isDark),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.restaurant_menu,
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titles[_currentIndex],
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: context.textPrimaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.statusCompleted,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          waiter != null ? waiter.name : 'Bhojify Waiter',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 3,
                        height: 3,
                        decoration: BoxDecoration(
                          color: context.textMutedColor.withAlpha(120),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          auth.baseUrl.isNotEmpty
                              ? Uri.tryParse(auth.baseUrl)?.host ?? auth.baseUrl
                              : 'resteraunt.n2nhostings.com',
                          style: TextStyle(fontSize: 10, color: context.textMutedColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Recent Orders modal trigger (matching website navbar)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: context.watch<OrdersProvider>().orders.isNotEmpty
                    ? Badge(
                        label: Text(
                          '${context.watch<OrdersProvider>().orders.length}',
                          style: TextStyle(color: isDark ? const Color(0xFF1E1B4B) : Colors.white),
                        ),
                        backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        child: Icon(
                          Icons.receipt_long,
                          size: 18,
                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        ),
                      )
                    : Icon(
                        Icons.receipt_long,
                        size: 18,
                        color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      ),
                tooltip: 'Recent Orders',
                onPressed: () => _showRecentOrdersModal(context),
              ),
            ),
          ),
          // Staff Settings & Sync button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: settings.offlineCount > 0
                    ? Badge(
                        label: Text('${settings.offlineCount}'),
                        backgroundColor: AppColors.statusPending,
                        child: const Icon(Icons.settings_outlined, size: 18),
                      )
                    : const Icon(Icons.settings_outlined, size: 18),
                tooltip: 'Staff Settings & Sync',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
            ),
          ),
          // Theme quick toggle (Sun / Moon)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, anim) => RotationTransition(
                    turns: anim,
                    child: ScaleTransition(scale: anim, child: child),
                  ),
                  child: Icon(
                    isDark ? Icons.light_mode : Icons.dark_mode,
                    key: ValueKey<bool>(isDark),
                    size: 18,
                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  ),
                ),
                tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
                onPressed: () => settings.toggleTheme(),
              ),
            ),
          ),
          // Audio Mute/Unmute quick toggle with feedback
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 10),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: context.cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.cardBorderColor),
              ),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon: Icon(
                  settings.isAudioEnabled ? Icons.volume_up : Icons.volume_off,
                  size: 18,
                  color: settings.isAudioEnabled
                      ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                      : context.textMutedColor,
                ),
                tooltip: settings.isAudioEnabled ? 'Audio Alerts Enabled' : 'Audio Alerts Muted',
                onPressed: () {
                  final newState = !settings.isAudioEnabled;
                  settings.toggleAudio(newState);
                  if (newState) {
                    settings.testAudio();
                  }
                },
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.surfaceColor,
          border: Border(top: BorderSide(color: context.cardBorderColor)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 50 : 15),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _switchTab,
        destinations: [
          NavigationDestination(
            icon: pendingCalls > 0
                ? Badge(
                    label: Text('$pendingCalls'),
                    backgroundColor: AppColors.statusCalling,
                    child: const Icon(Icons.notifications_active_outlined),
                  )
                : const Icon(Icons.notifications_active_outlined),
            selectedIcon: const Icon(Icons.notifications_active),
            label: 'Calls',
          ),
          NavigationDestination(
            icon: unacceptedOrders > 0
                ? Badge(
                    label: Text('$unacceptedOrders'),
                    backgroundColor: AppColors.statusPending,
                    child: const Icon(Icons.receipt_long_outlined),
                  )
                : const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: cartCount > 0
                ? Badge(
                    label: Text(
                      '$cartCount',
                      style: TextStyle(color: isDark ? const Color(0xFF1E1B4B) : Colors.white),
                    ),
                    backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    child: const Icon(Icons.point_of_sale_outlined),
                  )
                : const Icon(Icons.point_of_sale_outlined),
            selectedIcon: const Icon(Icons.point_of_sale),
            label: 'POS',
          ),
          const NavigationDestination(
            icon: Icon(Icons.table_restaurant_outlined),
            selectedIcon: Icon(Icons.table_restaurant),
            label: 'Tables',
          ),
          const NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
        ],
      ),
    ),
  );
}
}
