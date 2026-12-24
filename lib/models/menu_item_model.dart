import '../core/services/storage_service.dart';

class CategoryModel {
  final int id;
  final String name;
  final String? icon;
  final int itemCount;

  const CategoryModel({
    required this.id,
    required this.name,
    this.icon,
    this.itemCount = 0,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    String catName = 'Category';
    if (json['category_name'] is Map) {
      catName = json['category_name']['en']?.toString() ??
          (json['category_name'] as Map).values.firstOrNull?.toString() ??
          'Category';
    } else if (json['name'] != null && json['name'].toString().isNotEmpty) {
      catName = json['name'].toString();
    } else if (json['category_name'] != null) {
      catName = json['category_name'].toString();
    }

    final rawCount = json['count'] ?? json['items_count'];
    final count = rawCount is int ? rawCount : int.tryParse(rawCount?.toString() ?? '0') ?? 0;

    return CategoryModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: catName,
      icon: json['category_image_url']?.toString() ?? json['icon']?.toString(),
      itemCount: count,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'count': itemCount,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class MenuItemModel {
  final int id;
  final int categoryId;
  final String categoryName;
  final int? menuId;
  final String name;
  final double price;
  final String description;
  final String? image;
  final String type; // 'veg', 'non_veg', 'egg', 'all'
  final bool isAvailable;
  final List<dynamic> variations;
  final List<dynamic> modifierGroups;

  const MenuItemModel({
    required this.id,
    required this.categoryId,
    this.categoryName = '',
    this.menuId,
    required this.name,
    required this.price,
    this.description = '',
    this.image,
    this.type = 'non_veg',
    this.isAvailable = true,
    this.variations = const [],
    this.modifierGroups = const [],
  });

  bool get isVeg => type.toLowerCase() == 'veg';
  bool get isNonVeg {
    final t = type.toLowerCase();
    return t == 'non_veg' || t == 'non-veg';
  }
  bool get isEgg => type.toLowerCase() == 'egg';

  bool get hasCustomizations {
    if (variations.isNotEmpty) return true;
    for (final g in modifierGroups) {
      if (g is Map) {
        final opts = g['options'] ?? g['modifiers'];
        if (opts is List && opts.isNotEmpty) return true;
      } else {
        return true;
      }
    }
    return false;
  }

  factory MenuItemModel.fromJson(Map<String, dynamic> json) {
    List<dynamic> vars = [];
    if (json['variations'] is List) vars = json['variations'];

    List<dynamic> mods = [];
    if (json['modifier_groups'] is List) {
      mods = json['modifier_groups'];
    } else if (json['modifiers'] is List) {
      mods = json['modifiers'];
    }

    String catName = '';
    if (json['category_name'] is Map) {
      catName = (json['category_name'] as Map)['en']?.toString() ??
          (json['category_name'] as Map).values.firstOrNull?.toString() ??
          '';
    } else if (json['category_name'] != null && json['category_name'].toString().isNotEmpty) {
      catName = json['category_name'].toString();
    } else if (json['category'] is Map) {
      final c = json['category'] as Map;
      if (c['category_name'] is Map) {
        catName = c['category_name']['en']?.toString() ?? '';
      } else {
        catName = c['category_name']?.toString() ?? c['name']?.toString() ?? '';
      }
    }

    final rawCatId = json['item_category_id'] ?? json['category_id'];
    final parsedCatId = rawCatId is int ? rawCatId : int.tryParse(rawCatId?.toString() ?? '1') ?? 1;

    final available = json['in_stock'] ?? json['is_available'];
    final isAvail = available == null || available == true || available == 1 || available == '1';

    return MenuItemModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      categoryId: parsedCatId,
      categoryName: catName,
      menuId: json['menu_id'] is int
          ? json['menu_id']
          : int.tryParse(json['menu_id']?.toString() ?? ''),
      name: json['item_name']?.toString() ??
          json['name']?.toString() ??
          'Item',
      price: json['price'] is num
          ? (json['price'] as num).toDouble()
          : double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      description: json['description']?.toString() ?? '',
      image: json['item_photo_url']?.toString() ??
          json['image_url']?.toString() ??
          json['photo_url']?.toString() ??
          (json['image'] != null && json['image'].toString().startsWith('http')
              ? json['image'].toString()
              : (json['image'] != null && json['image'].toString().isNotEmpty
                  ? '${_resolveItemPhotoBase()}/user-uploads/item/${json['image']}'
                  : null)),
      type: json['type']?.toString().toLowerCase() ??
          (json['is_veg'] == true ? 'veg' : 'non_veg'),
      isAvailable: isAvail,
      variations: vars,
      modifierGroups: mods,
    );
  }

  static String _resolveItemPhotoBase() {
    try {
      return StorageService.instance.baseOrigin;
    } catch (_) {
      return 'https://bhojify.45-129-86-101.nip.io';
    }
  }

  MenuItemModel copyWith({
    int? id,
    int? categoryId,
    String? categoryName,
    int? menuId,
    String? name,
    double? price,
    String? description,
    String? image,
    String? type,
    bool? isAvailable,
    List<dynamic>? variations,
    List<dynamic>? modifierGroups,
  }) {
    return MenuItemModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      menuId: menuId ?? this.menuId,
      name: name ?? this.name,
      price: price ?? this.price,
      description: description ?? this.description,
      image: image ?? this.image,
      type: type ?? this.type,
      isAvailable: isAvailable ?? this.isAvailable,
      variations: variations ?? this.variations,
      modifierGroups: modifierGroups ?? this.modifierGroups,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category_id': categoryId,
      'category_name': categoryName,
      'menu_id': menuId,
      'name': name,
      'price': price,
      'description': description,
      'image': image,
      'type': type,
      'is_available': isAvailable,
      'variations': variations,
      'modifier_groups': modifierGroups,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MenuItemModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class CartItemModel {
  final MenuItemModel item;
  int quantity;
  String notes;
  int? selectedVariationId;
  String? selectedVariationName;
  double? selectedVariationPrice;
  List<dynamic> selectedModifiers;
  List<Map<String, dynamic>> selectedModifierDetails;

  CartItemModel({
    required this.item,
    this.quantity = 1,
    this.notes = '',
    this.selectedVariationId,
    this.selectedVariationName,
    this.selectedVariationPrice,
    this.selectedModifiers = const [],
    this.selectedModifierDetails = const [],
  });

  String get cartKey {
    final sortedMods = selectedModifiers.map((e) => e.toString()).toList()..sort();
    return '${item.id}:${selectedVariationId ?? 0}:${sortedMods.join(',')}';
  }

  double get modifiersPrice => selectedModifierDetails.fold<double>(
        0.0,
        (sum, m) => sum + ((m['price'] as num?)?.toDouble() ?? double.tryParse(m['price']?.toString() ?? '') ?? 0.0),
      );

  double get unitPrice => (selectedVariationPrice ?? item.price) + modifiersPrice;

  double get subtotal => unitPrice * quantity;

  Map<String, dynamic> toOrderItemJson() {
    return {
      'menu_item_id': item.id,
      'item_id': item.id,
      'id': item.id,
      'name': item.name,
      'price': unitPrice,
      'amount': subtotal,
      'quantity': quantity,
      'note': notes,
      'notes': notes,
      'variant_id': selectedVariationId ?? 0,
      if (selectedVariationId != null) 'variation_id': selectedVariationId,
      'modifier_ids': selectedModifiers,
      if (selectedModifiers.isNotEmpty) 'modifiers': selectedModifiers,
    };
  }
}
