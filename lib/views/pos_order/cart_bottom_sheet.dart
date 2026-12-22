import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../models/table_model.dart';
import '../../providers/pos_menu_provider.dart';
import '../../providers/tables_provider.dart';
import 'table_picker_sheet.dart';

class CartBottomSheet extends StatelessWidget {
  const CartBottomSheet({super.key});

  Widget _buildCartOrderTypeChip({
    required BuildContext context,
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final activeBg = isDark ? AppColors.brandBase : AppColors.brandPrimary;
    final activeFg = isDark ? const Color(0xFF0F172A) : Colors.white;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: selected ? activeFg : context.textSecondaryColor,
                ),
                const SizedBox(width: 3),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? activeFg : context.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);
    final isDark = context.isDarkMode;

    return Consumer<PosMenuProvider>(
      builder: (context, menuProvider, child) {
        final items = menuProvider.cartItems;
        final total = menuProvider.grandTotal;
        final isDineIn = menuProvider.orderType == 'dine_in';
        final selectedTable = isDineIn ? menuProvider.selectedTable : null;
        final isKotAppend = isDineIn && selectedTable?.activeOrderId != null;
        final mediaQuery = MediaQuery.of(context);
        final keyboardHeight = mediaQuery.viewInsets.bottom;
        final availableHeight = mediaQuery.size.height - keyboardHeight;
        final maxSheetHeight = (availableHeight * 0.90).clamp(200.0, mediaQuery.size.height * 0.90);

        return SafeArea(
          child: AnimatedPadding(
            padding: EdgeInsets.only(bottom: keyboardHeight),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            child: Container(
              constraints: BoxConstraints(
                maxHeight: maxSheetHeight,
              ),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isKotAppend ? 'Add KOT to Order' : 'Review Kitchen Order',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (items.isNotEmpty)
                          TextButton.icon(
                            onPressed: () => menuProvider.clearCart(),
                            icon: const Icon(Icons.delete_sweep, size: 16, color: AppColors.statusDeclined),
                            label: const Text('Clear', style: TextStyle(color: AppColors.statusDeclined, fontSize: 13)),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Order Type Selector
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.cardBorderColor),
                      ),
                      child: Row(
                        children: [
                          _buildCartOrderTypeChip(
                            context: context,
                            title: 'Dine In',
                            icon: Icons.table_restaurant,
                            selected: menuProvider.orderType == 'dine_in',
                            onTap: () => menuProvider.setOrderType('dine_in'),
                            isDark: isDark,
                          ),
                          _buildCartOrderTypeChip(
                            context: context,
                            title: 'Pickup',
                            icon: Icons.shopping_bag_outlined,
                            selected: menuProvider.orderType == 'pickup',
                            onTap: () => menuProvider.setOrderType('pickup'),
                            isDark: isDark,
                          ),
                          _buildCartOrderTypeChip(
                            context: context,
                            title: 'Delivery',
                            icon: Icons.delivery_dining,
                            selected: menuProvider.orderType == 'delivery',
                            onTap: () => menuProvider.setOrderType('delivery'),
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Table & Guest Count Selector Tile (Tapping opens TablePickerSheet)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (menuProvider.orderType == 'dine_in' && selectedTable == null)
                              ? AppColors.statusDeclined.withAlpha(isDark ? 90 : 70)
                              : context.cardBorderColor,
                          width: (menuProvider.orderType == 'dine_in' && selectedTable == null) ? 1.5 : 1.0,
                        ),
                      ),
                      child: menuProvider.orderType == 'dine_in'
                          ? Row(
                              children: [
                                // Table Selector Button
                                Expanded(
                                  child: InkWell(
                                    onTap: () async {
                                      final chosen = await TablePickerSheet.show(context);
                                      if (chosen != null) {
                                        menuProvider.setSelectedTable(chosen);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: (selectedTable != null ? (isDark ? AppColors.brandBase : AppColors.brandPrimary) : AppColors.statusDeclined)
                                                .withAlpha(isDark ? 40 : 20),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            Icons.table_restaurant,
                                            size: 20,
                                            color: selectedTable != null ? (isDark ? AppColors.brandBase : AppColors.brandPrimary) : AppColors.statusDeclined,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                selectedTable != null
                                                    ? '${selectedTable.tableCode} (${selectedTable.area})'
                                                    : 'Choose Dining Table *',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                  color: selectedTable != null ? context.textPrimaryColor : AppColors.statusDeclined,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                selectedTable != null
                                                    ? (isKotAppend ? 'Add to Order #${selectedTable.activeOrderId}' : '${selectedTable.capacity} Seats')
                                                    : 'Tap to select table',
                                                style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(Icons.arrow_drop_down, color: context.textSecondaryColor),
                                      ],
                                    ),
                                  ),
                                ),
                                Container(
                                  height: 32,
                                  width: 1,
                                  color: context.cardBorderColor,
                                  margin: const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                // Guest / Pax Counter
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('Pax', style: TextStyle(fontSize: 10, color: context.textSecondaryColor)),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.remove, size: 14),
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                          onPressed: () => menuProvider.setGuestCount(menuProvider.guestCount - 1),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 2),
                                          child: Text(
                                            '${menuProvider.guestCount}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: context.textPrimaryColor,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.add, size: 14),
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                          onPressed: () => menuProvider.setGuestCount(menuProvider.guestCount + 1),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(40),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    menuProvider.orderType == 'pickup' ? Icons.shopping_bag_outlined : Icons.delivery_dining,
                                    size: 20,
                                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        menuProvider.orderType == 'pickup' ? 'Takeaway / Pickup Order' : 'Delivery Order',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: context.textPrimaryColor,
                                        ),
                                      ),
                                      Text(
                                        'No dining table required for this order',
                                        style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Scrollable Cart Items, Instructions & Breakdown
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shopping_basket_outlined, size: 48, color: context.textMutedColor),
                                const SizedBox(height: 8),
                                Text(
                                  'Your cart is empty.\nAdd items from the menu to build the KOT.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: context.textSecondaryColor, fontSize: 13),
                                ),
                              ],
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              // Items list
                              ...items.asMap().entries.map((entry) {
                                final index = entry.key;
                                final cartItem = entry.value;

                                return Container(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: index < items.length - 1
                                            ? context.cardBorderColor
                                            : Colors.transparent,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  cartItem.item.name,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 14,
                                                    color: context.textPrimaryColor,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                if (cartItem.selectedVariationName != null ||
                                                    cartItem.selectedModifierDetails.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    [
                                                      if (cartItem.selectedVariationName != null)
                                                        cartItem.selectedVariationName!,
                                                      ...cartItem.selectedModifierDetails.map((m) {
                                                        final p = (m['price'] as num?)?.toDouble() ?? 0.0;
                                                        final n = m['name']?.toString() ?? '';
                                                        return p > 0 ? '$n (+${currencyFormat.format(p)})' : n;
                                                      }),
                                                    ].join(' • '),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: context.textSecondaryColor,
                                                    ),
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            currencyFormat.format(cartItem.subtotal),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          // Notes field
                                          Expanded(
                                            child: TextFormField(
                                              initialValue: cartItem.notes,
                                              decoration: InputDecoration(
                                                hintText: 'Cooking note (e.g. less spicy)',
                                                isDense: true,
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                  borderSide: BorderSide(color: context.cardBorderColor),
                                                ),
                                                enabledBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                  borderSide: BorderSide(color: context.cardBorderColor),
                                                ),
                                              ),
                                              style: const TextStyle(fontSize: 12),
                                              onChanged: (val) => menuProvider.updateItemNotes(
                                                cartItem.item.id,
                                                val,
                                                cartKey: cartItem.cartKey,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          // Counter
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(Icons.remove, size: 14),
                                                style: IconButton.styleFrom(
                                                  backgroundColor: isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9),
                                                  padding: EdgeInsets.zero,
                                                  minimumSize: const Size(28, 28),
                                                ),
                                                onPressed: () => menuProvider.decrementCartItem(cartItem.cartKey),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                                child: Text(
                                                  '${cartItem.quantity}',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    color: context.textPrimaryColor,
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.add, size: 14),
                                                style: IconButton.styleFrom(
                                                  backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                                  foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                                  padding: EdgeInsets.zero,
                                                  minimumSize: const Size(28, 28),
                                                ),
                                                onPressed: () => menuProvider.incrementCartItem(cartItem.cartKey),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),

                              const SizedBox(height: 12),

                              // General Order Note
                              TextFormField(
                                decoration: InputDecoration(
                                  labelText: 'Kitchen Instructions (Optional)',
                                  hintText: 'e.g. VIP guests, bring drinks first',
                                  prefixIcon: const Icon(Icons.notes, size: 18),
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: context.cardBorderColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(color: context.cardBorderColor),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                ),
                                style: const TextStyle(fontSize: 13),
                                onChanged: (val) => menuProvider.setOrderNotes(val),
                              ),

                              // Billing breakdown from server calculation
                              if (menuProvider.calculatedSubtotal != null ||
                                  menuProvider.taxes != null ||
                                  menuProvider.extraCharges != null ||
                                  (menuProvider.discount ?? 0) > 0) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: context.cardColor,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: context.cardBorderColor),
                                  ),
                                  child: Column(
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Items Subtotal', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                                          Text(
                                            currencyFormat.format(menuProvider.calculatedSubtotal ?? menuProvider.cartTotal),
                                            style: TextStyle(fontSize: 12, color: context.textPrimaryColor),
                                          ),
                                        ],
                                      ),
                                      if ((menuProvider.discount ?? 0) > 0) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                menuProvider.appliedOffers.isNotEmpty
                                                    ? 'Discount (${menuProvider.appliedOffers.join(', ')})'
                                                    : 'Offer Discount',
                                                style: const TextStyle(fontSize: 12, color: Color(0xFF059669)),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '-${currencyFormat.format(menuProvider.discount!)}',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF059669)),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (menuProvider.taxes != null) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('Taxes', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                                            Text(currencyFormat.format(menuProvider.taxes!), style: TextStyle(fontSize: 12, color: context.textPrimaryColor)),
                                          ],
                                        ),
                                      ],
                                      if (menuProvider.extraCharges != null) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('Extra Charges', style: TextStyle(fontSize: 12, color: context.textSecondaryColor)),
                                            Text(currencyFormat.format(menuProvider.extraCharges!), style: TextStyle(fontSize: 12, color: context.textPrimaryColor)),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                            ],
                          ),
                  ),

                  // Pinned Bottom Total & Full-Width Send to Kitchen Button
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      decoration: BoxDecoration(
                        color: context.surfaceColor,
                        border: Border(top: BorderSide(color: context.cardBorderColor)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(isDark ? 40 : 12),
                            blurRadius: 10,
                            offset: const Offset(0, -3),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Total & Table Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Total Bill (${items.length} ${items.length == 1 ? 'item' : 'items'})',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: context.textSecondaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        currencyFormat.format(total),
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selectedTable != null) ...[
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () async {
                                    final currentTable = await TablePickerSheet.show(context);
                                    if (currentTable != null) {
                                      menuProvider.setSelectedTable(currentTable);
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(isDark ? 40 : 20),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(90),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.table_restaurant,
                                          size: 14,
                                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Table ${selectedTable.tableCode}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.edit,
                                          size: 11,
                                          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Send to Kitchen Button (Full Width, shown last in width)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: menuProvider.isSubmitting || items.isEmpty
                                  ? null
                                  : () async {
                                      final isDineInOrder = menuProvider.orderType == 'dine_in';
                                      DiningTableModel? currentTable = isDineInOrder ? menuProvider.selectedTable : null;
                                      if (isDineInOrder && currentTable == null) {
                                        currentTable = await TablePickerSheet.show(context);
                                        if (currentTable == null) {
                                          return;
                                        }
                                        menuProvider.setSelectedTable(currentTable);
                                      }

                                      final isAppendingKot = isDineInOrder && currentTable?.activeOrderId != null;
                                      final order = await menuProvider.submitOrder();
                                      if (order != null && context.mounted) {
                                        Navigator.pop(context);
                                        // Refresh tables to reflect occupied/running state immediately
                                        context.read<TablesProvider>().fetchTables();
                                        final targetName = isDineInOrder && currentTable != null
                                            ? currentTable.tableCode
                                            : (menuProvider.orderType == 'pickup' ? 'Takeaway / Pickup' : 'Delivery');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Row(
                                              children: [
                                                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    isAppendingKot
                                                        ? 'New KOT added to $targetName (Order #${order.orderNumber})!'
                                                        : 'Order #${order.orderNumber} placed for $targetName!',
                                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            backgroundColor: AppColors.brandPrimary,
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        );
                                      } else if (context.mounted) {
                                        final err = menuProvider.lastError ?? 'Failed to send order. Please try again.';
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(err),
                                            backgroundColor: AppColors.statusDeclined,
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    },
                              icon: menuProvider.isSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : Icon(isKotAppend ? Icons.receipt_long : Icons.send_rounded, size: 18),
                              label: Text(
                                (menuProvider.orderType == 'dine_in' && selectedTable == null)
                                    ? 'Select Table & Send'
                                    : (isKotAppend ? 'Add KOT to Kitchen' : 'Send to Kitchen'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
