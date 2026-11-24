import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/table_model.dart';
import '../../../models/order_model.dart';
import '../../../providers/tables_provider.dart';
import '../../../providers/pos_menu_provider.dart';
import '../../../providers/orders_provider.dart';
import '../../../providers/waiter_requests_provider.dart';
import 'table_layout_model.dart';
import 'floor_area_canvas.dart';
import 'floor_legend_bar.dart';

class TableLayoutScreen extends StatefulWidget {
  final Function(int tabIndex)? onNavigateTab;
  final Function(TableViewType viewType)? onSwitchViewType;

  const TableLayoutScreen({
    super.key,
    this.onNavigateTab,
    this.onSwitchViewType,
  });

  @override
  State<TableLayoutScreen> createState() => _TableLayoutScreenState();
}

class _TableLayoutScreenState extends State<TableLayoutScreen> {
  String _selectedArea = 'All Areas';
  String _selectedAvailability = 'All Tables';

  final List<String> _areas = [
    'All Areas',
    'Rooftop',
    'Bar',
    'Sofa Seating',
    'Terrace Tales',
  ];

  final List<String> _availabilities = [
    'All Tables',
    'Available',
    'Busy',
    'New Order',
    'Waiter Call',
    'Bill Requested',
    'Reserved',
  ];

  @override
  Widget build(BuildContext context) {
    final tablesProvider = context.watch<TablesProvider>();
    final ordersProvider = context.watch<OrdersProvider>();
    final requestsProvider = context.watch<WaiterRequestsProvider>();

    // 1. Gather all areas and table nodes (merging live provider tables if present with mock data)
    final areasMap = _resolveAreasData(tablesProvider);

    // 2. Filter by selected availability status if active
    final filteredAreas = _filterAreas(areasMap);

    return Scaffold(
      backgroundColor: const Color(0xFF131720), // Deep dark slate background
      body: SafeArea(
        child: Column(
          children: [
            // 1. Top App Bar: Outlet Selector + Action Badges + Quick POS
            _buildTopAppBar(context, ordersProvider, requestsProvider),

            // 2. View & Filter Header: Segmented 3-Way Switcher + Availability Dropdown
            _buildViewAndFilterHeader(tablesProvider),

            // 3. Area Filter Tabs: Horizontally Scrollable Pills
            _buildAreaTabs(),

            // 4. Scrollable Main Content: Area Canvases
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 16),
                children: [
                  if (filteredAreas.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.table_restaurant_outlined, size: 48, color: Color(0xFF3E4759)),
                          const SizedBox(height: 12),
                          Text(
                            'No tables found for "$_selectedAvailability"',
                            style: const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filteredAreas.entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: FloorAreaCanvas(
                          areaName: entry.key,
                          tables: entry.value,
                          onTableTap: (table) => _handleTableTap(context, table),
                        ),
                      );
                    }),
                ],
              ),
            ),

            // 5. Bottom Legend Bar (Status Dots & Shape Indicators)
            const Padding(
              padding: EdgeInsets.only(left: 16, right: 16, bottom: 12),
              child: FloorLegendBar(),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // APP BAR & HEADER CONTROLS
  // =========================================================================

  Widget _buildTopAppBar(
    BuildContext context,
    OrdersProvider ordersProvider,
    WaiterRequestsProvider requestsProvider,
  ) {
    final activeOrdersCount = ordersProvider.orders.where((o) => !o.isCompleted && !o.isDeclined).length;
    final notificationsCount = requestsProvider.requests.where((r) => r.isPending).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFF131720),
        border: Border(bottom: BorderSide(color: Color(0xFF1F2432), width: 1)),
      ),
      child: Row(
        children: [
          // Outlet selector pill
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF161B26),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF262D3D), width: 1),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.storefront_outlined, size: 14, color: Color(0xFF22C55E)),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Terrace Tales • Pune',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 14, color: Color(0xFF9CA3AF)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Action Badge 1: Active Orders
          _buildCounterBadge(
            icon: Icons.receipt_long,
            count: activeOrdersCount > 0 ? activeOrdersCount : 6,
            color: const Color(0xFF38BDF8),
            onTap: () => widget.onNavigateTab?.call(1),
          ),
          const SizedBox(width: 6),

          // Action Badge 2: Waiter Notifications Bell
          _buildCounterBadge(
            icon: Icons.notifications_outlined,
            count: notificationsCount > 0 ? notificationsCount : 3,
            color: const Color(0xFF06B6D4),
            onTap: () => widget.onNavigateTab?.call(0),
          ),
          const SizedBox(width: 6),

          // Action Button 3: Quick POS button
          InkWell(
            onTap: () => widget.onNavigateTab?.call(2),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E), // Emerald Green
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.point_of_sale, size: 14, color: Colors.white),
                  SizedBox(width: 4),
                  Text(
                    'POS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCounterBadge({
    required IconData icon,
    required int count,
    required Color color,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF161B26),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF262D3D), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            if (count > 0) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.6), width: 1),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildViewAndFilterHeader(TablesProvider tablesProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Segmented Toggle: List | Grid | Layout
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: const Color(0xFF0D101B), // Dark navy-black
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF262D3D), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSegmentBtn(
                  label: 'List',
                  icon: Icons.format_list_bulleted,
                  isActive: tablesProvider.viewType == TableViewType.list,
                  onTap: () {
                    tablesProvider.setViewType(TableViewType.list);
                    widget.onSwitchViewType?.call(TableViewType.list);
                  },
                ),
                _buildSegmentBtn(
                  label: 'Grid',
                  icon: Icons.grid_view,
                  isActive: tablesProvider.viewType == TableViewType.grid,
                  onTap: () {
                    tablesProvider.setViewType(TableViewType.grid);
                    widget.onSwitchViewType?.call(TableViewType.grid);
                  },
                ),
                _buildSegmentBtn(
                  label: 'Layout',
                  icon: Icons.table_restaurant,
                  isActive: true, // This screen is the dedicated Layout view
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Compact Filter by Availability Dropdown
          Flexible(
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0D101B),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF262D3D), width: 1),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _selectedAvailability,
                  dropdownColor: const Color(0xFF161B26),
                  icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF9CA3AF), size: 18),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFD1D5DB),
                  ),
                  items: _availabilities.map((av) {
                    return DropdownMenuItem<String>(
                      value: av,
                      child: Text(av),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedAvailability = val;
                      });
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentBtn({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF1B4332) : Colors.transparent, // Active filled emerald
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? const Color(0xFF22C55E) : const Color(0xFF9CA3AF),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? const Color(0xFF22C55E) : const Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAreaTabs() {
    return Container(
      height: 38,
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _areas.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          final area = _areas[idx];
          final isSelected = area == _selectedArea;
          return InkWell(
            onTap: () {
              setState(() {
                _selectedArea = area;
              });
            },
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF132A24) : const Color(0xFF161B26),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? const Color(0xFF22C55E) : const Color(0xFF262D3D),
                  width: 1.2,
                ),
              ),
              child: Center(
                child: Text(
                  area,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? const Color(0xFF22C55E) : const Color(0xFF9CA3AF),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // =========================================================================
  // DATA RESOLUTION & FILTERING
  // =========================================================================

  Map<String, List<RestaurantTableData>> _resolveAreasData(TablesProvider provider) {
    final Map<String, List<RestaurantTableData>> result = {};

    // Check if live tables exist in provider
    if (provider.tables.isNotEmpty) {
      final areaNames = provider.areas;
      for (final area in areaNames) {
        final list = TableLayoutMockData.fromDiningTables(provider.tables, area);
        if (list.isNotEmpty) {
          result[area] = list;
        }
      }
    }

    // Merge mock reference data so Rooftop (T01-T10) and Bar (B1-B8) are always present
    if (!result.containsKey('Rooftop') || result['Rooftop']!.isEmpty) {
      result['Rooftop'] = TableLayoutMockData.rooftopTables;
    }
    if (!result.containsKey('Bar') || result['Bar']!.isEmpty) {
      result['Bar'] = TableLayoutMockData.barTables;
    }
    if (!result.containsKey('Sofa Seating') || result['Sofa Seating']!.isEmpty) {
      result['Sofa Seating'] = TableLayoutMockData.sofaTables;
    }

    return result;
  }

  Map<String, List<RestaurantTableData>> _filterAreas(Map<String, List<RestaurantTableData>> source) {
    final Map<String, List<RestaurantTableData>> filtered = {};

    for (final entry in source.entries) {
      // Area filter
      if (_selectedArea != 'All Areas' && entry.key.toLowerCase() != _selectedArea.toLowerCase()) {
        continue;
      }

      // Status filter
      final tables = entry.value.where((t) {
        if (_selectedAvailability == 'All Tables') return true;
        switch (_selectedAvailability) {
          case 'Available':
            return t.status == TableLayoutStatus.vacant;
          case 'Busy':
            return t.status == TableLayoutStatus.busy;
          case 'New Order':
            return t.status == TableLayoutStatus.newOrder;
          case 'Waiter Call':
            return t.status == TableLayoutStatus.waiterCall;
          case 'Bill Requested':
            return t.status == TableLayoutStatus.billRequested;
          case 'Reserved':
            return t.status == TableLayoutStatus.reserved;
          default:
            return true;
        }
      }).toList();

      if (tables.isNotEmpty) {
        filtered[entry.key] = tables;
      }
    }

    return filtered;
  }

  // =========================================================================
  // INTERACTIVITY & BOTTOM SHEET
  // =========================================================================

  void _handleTableTap(BuildContext context, RestaurantTableData table) {
    final target = table.diningTable ??
        DiningTableModel(
          id: table.id,
          tableNumber: table.tableCode,
          tableCode: table.tableCode,
          capacity: table.capacity,
          area: table.area,
          status: table.status == TableLayoutStatus.vacant ? 'available' : 'running',
        );

    _showTableActionSheet(context, target, table);
  }

  void _showTableActionSheet(BuildContext context, DiningTableModel table, RestaurantTableData node) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF131720),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sheet Header: Table code + Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: node.status.borderColor.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: node.status.borderColor, width: 1.5),
                            ),
                            child: Text(
                              node.tableCode,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: node.status.borderColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${node.area} Area',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Capacity: ${node.capacity} Pax',
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: node.status.borderColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: node.status.borderColor),
                      ),
                      child: Text(
                        node.status.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: node.status.statusTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(color: Color(0xFF262D3D), height: 1),
                const SizedBox(height: 16),

                // Amount info if active
                if (node.amount != null && node.amount! > 0) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Current Running Bill:',
                          style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '₹${node.amount!.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],

                // Action Buttons Row
                Row(
                  children: [
                    // Start POS Order button
                    Expanded(
                      flex: 3,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          context.read<PosMenuProvider>().setSelectedTable(table);
                          widget.onNavigateTab?.call(2); // Switch to POS tab
                        },
                        icon: const Icon(Icons.add_shopping_cart, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Take / Add Order', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // View Orders details
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF38BDF8),
                          side: const BorderSide(color: Color(0xFF0284C7)),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showOrdersDetailsDialog(context, table);
                        },
                        icon: const Icon(Icons.receipt, size: 18),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('View Bill'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showOrdersDetailsDialog(BuildContext context, DiningTableModel table) async {
    final provider = context.read<TablesProvider>();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161B26),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Table ${table.tableCode} Orders', style: const TextStyle(color: Colors.white)),
          content: FutureBuilder<List<OrderModel>>(
            future: provider.getTableOrders(table.id),
            builder: (c, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 100,
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF22C55E))),
                );
              }
              final orders = snap.data ?? [];
              if (orders.isEmpty) {
                return const Text(
                  'No orders recorded on this table currently.',
                  style: TextStyle(color: Color(0xFF9CA3AF)),
                );
              }
              return SizedBox(
                width: 320,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const Divider(color: Color(0xFF262D3D)),
                  itemBuilder: (_, i) {
                    final o = orders[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(o.orderNumber, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      subtitle: Text('Items: ${o.items.length}', style: const TextStyle(color: Color(0xFF9CA3AF))),
                      trailing: Text(
                        '₹${o.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(color: Color(0xFF22C55E), fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close', style: TextStyle(color: Color(0xFF9CA3AF))),
            ),
          ],
        );
      },
    );
  }
}
