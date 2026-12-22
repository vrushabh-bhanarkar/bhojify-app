import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/storage_service.dart';
import '../../models/menu_item_model.dart';
import '../../providers/pos_menu_provider.dart';

class MenuCatalogScreen extends StatefulWidget {
  final Function(int tabIndex)? onNavigateTab;
  final int posTabIndex;

  const MenuCatalogScreen({
    super.key,
    this.onNavigateTab,
    this.posTabIndex = 2,
  });

  @override
  State<MenuCatalogScreen> createState() => _MenuCatalogScreenState();
}

class _MenuCatalogScreenState extends State<MenuCatalogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int? _selectedCatId;
  String _availabilityFilter = 'all'; // 'all', 'available', 'unavailable'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showDishDetails(BuildContext context, MenuItemModel item) {
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);
    final isDark = context.isDarkMode;
    int orderQty = 1;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final menuProvider = context.watch<PosMenuProvider>();
          final currentItem = menuProvider.menuItems.firstWhere(
            (it) => it.id == item.id,
            orElse: () => item,
          );

          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: context.cardBorderColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(25),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(50),
                        ),
                      ),
                      child: Icon(
                        _getCategoryIcon(currentItem.categoryName),
                        color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: context.cardBorderColor),
                            ),
                            child: Text(
                              currentItem.categoryName.isNotEmpty ? currentItem.categoryName.toUpperCase() : 'MENU DISH',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            currentItem.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currencyFormat.format(currentItem.price),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (currentItem.description.isNotEmpty) ...[
                  Text(
                    'Description & Ingredients',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    currentItem.description,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: context.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                // Availability Toggle Row
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.cardBorderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        currentItem.isAvailable ? Icons.check_circle_outline : Icons.block,
                        color: currentItem.isAvailable ? AppColors.statusCompleted : AppColors.statusDeclined,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentItem.isAvailable ? 'Kitchen Status: Available' : 'Kitchen Status: 86\'d (Sold Out)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: currentItem.isAvailable ? AppColors.statusCompleted : AppColors.statusDeclined,
                              ),
                            ),
                            Text(
                              currentItem.isAvailable ? 'Guests & waiters can order this dish' : 'Item marked unavailable for ordering',
                              style: TextStyle(fontSize: 11, color: context.textMutedColor),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: currentItem.isAvailable,
                        activeThumbColor: AppColors.statusCompleted,
                        onChanged: (val) {
                          menuProvider.toggleItemAvailability(currentItem.id);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Quantity and Add to Cart Row
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.cardBorderColor),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove, size: 18),
                            onPressed: orderQty > 1 ? () => setModalState(() => orderQty--) : null,
                          ),
                          Text(
                            '$orderQty',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add, size: 18),
                            onPressed: () => setModalState(() => orderQty++),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.add_shopping_cart, size: 18),
                        label: Text(
                          currentItem.isAvailable
                              ? 'Add $orderQty to POS (${currencyFormat.format(currentItem.price * orderQty)})'
                              : 'Item Sold Out',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: currentItem.isAvailable ? AppColors.brandPrimary : Colors.grey,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: currentItem.isAvailable
                            ? () {
                                for (int i = 0; i < orderQty; i++) {
                                  menuProvider.addToCart(currentItem);
                                }
                                Navigator.pop(ctx);
                                _showAddedToCartBanner(context, currentItem.name, orderQty);
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAddedToCartBanner(BuildContext context, String itemName, int qty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added $qty× $itemName to POS cart'),
        behavior: SnackBarBehavior.floating,
        action: widget.onNavigateTab != null
            ? SnackBarAction(
                label: 'GO TO POS',
                textColor: AppColors.brandBase,
                onPressed: () => widget.onNavigateTab!(widget.posTabIndex),
              )
            : null,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  IconData _getCategoryIcon(String categoryName) {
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

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final currencySymbol = StorageService.instance.currencySymbol;
    final currencyFormat = NumberFormat.currency(symbol: currencySymbol, decimalDigits: 2);

    return Consumer<PosMenuProvider>(
      builder: (context, provider, child) {
        final categories = provider.categories;
        final allItems = provider.menuItems;
        final cartCount = provider.cartCount;

        // Filter items
        final filteredList = allItems.where((item) {
          if (_selectedCatId != null && item.categoryId != _selectedCatId) {
            return false;
          }
          if (_availabilityFilter == 'available' && !item.isAvailable) {
            return false;
          }
          if (_availabilityFilter == 'unavailable' && item.isAvailable) {
            return false;
          }
          if (_searchCtrl.text.isNotEmpty) {
            final q = _searchCtrl.text.toLowerCase();
            final matchName = item.name.toLowerCase().contains(q);
            final matchDesc = item.description.toLowerCase().contains(q);
            if (!matchName && !matchDesc) return false;
          }
          return true;
        }).toList();

        final totalCount = allItems.length;
        final availableCount = provider.availableItemCount;
        final unavailableCount = provider.unavailableItemCount;

        return Scaffold(
          backgroundColor: context.scaffoldBg,
          body: Column(
            children: [
              // Search & Stats Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: Column(
                  children: [
                    // Search bar
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search dishes, drinks, ingredients...',
                        hintStyle: TextStyle(fontSize: 14, color: context.textMutedColor),
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                        filled: true,
                        fillColor: context.cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: context.cardBorderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: context.cardBorderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: isDark ? AppColors.brandBase : AppColors.brandPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Quick Stats & Availability Filter Pills
                    Row(
                      children: [
                        Text(
                          '$totalCount dishes ($availableCount available)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.textSecondaryColor,
                          ),
                        ),
                        const Spacer(),
                        _buildFilterBadge(
                          label: 'All',
                          selected: _availabilityFilter == 'all',
                          onTap: () => setState(() => _availabilityFilter = 'all'),
                          isDark: isDark,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterBadge(
                          label: 'Available',
                          selected: _availabilityFilter == 'available',
                          color: AppColors.statusCompleted,
                          onTap: () => setState(() => _availabilityFilter = 'available'),
                          isDark: isDark,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterBadge(
                          label: '86\'d ($unavailableCount)',
                          selected: _availabilityFilter == 'unavailable',
                          color: AppColors.statusDeclined,
                          onTap: () => setState(() => _availabilityFilter = 'unavailable'),
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Horizontal Category Chips
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: context.surfaceColor,
                  border: Border(bottom: BorderSide(color: context.cardBorderColor)),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('All (${allItems.length})'),
                        selected: _selectedCatId == null,
                        selectedColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                        backgroundColor: context.cardColor,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: _selectedCatId == null ? FontWeight.bold : FontWeight.normal,
                          color: _selectedCatId == null
                              ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                              : context.textPrimaryColor,
                        ),
                        side: BorderSide(
                          color: _selectedCatId == null
                              ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                              : context.cardBorderColor,
                        ),
                        onSelected: (_) => setState(() => _selectedCatId = null),
                      ),
                    ),
                    ...categories.map((cat) {
                      final isSelected = _selectedCatId == cat.id;
                      final count = allItems.where((i) => i.categoryId == cat.id).length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${cat.name} ($count)'),
                          selected: isSelected,
                          selectedColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          backgroundColor: context.cardColor,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected
                                ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                : context.textPrimaryColor,
                          ),
                          side: BorderSide(
                            color: isSelected
                                ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                : context.cardBorderColor,
                          ),
                          onSelected: (_) => setState(() => _selectedCatId = cat.id),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // Dish Items List
              Expanded(
                child: provider.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filteredList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.restaurant_menu, size: 48, color: context.textMutedColor),
                                const SizedBox(height: 12),
                                Text(
                                  'No dishes found in menu',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Try searching for another dish or clearing filters',
                                  style: TextStyle(fontSize: 13, color: context.textMutedColor),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            itemCount: filteredList.length,
                            itemBuilder: (context, index) {
                              final item = filteredList[index];
                              return _buildDishCard(context, item, currencyFormat, isDark, provider);
                            },
                          ),
              ),
            ],
          ),
          bottomNavigationBar: cartCount > 0 && widget.onNavigateTab != null
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.surfaceColor,
                    border: Border(top: BorderSide(color: context.cardBorderColor)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(isDark ? 50 : 20),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(20),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.shopping_cart,
                              size: 16,
                              color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$cartCount items',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.point_of_sale, size: 16),
                        label: Text(
                          'Open POS Terminal (${currencyFormat.format(provider.grandTotal)})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => widget.onNavigateTab!(widget.posTabIndex),
                      ),
                    ],
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildFilterBadge({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
    Color? color,
  }) {
    final activeColor = color ?? (isDark ? AppColors.brandBase : AppColors.brandPrimary);
    final activeFg = selected
        ? ((activeColor == AppColors.brandBase) ? const Color(0xFF1E1B4B) : Colors.white)
        : context.textPrimaryColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? activeColor : context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? activeColor : context.cardBorderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: activeFg,
          ),
        ),
      ),
    );
  }

  Widget _buildDietaryIndicator(String type) {
    final t = type.toLowerCase();
    final isVeg = t == 'veg';
    final isEgg = t == 'egg';
    final color = isVeg ? const Color(0xFF16A34A) : (isEgg ? const Color(0xFFD97706) : const Color(0xFFDC2626));

    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(3),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: color,
          shape: isVeg || isEgg ? BoxShape.circle : BoxShape.rectangle,
        ),
      ),
    );
  }

  Widget _buildDishCard(
    BuildContext context,
    MenuItemModel item,
    NumberFormat currencyFormat,
    bool isDark,
    PosMenuProvider provider,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: context.cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: item.isAvailable ? context.cardBorderColor : AppColors.statusDeclined.withAlpha(60),
        ),
      ),
      child: InkWell(
        onTap: () => _showDishDetails(context, item),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Dish Icon / Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: item.isAvailable
                        ? (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(20)
                        : Colors.grey.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: item.image != null && item.image!.isNotEmpty
                      ? Image.network(
                          item.image!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            _getCategoryIcon(item.categoryName),
                            color: item.isAvailable
                                ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                : Colors.grey,
                            size: 26,
                          ),
                        )
                      : Icon(
                          _getCategoryIcon(item.categoryName),
                          color: item.isAvailable
                              ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                              : Colors.grey,
                          size: 26,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              // Name, Category, Price & Description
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
                              fontWeight: FontWeight.bold,
                              color: item.isAvailable
                                  ? context.textPrimaryColor
                                  : context.textMutedColor,
                            ),
                          ),
                        ),
                        Text(
                          currencyFormat.format(item.price),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: item.isAvailable
                                ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                : context.textMutedColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (item.categoryName.isNotEmpty)
                      Text(
                        item.categoryName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textMutedColor,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    // Availability Status & Actions
                    Row(
                      children: [
                        // Availability status chip
                        InkWell(
                          onTap: () => provider.toggleItemAvailability(item.id),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: item.isAvailable
                                  ? AppColors.statusCompleted.withAlpha(20)
                                  : AppColors.statusDeclined.withAlpha(20),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: item.isAvailable
                                    ? AppColors.statusCompleted.withAlpha(60)
                                    : AppColors.statusDeclined.withAlpha(60),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: item.isAvailable
                                        ? AppColors.statusCompleted
                                        : AppColors.statusDeclined,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  item.isAvailable ? 'Available' : '86\'d (Sold Out)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: item.isAvailable
                                        ? AppColors.statusCompleted
                                        : AppColors.statusDeclined,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Add to POS Cart button
                        SizedBox(
                          height: 32,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.add, size: 14),
                            label: const Text('Add to Order', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: item.isAvailable
                                  ? (isDark ? AppColors.brandBase : AppColors.brandPrimary)
                                  : Colors.grey.withAlpha(100),
                              foregroundColor: item.isAvailable
                                  ? (isDark ? const Color(0xFF1E1B4B) : Colors.white)
                                  : Colors.white60,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: item.isAvailable
                                ? () {
                                    provider.addToCart(item);
                                    _showAddedToCartBanner(context, item.name, 1);
                                  }
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
