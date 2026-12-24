import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_images.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/audio_service.dart';
import '../../models/table_model.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/tables_provider.dart';
import '../../providers/waiter_requests_provider.dart';
import '../../providers/live_operations_provider.dart';
import '../../models/notification_summary_model.dart';
import '../operations/live_operations_screen.dart';
import '../menu/menu_catalog_screen.dart';
import '../orders/orders_tab.dart';
import '../pos_order/pos_menu_screen.dart';
import '../settings/settings_screen.dart';
import '../tables/tables_floor_screen.dart';
import '../orders/bill_screen.dart';
import '../../widgets/confirm_kot_sheet.dart';

class _InAppTopAlert {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String actionLabel;
  final VoidCallback onAction;

  _InAppTopAlert({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.actionLabel,
    required this.onAction,
  });
}

class WaiterDashboardScreen extends StatefulWidget {
  const WaiterDashboardScreen({super.key});

  @override
  State<WaiterDashboardScreen> createState() => _WaiterDashboardScreenState();
}

class _WaiterDashboardScreenState extends State<WaiterDashboardScreen> {
  int _currentIndex = 0;
  _InAppTopAlert? _activeTopAlert;
  Timer? _topAlertTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final reqProvider = context.read<WaiterRequestsProvider>();
        final ordersProvider = context.read<OrdersProvider>();
        final tablesProvider = context.read<TablesProvider>();
        final liveOpsProvider = context.read<LiveOperationsProvider>();

        // Wire real-time in-app notification callbacks
        reqProvider.onNewRequest = _showWaiterRequestBanner;
        ordersProvider.onNewOrder = _showNewOrderBanner;
        ordersProvider.onNewOrderWaitingConfirmation = _showOrderWaitingConfirmationBanner;
        ordersProvider.onFoodReady = _showFoodReadyOrderBanner;
        tablesProvider.onNewOrderRound = _showNewOrderRoundBanner;
        tablesProvider.onFoodReady = _showFoodReadyBanner;
        tablesProvider.onBillRequested = _showBillRequestedBanner;
        liveOpsProvider.onFoodReady = _showFoodReadyLiveOpBanner;
        liveOpsProvider.onNeedsConfirmation = _showNeedsConfirmationLiveOpBanner;

        reqProvider.startRealtimePolling();
        ordersProvider.startPolling();
        tablesProvider.startPolling();
        liveOpsProvider.startPolling();
        context.read<PosMenuProvider>().loadMenu();
      }
    });
  }

  @override
  void dispose() {
    _topAlertTimer?.cancel();
    _topAlertTimer = null;
    super.dispose();
  }

  void _showTopAlert(_InAppTopAlert alert) {
    if (!mounted) return;
    if (!context.read<SettingsProvider>().isInAppNotificationsEnabled) return;
    _topAlertTimer?.cancel();
    setState(() {
      _activeTopAlert = alert;
    });
    _topAlertTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) {
        setState(() {
          if (_activeTopAlert?.id == alert.id) {
            _activeTopAlert = null;
          }
        });
      }
    });
  }

  void _dismissTopAlert() {
    _topAlertTimer?.cancel();
    _topAlertTimer = null;
    if (mounted) {
      setState(() {
        _activeTopAlert = null;
      });
    }
  }

  void _showWaiterRequestBanner(dynamic req) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    if (myWaiterId != null) {
      final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
      if (req.waiterId != null && req.waiterId != myWaiterId) return;
      final tblWid = ApiClient.getWaiterForTable(req.tableId);
      final tblBwid = ApiClient.getBackupWaiterForTable(req.tableId);
      if (tblWid != null && tblWid != myWaiterId && tblBwid != myWaiterId) return;
      if (tblWid == null && hasAssigned) return;
    }

    final tableNum = req.tableNumber ?? 'Table';
    final typeLabel = req.typeLabel ?? 'Table Assistance';

    // Audible alert & vibration
    AudioService().playBell();
    AudioService().vibrateWaiterRequest();

    _showTopAlert(
      _InAppTopAlert(
        id: 'req_${req.id}',
        title: '🔔 New Waiter Request: $tableNum',
        subtitle: '$typeLabel • ${req.note ?? 'Customer requested assistance'}',
        icon: Icons.notifications_active,
        color: AppColors.statusCalling,
        actionLabel: 'ATTEND',
        onAction: () {
          context.read<WaiterRequestsProvider>().markAttended(req.id);
          _switchTab(0);
        },
      ),
    );
  }

  void _showNewOrderBanner(dynamic order) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    if (myWaiterId != null && order.waiterId != null && order.waiterId != myWaiterId) {
      return;
    }

    final ordNum = order.orderNumber ?? 'New Order';
    final tableNum = order.tableNumber ?? 'Table';

    // Audible alert & vibration
    AudioService().playOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'ord_${order.id}',
        title: '🍽️ Order Assignment: $ordNum',
        subtitle: '$tableNum • ${order.guestCount} Guests • Needs Acceptance',
        icon: Icons.restaurant,
        color: AppColors.statusPending,
        actionLabel: 'ACCEPT',
        onAction: () {
          context.read<OrdersProvider>().acceptOrder(order.uuid);
          _switchTab(1);
        },
      ),
    );
  }

  void _showOrderWaitingConfirmationBanner(OrderModel order) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    if (!ApiClient.isOrderBelongingToWaiter(order.id, myWaiterId, tableId: order.tableId, allowUnassigned: !hasAssigned)) {
      return;
    }

    final ordNum = order.orderNumber;
    final tableNum = order.tableNumber;

    AudioService().playOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'conf_ord_${order.id}',
        title: '⚡ New Guest Order: $tableNum',
        subtitle: '$ordNum • ${order.guestCount} Guests • Requires confirmation',
        icon: Icons.flash_on,
        color: const Color(0xFFF59E0B),
        actionLabel: 'REVIEW',
        onAction: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => ConfirmKotSheet(specificTableId: order.tableId),
          );
        },
      ),
    );
  }

  void _showFoodReadyOrderBanner(OrderModel order) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    if (!ApiClient.isOrderBelongingToWaiter(order.id, myWaiterId, tableId: order.tableId, allowUnassigned: !hasAssigned)) {
      return;
    }

    AudioService().playBell();
    AudioService().vibrateOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'ready_ord_${order.id}',
        title: '🍽️ Food Ready: ${order.tableNumber}',
        subtitle: '${order.orderNumber} • Prepared by kitchen • Ready to serve',
        icon: Icons.check_circle_outline,
        color: const Color(0xFF0D9488),
        actionLabel: 'SERVE',
        onAction: () async {
          await context.read<TablesProvider>().markOrderServed(order.id);
          if (mounted) {
            context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Table ${order.tableNumber} food marked as served!'),
                backgroundColor: const Color(0xFF059669),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
      ),
    );
  }

  void _showNewOrderRoundBanner(DiningTableModel table, int count) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    if (myWaiterId != null) {
      if (table.waiterId != null &&
          table.waiterId != myWaiterId &&
          table.backupWaiterId != myWaiterId) {
        return;
      }
    }

    // Audible alert
    AudioService().playOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'round_${table.id}',
        title: '⚡ New Guest Order: ${table.tableCode}',
        subtitle: '${table.area} • Requires KOT confirmation',
        icon: Icons.flash_on,
        color: const Color(0xFFF59E0B),
        actionLabel: 'REVIEW',
        onAction: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => ConfirmKotSheet(specificTableId: table.id),
          );
        },
      ),
    );
  }

  void _showFoodReadyBanner(DiningTableModel table) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    if (myWaiterId != null) {
      if (table.waiterId != null &&
          table.waiterId != myWaiterId &&
          table.backupWaiterId != myWaiterId) {
        return;
      }
    }

    // Audible alert & vibration
    AudioService().playBell();
    AudioService().vibrateOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'ready_${table.id}',
        title: '🍽️ Food Ready: ${table.tableCode}',
        subtitle: 'Kitchen prepared round • Ready to serve',
        icon: Icons.check_circle_outline,
        color: const Color(0xFF0D9488),
        actionLabel: 'SERVE',
        onAction: () async {
          final orderId = table.activeOrderId ?? table.id;
          await context.read<TablesProvider>().markOrderServed(orderId);
          if (mounted) {
            try {
              context.read<LiveOperationsProvider>().fetchSummary(isSilent: true);
            } catch (_) {}
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Table ${table.tableCode} food marked as served!'),
                backgroundColor: const Color(0xFF059669),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
      ),
    );
  }

  void _showBillRequestedBanner(DiningTableModel table) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    if (myWaiterId != null) {
      if (table.waiterId != null &&
          table.waiterId != myWaiterId &&
          table.backupWaiterId != myWaiterId) {
        return;
      }
    }

    // Audible alert
    AudioService().playBell();

    _showTopAlert(
      _InAppTopAlert(
        id: 'bill_${table.id}',
        title: '💳 Bill Requested: ${table.tableCode}',
        subtitle: 'Guest requested bill settlement',
        icon: Icons.receipt_long,
        color: const Color(0xFFEAB308),
        actionLabel: 'SETTLE',
        onAction: () {
          final orderId = table.activeOrderId ?? table.id;
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => BillScreen(orderId: orderId)),
          );
        },
      ),
    );
  }

  void _showFoodReadyLiveOpBanner(ReadyToServeItem item) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    if (!ApiClient.isOrderBelongingToWaiter(item.orderId, myWaiterId, tableId: item.tableId, allowUnassigned: !hasAssigned)) {
      return;
    }

    // Audible alert & vibration
    AudioService().playBell();
    AudioService().vibrateOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'ready_kot_${item.kotId}',
        title: '🍽️ Food Ready: Table ${item.tableCode}',
        subtitle: 'KOT #${item.kotId} • Ready from kitchen to serve',
        icon: Icons.check_circle_outline,
        color: const Color(0xFF0D9488),
        actionLabel: 'SERVE',
        onAction: () async {
          await context.read<LiveOperationsProvider>().markServed(kotId: item.kotId, orderId: item.orderId);
          if (mounted) {
            context.read<TablesProvider>().fetchTables();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Table ${item.tableCode} (KOT #${item.kotId}) marked as served!'),
                backgroundColor: const Color(0xFF059669),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        },
      ),
    );
  }

  void _showNeedsConfirmationLiveOpBanner(NeedsConfirmationItem item) {
    final myWaiterId = StorageService.instance.waiterUser?.id;
    final hasAssigned = ApiClient.hasAnyTableAssigned(myWaiterId);
    if (!ApiClient.isOrderBelongingToWaiter(item.orderId, myWaiterId, tableId: item.tableId, allowUnassigned: !hasAssigned)) {
      return;
    }

    // Audible alert
    AudioService().playOrderAlert();

    _showTopAlert(
      _InAppTopAlert(
        id: 'conf_kot_${item.kotId}',
        title: '⚡ New Order Round: Table ${item.tableCode}',
        subtitle: 'KOT #${item.kotId} • Waiting for waiter confirmation',
        icon: Icons.flash_on,
        color: const Color(0xFFF59E0B),
        actionLabel: 'REVIEW',
        onAction: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => ConfirmKotSheet(specificTableId: item.tableId),
          );
        },
      ),
    );
  }

  Widget _buildTopAlertCard(_InAppTopAlert alert) {
    final isDark = context.isDarkMode;

    return Dismissible(
      key: ValueKey(alert.id),
      direction: DismissDirection.up,
      onDismissed: (_) => _dismissTopAlert(),
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(16),
        color: context.surfaceColor,
        shadowColor: Colors.black.withAlpha(isDark ? 120 : 50),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: alert.color.withAlpha(isDark ? 180 : 140),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: alert.color.withAlpha(isDark ? 40 : 25),
                  shape: BoxShape.circle,
                ),
                child: Icon(alert.icon, color: alert.color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () {
                    _dismissTopAlert();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LiveOperationsScreen()),
                    );
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: context.textPrimaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        alert.subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.textSecondaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () {
                  alert.onAction();
                  _dismissTopAlert();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: alert.color,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  alert.actionLabel,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                color: context.textMutedColor,
                onPressed: _dismissTopAlert,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final waiter = auth.currentWaiter;
    final liveOps = context.watch<LiveOperationsProvider>();
    final pendingCalls = context.watch<WaiterRequestsProvider>().pendingCount;
    final totalActionableAlerts = liveOps.totalOperationsCount > 0
        ? liveOps.totalOperationsCount
        : (liveOps.readyToServeCount + liveOps.needsConfirmationCount + pendingCalls);
    final unacceptedOrders = context.watch<OrdersProvider>().unacceptedAssignedCount;
    final cartCount = context.watch<PosMenuProvider>().cartCount;
    final settings = context.watch<SettingsProvider>();
    final isDark = context.isDarkMode;

    final List<Widget> pages = [
      const LiveOperationsScreen(isEmbeddedTab: true),
      const OrdersTab(),
      const PosMenuScreen(),
      TablesFloorScreen(onNavigateTab: _switchTab),
      MenuCatalogScreen(onNavigateTab: _switchTab, posTabIndex: 2),
    ];

    final titles = [
      'Alerts & Action Queue',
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
            // App Icon with clean rounded container
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(isDark ? 35 : 20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(60),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                AppImages.getThemedIcon(isDark),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.restaurant_menu,
                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 10),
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
                  const SizedBox(height: 2),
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
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          waiter != null ? waiter.name : 'Bhojify Waiter',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        ' • Online',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: context.textSecondaryColor,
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
          // Audio Mute/Unmute quick toggle
          IconButton(
            icon: Icon(
              settings.isAudioEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
              size: 20,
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
          // Theme quick toggle (Light / Dark mode)
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
            ),
            tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
            onPressed: () => settings.toggleTheme(),
          ),
          // Staff Settings & Sync button
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: settings.offlineCount > 0
                  ? Badge(
                      label: Text('${settings.offlineCount}'),
                      backgroundColor: AppColors.statusPending,
                      child: const Icon(Icons.settings_outlined, size: 20),
                    )
                  : const Icon(Icons.settings_outlined, size: 20),
              tooltip: 'Staff Settings & Sync',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
          if (_activeTopAlert != null)
            Positioned(
              top: 10,
              left: 16,
              right: 16,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _buildTopAlertCard(_activeTopAlert!),
                ),
              ),
            ),
        ],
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
            icon: totalActionableAlerts > 0
                ? Badge(
                    label: Text('$totalActionableAlerts'),
                    backgroundColor: liveOps.readyToServeCount > 0
                        ? const Color(0xFF0D9488)
                        : (pendingCalls > 0 ? AppColors.statusCalling : const Color(0xFFF59E0B)),
                    child: const Icon(Icons.notifications_active_outlined),
                  )
                : const Icon(Icons.notifications_active_outlined),
            selectedIcon: const Icon(Icons.notifications_active),
            label: 'Alerts',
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
