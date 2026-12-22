import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';
import '../models/menu_item_model.dart';
import '../models/table_model.dart';
import '../models/order_model.dart';
import '../models/offer_model.dart';

class PosMenuProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final AudioService _audio = AudioService();
  final StorageService _storage = StorageService.instance;

  List<Map<String, dynamic>> _menus = [];
  int? _selectedMenuId;

  List<CategoryModel> _categories = [];
  List<MenuItemModel> _menuItems = [];
  List<OfferModel> _offers = [];
  bool _isLoading = false;

  int? _selectedCategoryId;
  String _searchQuery = '';
  String _selectedType = 'all'; // 'all', 'veg', 'non_veg', 'egg'
  String _orderType = 'dine_in'; // 'dine_in', 'pickup', 'delivery'

  // Order Cart state (keyed by item+variation+modifiers cartKey)
  final Map<String, CartItemModel> _cart = {};
  DiningTableModel? _selectedTable;
  int _guestCount = 2;
  String _orderNotes = '';
  bool _isSubmitting = false;
  String? _lastError;

  // Server calculated billing breakdown
  double? _calculatedSubtotal;
  double? _calculatedTaxes;
  double? _calculatedExtraCharges;
  double? _calculatedDiscount;
  double? _calculatedGrandTotal;
  List<String> _appliedOffers = const [];

  bool get _canFetch =>
      _storage.isDemoMode ||
      (_storage.waiterUser != null &&
          _storage.token != null &&
          _storage.token!.isNotEmpty &&
          _storage.token != 'offline-fallback-token');

  PosMenuProvider({bool autoLoad = true}) {
    if (autoLoad && _canFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        loadMenu();
      });
    }
  }

  List<Map<String, dynamic>> get menus => _menus;
  int? get selectedMenuId => _selectedMenuId;
  List<CategoryModel> get categories => _categories;
  List<MenuItemModel> get menuItems => _menuItems;
  List<OfferModel> get offers => _offers;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  int? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  String get selectedType => _selectedType;

  String get orderType => _orderType;

  void setOrderType(String type) {
    if (_orderType == type) return;
    _orderType = type;
    if (type != 'dine_in' && _selectedTable != null) {
      if (_selectedTable!.id > 0) {
        _api.unlockTable(_selectedTable!.id);
      }
      _selectedTable = null;
    }
    _recalculateTotals();
    notifyListeners();
  }

  DiningTableModel? get selectedTable => _selectedTable;
  int get guestCount => _guestCount;
  String get orderNotes => _orderNotes;
  List<CartItemModel> get cartItems => _cart.values.toList();
  int get cartCount => _cart.values.fold(0, (sum, it) => sum + it.quantity);
  double get cartTotal => _cart.values.fold(0.0, (sum, it) => sum + it.subtotal);

  double get grandTotal => _calculatedGrandTotal ?? cartTotal;
  double? get calculatedSubtotal => _calculatedSubtotal;
  double? get taxes => _calculatedTaxes;
  double? get extraCharges => _calculatedExtraCharges;
  double? get discount => _calculatedDiscount;
  List<String> get appliedOffers => _appliedOffers;
  String? get lastError => _lastError;

  int itemQuantityInCart(int itemId) =>
      _cart.values.where((c) => c.item.id == itemId).fold(0, (sum, c) => sum + c.quantity);

  List<MenuItemModel> get filteredItems {
    return _menuItems.where((item) {
      if (_selectedCategoryId != null && item.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_selectedType != 'all') {
        if (_selectedType == 'veg' && !item.isVeg) return false;
        if (_selectedType == 'non_veg' && !item.isNonVeg) return false;
        if (_selectedType == 'egg' && !item.isEgg) return false;
      }
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchName = item.name.toLowerCase().contains(query);
        final matchDesc = item.description.toLowerCase().contains(query);
        return matchName || matchDesc;
      }
      return true;
    }).toList();
  }

  void selectMenu(int? menuId) {
    _selectedMenuId = menuId;
    loadMenu();
  }

  void selectCategory(int? categoryId) {
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setTypeFilter(String type) {
    _selectedType = type;
    notifyListeners();
  }

  void setSelectedTable(DiningTableModel? table) {
    // If releasing previous table, unlock it
    if (_selectedTable != null && _selectedTable!.id != table?.id) {
      _api.unlockTable(_selectedTable!.id);
    }
    _selectedTable = table;
    if (table != null) {
      final orderTypeChanged = _orderType != 'dine_in';
      if (orderTypeChanged) {
        _orderType = 'dine_in';
      }
      // Automatically lock table for this waiter when entering POS
      _api.lockTable(table.id);
      if (table.guestCount > 0) {
        _guestCount = table.guestCount.clamp(1, 30);
      } else if (table.occupiedPaxTotal > 0) {
        _guestCount = table.occupiedPaxTotal.clamp(1, 30);
      }
      if (orderTypeChanged && _cart.isNotEmpty) {
        _recalculateTotals();
      }
    }
    notifyListeners();
  }

  void setGuestCount(int count) {
    _guestCount = count.clamp(1, 30);
    notifyListeners();
  }

  void setOrderNotes(String notes) {
    _orderNotes = notes;
    notifyListeners();
  }

  void addToCart(
    MenuItemModel item, {
    int quantity = 1,
    int? variationId,
    String? variationName,
    double? variationPrice,
    List<int> modifierIds = const [],
    List<Map<String, dynamic>> modifierDetails = const [],
  }) {
    final candidate = CartItemModel(
      item: item,
      quantity: quantity,
      selectedVariationId: variationId,
      selectedVariationName: variationName,
      selectedVariationPrice: variationPrice,
      selectedModifiers: modifierIds,
      selectedModifierDetails: modifierDetails,
    );
    final key = candidate.cartKey;
    if (_cart.containsKey(key)) {
      _cart[key]!.quantity += quantity;
    } else {
      _cart[key] = candidate;
    }
    _recalculateTotals();
    notifyListeners();
  }

  void incrementCartItem(String cartKey) {
    final entry = _cart[cartKey];
    if (entry == null) return;
    entry.quantity++;
    _recalculateTotals();
    notifyListeners();
  }

  void decrementCartItem(String cartKey) {
    final entry = _cart[cartKey];
    if (entry == null) return;
    if (entry.quantity > 1) {
      entry.quantity--;
    } else {
      _cart.remove(cartKey);
    }
    _recalculateTotals();
    notifyListeners();
  }

  void decrementQuantity(int itemId, {String? cartKey}) {
    final targetKey = cartKey ??
        _cart.entries
            .where((e) => e.value.item.id == itemId)
            .map((e) => e.key)
            .lastOrNull;
    if (targetKey == null) return;
    decrementCartItem(targetKey);
  }

  void updateItemNotes(int itemId, String notes, {String? cartKey}) {
    final targetKey = cartKey ??
        _cart.entries
            .where((e) => e.value.item.id == itemId)
            .map((e) => e.key)
            .firstOrNull;
    if (targetKey != null && _cart.containsKey(targetKey)) {
      _cart[targetKey]!.notes = notes;
      notifyListeners();
    }
  }

  void removeFromCart(int itemId, {String? cartKey}) {
    if (cartKey != null) {
      _cart.remove(cartKey);
    } else {
      _cart.removeWhere((_, v) => v.item.id == itemId);
    }
    _recalculateTotals();
    notifyListeners();
  }

  int get availableItemCount => _menuItems.where((i) => i.isAvailable).length;
  int get unavailableItemCount => _menuItems.where((i) => !i.isAvailable).length;

  void toggleItemAvailability(int itemId) {
    final index = _menuItems.indexWhere((it) => it.id == itemId);
    if (index != -1) {
      final current = _menuItems[index];
      _menuItems[index] = current.copyWith(isAvailable: !current.isAvailable);
      notifyListeners();
    }
  }

  void _resetCalculatedTotals() {
    _calculatedSubtotal = null;
    _calculatedTaxes = null;
    _calculatedExtraCharges = null;
    _calculatedDiscount = null;
    _calculatedGrandTotal = null;
    _appliedOffers = const [];
  }

  static double? _parseNum(dynamic val) {
    if (val == null) return null;
    if (val is num) return val.toDouble();
    final cleaned = val.toString().replaceAll(RegExp(r'[^0-9.\-]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static double? _pickNum(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      if (map.containsKey(k) && map[k] != null) {
        final parsed = _parseNum(map[k]);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  void clearCart() {
    _cart.clear();
    _orderNotes = '';
    _resetCalculatedTotals();
    if (_selectedTable != null) {
      _api.unlockTable(_selectedTable!.id);
    }
    notifyListeners();
  }

  /// Recalculates cart total using POST /api/v1/waiter/pos/calculate-total
  Future<void> _recalculateTotals() async {
    if (_cart.isEmpty) {
      _resetCalculatedTotals();
      return;
    }

    try {
      final payload = {
        'order_type': _orderType,
        'items': _cart.values.map((c) => c.toOrderItemJson()).toList(),
      };
      final res = await _api.calculatePosTotal(payload);
      if (res != null) {
        final totalsMap = res['totals'] is Map<String, dynamic>
            ? res['totals'] as Map<String, dynamic>
            : (res['summary'] is Map<String, dynamic> ? res['summary'] as Map<String, dynamic> : res);

        _calculatedSubtotal = _pickNum(totalsMap, ['subtotal', 'sub_total', 'items_subtotal']) ??
            _pickNum(res, ['subtotal', 'sub_total', 'items_subtotal']);
        _calculatedTaxes = _pickNum(totalsMap, ['total_tax_amount', 'taxes_amount', 'tax_amount', 'tax']) ??
            _pickNum(res, ['total_tax_amount', 'taxes_amount', 'tax_amount', 'tax']);
        _calculatedExtraCharges = _pickNum(totalsMap, ['service_total', 'extra_charges', 'extra_charges_amount']) ??
            _pickNum(res, ['service_total', 'extra_charges', 'extra_charges_amount']);
        _calculatedDiscount = _pickNum(totalsMap, ['discount_amount', 'discount', 'offer_discount_amount', 'offer_discount']) ??
            _pickNum(res, ['discount_amount', 'discount', 'offer_discount_amount', 'offer_discount']);
        _calculatedGrandTotal = _pickNum(totalsMap, ['total', 'grand_total', 'net_total', 'payable_amount']) ??
            _pickNum(res, ['total', 'grand_total', 'net_total', 'payable_amount']);

        final rawOffers = res['applied_offers'] ?? totalsMap['applied_offers'] ?? res['offers'];
        final offerNames = <String>[];
        if (rawOffers is List) {
          for (final o in rawOffers) {
            if (o is Map && o['name'] != null) {
              offerNames.add(o['name'].toString());
            } else if (o != null && o.toString().isNotEmpty) {
              offerNames.add(o.toString());
            }
          }
        } else if (res['offer_name'] != null && res['offer_name'].toString().isNotEmpty) {
          offerNames.add(res['offer_name'].toString());
        }
        _appliedOffers = offerNames;
        notifyListeners();
      }
    } catch (_) {
      // Silently fall back to client-side total
    }
  }

  /// Load POS Menus, Categories, and Items from /api/v1/waiter/pos/*
  Future<void> loadMenu() async {
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Fetch active menus (optional)
      try {
        _menus = await _api.getPosMenus();
        if (_menus.isNotEmpty && _selectedMenuId == null) {
          _selectedMenuId = _menus.first['id'] as int?;
        }
      } catch (e) {
        debugPrint('Menus fetch skipped: $e');
      }

      // 2. Fetch categories
      _categories = await _api.getPosCategories(menuId: _selectedMenuId);

      // 3. Fetch items
      _menuItems = await _api.getPosItems(menuId: _selectedMenuId);
      
      // 4. Fetch offers
      _offers = await _api.getOffers();
    } catch (e) {
      debugPrint('Error loading POS menu: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Submit Order or Append KOT to existing running order
  Future<OrderModel?> submitOrder() async {
    _lastError = null;
    if (_orderType == 'dine_in' && _selectedTable == null) {
      _lastError = 'Please select a dining table for Dine In.';
      return null;
    }
    if (_cart.isEmpty) {
      _lastError = 'Your cart is empty. Please add items before submitting.';
      return null;
    }

    final waiter = _storage.waiterUser;
    final waiterId = waiter?.id ?? 9;
    final waiterName = waiter?.name ?? 'Waiter';

    _isSubmitting = true;
    notifyListeners();

    try {
      final itemsJson = _cart.values.map((it) => it.toOrderItemJson()).toList();
      OrderModel? order;

      // If Dine In and the table already has an active running order, append KOT!
      if (_orderType == 'dine_in' && _selectedTable != null && _selectedTable!.activeOrderId != null) {
        try {
          order = await _api.addKotToOrder(
            _selectedTable!.activeOrderId!,
            itemsJson,
            notes: _orderNotes.isNotEmpty ? _orderNotes : null,
          );
          order ??= await _api.getPosOrderDetail(_selectedTable!.activeOrderId!);
        } catch (kotErr) {
          debugPrint('addKotToOrder error, attempting fresh order fallback: $kotErr');
          final errStr = kotErr.toString().toLowerCase();
          if (errStr.contains('not found') ||
              errStr.contains('closed') ||
              errStr.contains('completed') ||
              errStr.contains('cancelled') ||
              errStr.contains('404')) {
            // Order is no longer open on server, fallback to creating fresh order
            order = null;
          } else {
            rethrow;
          }
        }
      }

      final isDineIn = _orderType == 'dine_in';
      final effectiveTableId = isDineIn ? (_selectedTable?.id ?? 0) : 0;
      final effectiveTableNum = isDineIn
          ? (_selectedTable?.tableNumber ?? 'Table')
          : (_orderType == 'pickup' ? 'Pickup' : 'Delivery');
      final effectiveGuestCount = isDineIn ? _guestCount : 1;

      // Otherwise, create new Order & KOT via POST /api/v1/waiter/pos/orders
      order ??= await _api.submitOrder(
        tableId: effectiveTableId,
        tableNumber: effectiveTableNum,
        waiterId: waiterId,
        waiterName: waiterName,
        guestCount: effectiveGuestCount,
        orderType: _orderType,
        notes: _orderNotes.isNotEmpty ? _orderNotes : null,
        items: itemsJson,
      );

      if (order != null) {
        _audio.playSuccess();
        final finishedTableId = isDineIn ? _selectedTable?.id : null;
        _cart.clear();
        _orderNotes = '';
        _resetCalculatedTotals();
        // Keep table active state in sync if a table was used
        if (isDineIn && _selectedTable != null) {
          _selectedTable = _selectedTable!.copyWith(
            activeOrderId: order.id,
            status: 'occupied',
            availableStatus: 'running',
          );
          if (finishedTableId != null && finishedTableId > 0) {
            await _api.unlockTable(finishedTableId);
          }
        }
      }
      return order;
    } catch (e) {
      debugPrint('Submit order error: $e');
      _lastError = e.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
