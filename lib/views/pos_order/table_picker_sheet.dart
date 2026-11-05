import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/table_model.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/tables_provider.dart';

class TablePickerSheet extends StatefulWidget {
  const TablePickerSheet({super.key});

  static Future<DiningTableModel?> show(BuildContext context) {
    return showModalBottomSheet<DiningTableModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const TablePickerSheet(),
    );
  }

  @override
  State<TablePickerSheet> createState() => _TablePickerSheetState();
}

class _TablePickerSheetState extends State<TablePickerSheet> {
  String _selectedArea = 'All';

  Color _getStatusBgColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF064E3B).withAlpha(120) : const Color(0xFFDCFCE7);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF1E3A8A).withAlpha(120) : const Color(0xFFDBEAFE);
      case 'reserved':
        return isDark ? const Color(0xFF7F1D1D).withAlpha(120) : const Color(0xFFFEE2E2);
      case 'calling':
        return isDark ? const Color(0xFF7F1D1D).withAlpha(140) : const Color(0xFFFEE2E2);
      default:
        return isDark ? const Color(0xFF27272A) : const Color(0xFFF4F4F5);
    }
  }

  Color _getStatusBorderColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF059669) : const Color(0xFF86EFAC);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF3B82F6) : const Color(0xFF93C5FD);
      case 'reserved':
        return isDark ? const Color(0xFFEF4444) : const Color(0xFFFCA5A5);
      case 'calling':
        return isDark ? const Color(0xFFEF4444) : const Color(0xFFF87171);
      default:
        return Colors.grey.withAlpha(100);
    }
  }

  Color _getStatusTextColor(String status, bool isDark) {
    switch (status.toLowerCase()) {
      case 'available':
      case 'vacant':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF15803D);
      case 'running':
      case 'occupied':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
      case 'reserved':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
      case 'calling':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
      default:
        return isDark ? Colors.white70 : Colors.black87;
    }
  }

  void _selectTable(BuildContext context, DiningTableModel table) async {
    final menuProvider = context.read<PosMenuProvider>();
    final tablesProvider = context.read<TablesProvider>();

    if (table.isLocked && !table.isLockedByMe) {
      final shouldUnlock = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.lock_outline, color: AppColors.statusPending),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Table ${table.tableCode} is Locked',
                  style: TextStyle(color: context.textPrimaryColor, fontSize: 17),
                ),
              ),
            ],
          ),
          content: Text(
            'This table is currently locked${table.lockedBy != null ? ' by ${table.lockedBy}' : ''} to prevent ordering conflicts. Force unlock?',
            style: TextStyle(color: context.textSecondaryColor, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancel', style: TextStyle(color: context.textSecondaryColor)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.isDarkMode ? AppColors.brandBase : AppColors.brandPrimary,
                foregroundColor: context.isDarkMode ? const Color(0xFF1E1B4B) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Force Unlock'),
            ),
          ],
        ),
      );

      if (shouldUnlock != true) return;
      await tablesProvider.forceUnlockTable(table.id);
    }

    menuProvider.setSelectedTable(table);
    if (context.mounted) {
      Navigator.pop(context, table);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final tablesProvider = context.watch<TablesProvider>();
    final allTables = tablesProvider.tables;
    final areas = tablesProvider.areas;

    // Filter tables by selected area
    final filteredTables = _selectedArea == 'All'
        ? allTables
        : allTables.where((t) => t.area.trim() == _selectedArea.trim()).toList();

    // Group tables by area
    final Map<String, List<DiningTableModel>> groupedTables = {};
    for (final table in filteredTables) {
      final areaName = table.area.trim().isEmpty ? 'Main Dining' : table.area.trim();
      groupedTables.putIfAbsent(areaName, () => []).add(table);
    }

    return SafeArea(
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Grab handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.textMutedColor.withAlpha(100),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Dining Table',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: context.textPrimaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Choose a table to assign for kitchen orders',
                          style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Area Tabs Filter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.cardBorderColor)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: areas.map((area) {
                    final isSelected = _selectedArea == area;
                    final count = area == 'All'
                        ? allTables.length
                        : allTables.where((t) => t.area.trim() == area.trim()).length;

                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          '$area ($count)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected
                                ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                : context.textPrimaryColor,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        backgroundColor: context.cardColor,
                        side: BorderSide(
                          color: isSelected ? (isDark ? AppColors.brandBase : AppColors.brandPrimary) : context.cardBorderColor,
                        ),
                        onSelected: (_) => setState(() => _selectedArea = area),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Scrollable grouped table list
            Expanded(
              child: groupedTables.isEmpty
                  ? Center(
                      child: Text(
                        'No tables found in this area',
                        style: TextStyle(color: context.textSecondaryColor),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: groupedTables.entries.map((entry) {
                        final areaName = entry.key;
                        final tablesInArea = entry.value;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Area Header Badge
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10, top: 6),
                              child: Row(
                                children: [
                                  Text(
                                    areaName,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: context.cardColor,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: context.cardBorderColor),
                                    ),
                                    child: Text(
                                      '${tablesInArea.length} Tables',
                                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Grid of tables in this area
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1.0,
                              ),
                              itemCount: tablesInArea.length,
                              itemBuilder: (context, idx) {
                                final table = tablesInArea[idx];
                                final isSelected = context.read<PosMenuProvider>().selectedTable?.id == table.id;

                                return InkWell(
                                  onTap: () => _selectTable(context, table),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _getStatusBgColor(table.availableStatus, isDark),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                            : _getStatusBorderColor(table.availableStatus, isDark),
                                        width: isSelected ? 2.5 : 1.2,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                table.tableCode,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w900,
                                                  color: _getStatusTextColor(table.availableStatus, isDark),
                                                ),
                                              ),
                                              if (table.isLocked) ...[
                                                const SizedBox(width: 4),
                                                Icon(
                                                  Icons.lock,
                                                  size: 12,
                                                  color: table.isLockedByMe ? const Color(0xFF3B82F6) : const Color(0xFFF97316),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            '${table.capacity} Seats',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _getStatusTextColor(table.availableStatus, isDark).withAlpha(180),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        if (table.isOccupied)
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              'Running (${table.occupiedPaxTotal}p)',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
                                              ),
                                              maxLines: 1,
                                            ),
                                          )
                                        else
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              'Available',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? const Color(0xFF34D399) : const Color(0xFF15803D),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
