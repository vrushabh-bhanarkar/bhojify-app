import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../providers/pos_menu_provider.dart';
import 'cart_bottom_sheet.dart';
import 'table_picker_sheet.dart';

class PosMenuScreen extends StatelessWidget {
  const PosMenuScreen({super.key});

  Widget _buildDietaryIndicator(String type) {
    final t = type.toLowerCase();
    final isVeg = t == 'veg';
    final isEgg = t == 'egg';
    final color = isVeg ? const Color(0xFF16A34A) : (isEgg ? const Color(0xFFD97706) : const Color(0xFFDC2626));

    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(3),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(
          color: color,
          shape: isVeg || isEgg ? BoxShape.circle : BoxShape.rectangle,
        ),
      ),
    );
  }

  void _openCart(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CartBottomSheet(),
    );
  }

  IconData _getItemIcon(String categoryName) {
    final cat = categoryName.toLowerCase();
    if (cat.contains('appetizer') || cat.contains('starter') || cat.contains('snack')) {
      return Icons.tapas;
    } else if (cat.contains('steak') || cat.contains('meat') || cat.contains('grill')) {
      return Icons.kebab_dining;
    } else if (cat.contains('pasta') || cat.contains('noodle') || cat.contains('risotto')) {
      return Icons.ramen_dining;
    } else if (cat.contains('pizza')) {
      return Icons.local_pizza;
    } else if (cat.contains('dessert') || cat.contains('cake') || cat.contains('sweet')) {
      return Icons.icecream;
    } else if (cat.contains('drink') || cat.contains('beverage') || cat.contains('coffee') || cat.contains('tea')) {
      return Icons.local_cafe;
    } else if (cat.contains('wine') || cat.contains('bar') || cat.contains('beer') || cat.contains('cocktail')) {
      return Icons.wine_bar;
    }
    return Icons.restaurant;
  }

  Widget _buildOrderTypeOption({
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
                  size: 15,
                  color: selected ? activeFg : context.textSecondaryColor,
                ),
                const SizedBox(width: 5),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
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

  void _showTableSelector(BuildContext context, PosMenuProvider menuProvider) async {
    final chosen = await TablePickerSheet.show(context);
    if (chosen != null) {
      menuProvider.setSelectedTable(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);
    final isDark = context.isDarkMode;

    return Consumer<PosMenuProvider>(
      builder: (context, menuProvider, child) {
        final categories = menuProvider.categories;
        final items = menuProvider.filteredItems;
        final selectedTable = menuProvider.selectedTable;
        final cartCount = menuProvider.cartCount;
        final cartTotal = menuProvider.cartTotal;

        return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: Column(
            children: [
              // Top Table & Search bar
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: Column(
                  children: [
                    // Order Type Segmented Selector
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.cardBorderColor),
                      ),
                      child: Row(
                        children: [
                          _buildOrderTypeOption(
                            context: context,
                            title: 'Dine In',
                            icon: Icons.table_restaurant,
                            selected: menuProvider.orderType == 'dine_in',
                            onTap: () => menuProvider.setOrderType('dine_in'),
                            isDark: isDark,
                          ),
                          _buildOrderTypeOption(
                            context: context,
                            title: 'Pickup',
                            icon: Icons.shopping_bag_outlined,
                            selected: menuProvider.orderType == 'pickup',
                            onTap: () => menuProvider.setOrderType('pickup'),
                            isDark: isDark,
                          ),
                          _buildOrderTypeOption(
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

                    Row(
                      children: [
                        // Table selector button / Order type badge
                        InkWell(
                          onTap: menuProvider.orderType == 'dine_in'
                              ? () => _showTableSelector(context, menuProvider)
                              : null,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 150),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: menuProvider.orderType != 'dine_in'
                                  ? (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(30)
                                  : (selectedTable != null
                                      ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                      : context.cardColor),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: menuProvider.orderType != 'dine_in'
                                    ? (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(80)
                                    : (selectedTable != null
                                        ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                        : context.cardBorderColor),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  menuProvider.orderType == 'pickup'
                                      ? Icons.shopping_bag_outlined
                                      : (menuProvider.orderType == 'delivery'
                                          ? Icons.delivery_dining
                                          : Icons.table_restaurant),
                                  size: 16,
                                  color: menuProvider.orderType != 'dine_in'
                                      ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                      : (selectedTable != null ? (isDark ? const Color(0xFF1E1B4B) : Colors.white) : (isDark ? AppColors.brandBase : AppColors.brandPrimary)),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    menuProvider.orderType == 'pickup'
                                        ? 'Pickup'
                                        : (menuProvider.orderType == 'delivery'
                                            ? 'Delivery'
                                            : (selectedTable != null ? selectedTable.tableNumber : 'Choose Table')),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: menuProvider.orderType != 'dine_in'
                                          ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                          : (selectedTable != null ? (isDark ? const Color(0xFF1E1B4B) : Colors.white) : context.textPrimaryColor),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (menuProvider.orderType == 'dine_in') ...[
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    size: 16,
                                    color: selectedTable != null ? (isDark ? const Color(0xFF1E1B4B) : Colors.white) : context.textSecondaryColor,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Search Field
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'Search dishes...',
                                prefixIcon: Icon(Icons.search, size: 18, color: context.textSecondaryColor),
                                contentPadding: EdgeInsets.zero,
                                isDense: true,
                              ),
                              onChanged: (val) => menuProvider.setSearchQuery(val),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Categories slider
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text(
                              'All Items',
                              style: TextStyle(
                                fontWeight: menuProvider.selectedCategoryId == null ? FontWeight.bold : FontWeight.normal,
                                color: menuProvider.selectedCategoryId == null
                                    ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                    : context.textPrimaryColor,
                              ),
                            ),
                            selected: menuProvider.selectedCategoryId == null,
                            selectedColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            backgroundColor: context.cardColor,
                            side: BorderSide(
                              color: menuProvider.selectedCategoryId == null
                                  ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                  : context.cardBorderColor,
                            ),
                            onSelected: (_) => menuProvider.selectCategory(null),
                          ),
                          const SizedBox(width: 8),
                          ...categories.map((cat) {
                            final isSelected = menuProvider.selectedCategoryId == cat.id;
                            final count = menuProvider.menuItems.where((i) => i.categoryId == cat.id).length;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  count > 0 ? '${cat.name} ($count)' : cat.name,
                                  style: TextStyle(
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
                                  color: isSelected
                                      ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                      : context.cardBorderColor,
                                ),
                                onSelected: (_) => menuProvider.selectCategory(cat.id),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    if (menuProvider.offers.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.orange.withAlpha(100)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.local_offer, color: Colors.orange, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                menuProvider.offers.map((o) => o.name).join(', '),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Banner when Dine In is selected and no table is chosen
              if (menuProvider.orderType == 'dine_in' && selectedTable == null)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(80),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.table_restaurant,
                        size: 18,
                        color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No table selected for this dine-in order',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.textPrimaryColor,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => _showTableSelector(context, menuProvider),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Select Table', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),

              // Menu Items List
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'No menu items found.',
                          style: TextStyle(color: context.textSecondaryColor),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isInCart = menuProvider.cartItems.any((c) => c.item.id == item.id);
                          final cartItem = isInCart
                              ? menuProvider.cartItems.firstWhere((c) => c.item.id == item.id)
                              : null;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: context.cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: context.cardBorderColor),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Icon / Category badge
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: context.cardBorderColor),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: item.image != null && item.image!.isNotEmpty
                                          ? Image.network(
                                              item.image!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) => Icon(
                                                _getItemIcon(item.categoryName),
                                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                                size: 24,
                                              ),
                                            )
                                          : Icon(
                                              _getItemIcon(item.categoryName),
                                              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                              size: 24,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),

                                  // Details
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            _buildDietaryIndicator(item.type),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                item.name,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: context.textPrimaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.description,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: context.textSecondaryColor,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          currencyFormat.format(item.price),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Add button / counter
                                  if (isInCart) ...[
                                    Container(
                                      decoration: BoxDecoration(
                                        color: isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: context.cardBorderColor),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.remove, size: 16),
                                            visualDensity: VisualDensity.compact,
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                            onPressed: () => menuProvider.decrementQuantity(item.id),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            child: Text(
                                              '${cartItem?.quantity ?? 0}',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: context.textPrimaryColor,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.add, size: 16),
                                            visualDensity: VisualDensity.compact,
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                            onPressed: () => menuProvider.addToCart(item),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else if (!item.isAvailable) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.statusDeclined.withAlpha(20),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.statusDeclined.withAlpha(60)),
                                      ),
                                      child: const Text(
                                        'Sold Out',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.statusDeclined,
                                        ),
                                      ),
                                    ),
                                  ] else ...[
                                    ElevatedButton.icon(
                                      onPressed: () => menuProvider.addToCart(item),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Add'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
                                        foregroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                        side: BorderSide(
                                          color: isDark ? AppColors.cardBorderDark : AppColors.cardBorderLight,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Persistent Bottom Cart Bar
              if (cartCount > 0)
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: context.surfaceColor,
                      border: Border(top: BorderSide(color: context.cardBorderColor)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(isDark ? 50 : 20),
                          blurRadius: 10,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$cartCount',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: selectedTable == null ? () => _showTableSelector(context, menuProvider) : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selectedTable != null ? 'Table ${selectedTable.tableCode}' : '⚠️ Choose table',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: selectedTable != null ? FontWeight.normal : FontWeight.bold,
                                    color: selectedTable != null ? context.textSecondaryColor : AppColors.statusDeclined,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    currencyFormat.format(cartTotal),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: context.textPrimaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: ElevatedButton.icon(
                            onPressed: () => _openCart(context),
                            icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Review Order', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
