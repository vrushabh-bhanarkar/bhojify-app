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

  // Order Cart state
  final Map<int, CartItemModel> _cart = {};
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
    _orderType = type;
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
  String? get lastError => _lastError;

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
      // Automatically lock table for this waiter when entering POS
      _api.lockTable(table.id);
      if (table.guestCount > 0) {
        _guestCount = table.guestCount;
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

  void addToCart(MenuItemModel item) {
    if (_cart.containsKey(item.id)) {
      _cart[item.id]!.quantity++;
    } else {
      _cart[item.id] = CartItemModel(item: item, quantity: 1);
    }
    _recalculateTotals();
    notifyListeners();
  }

  void decrementQuantity(int itemId) {
    if (!_cart.containsKey(itemId)) return;
    if (_cart[itemId]!.quantity > 1) {
      _cart[itemId]!.quantity--;
    } else {
      _cart.remove(itemId);
    }
    _recalculateTotals();
    notifyListeners();
  }

  void updateItemNotes(int itemId, String notes) {
    if (_cart.containsKey(itemId)) {
      _cart[itemId]!.notes = notes;
      notifyListeners();
    }
  }

  void removeFromCart(int itemId) {
    _cart.remove(itemId);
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

  void clearCart() {
    _cart.clear();
    _orderNotes = '';
    _calculatedSubtotal = null;
    _calculatedTaxes = null;
    _calculatedExtraCharges = null;
    _calculatedDiscount = null;
    _calculatedGrandTotal = null;
    if (_selectedTable != null) {
      _api.unlockTable(_selectedTable!.id);
    }
    notifyListeners();
  }

  /// Recalculates cart total using POST /api/v1/waiter/pos/calculate-total
  Future<void> _recalculateTotals() async {
    if (_cart.isEmpty) {
      _calculatedGrandTotal = null;
      return;
    }

    try {
      final payload = {
        'order_type': _orderType,
        'items': _cart.values.map((c) => c.toOrderItemJson()).toList(),
      };
      final res = await _api.calculatePosTotal(payload);
      if (res != null) {
        _calculatedSubtotal = (res['subtotal'] ?? res['sub_total'] as num?)?.toDouble();
        _calculatedTaxes = (res['total_tax_amount'] ?? res['taxes_amount'] ?? res['tax'] as num?)?.toDouble();
        _calculatedExtraCharges = (res['service_total'] ?? res['extra_charges'] as num?)?.toDouble();
        _calculatedDiscount = (res['discount_amount'] ?? res['discount'] as num?)?.toDouble();
        _calculatedGrandTotal = (res['total'] ?? res['grand_total'] as num?)?.toDouble();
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

      final effectiveTableId = _selectedTable?.id ?? 0;
      final effectiveTableNum = _selectedTable?.tableNumber ?? (_orderType == 'pickup' ? 'Pickup' : 'Delivery');

      // Otherwise, create new Order & KOT via POST /api/v1/waiter/pos/orders
      order ??= await _api.submitOrder(
        tableId: effectiveTableId,
        tableNumber: effectiveTableNum,
        waiterId: waiterId,
        waiterName: waiterName,
        guestCount: _guestCount,
        notes: _orderNotes.isNotEmpty ? _orderNotes : null,
        items: itemsJson,
      );

      if (order != null) {
        _audio.playSuccess();
        final finishedTableId = _selectedTable?.id;
        _cart.clear();
        _orderNotes = '';
        _calculatedGrandTotal = null;
        // Keep table active state in sync if a table was used
        if (_selectedTable != null) {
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
