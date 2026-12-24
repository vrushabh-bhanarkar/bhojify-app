/// Waiter App API Reference Endpoints
/// Base URL: {{baseUrl}}/api/v1/waiter
/// All protected endpoints require:
/// - Authorization: Bearer `<sanctum_token>`
/// - Optional X-Branch-Id: `<branch_id>`
class ApiEndpoints {
  ApiEndpoints._();

  static const String base = '/api/v1/waiter';

  // -------------------------------------------------------------
  // 1. Authentication & Context
  // -------------------------------------------------------------
  static const String login = '$base/login';
  static const String me = '$base/me';
  static const String switchBranch = '$base/switch-branch';
  static const String logout = '$base/logout';
  static const String notificationsSummary = '$base/notifications/summary';

  // -------------------------------------------------------------
  // 2. Table Section APIs
  // -------------------------------------------------------------
  static String tables({bool all = false}) =>
      all ? '$base/tables?all=true' : '$base/tables';

  static String tableDetail(dynamic id) => '$base/tables/$id';
  static String tableLock(dynamic id) => '$base/tables/$id/lock';
  static String tableUnlock(dynamic id) => '$base/tables/$id/unlock';
  static String tableForceUnlock(dynamic id) => '$base/tables/$id/force-unlock';
  static String tableOrders(dynamic id) => '$base/tables/$id/orders';
  static String assignWaiter(dynamic id) => '$base/tables/$id/assign-waiter';
  static String removeWaiterAssignment(dynamic id) => '$base/tables/$id/assign-waiter';
  static const String todayReservations = '$base/reservations/today';
  static const String waiterRequests = '$base/waiter-requests';
  static String completeWaiterRequest(dynamic id) =>
      '$base/waiter-requests/$id/complete';
  static const String waiters = '$base/waiters';
  static const String tableAssignments = '$base/table-assignments';

  // -------------------------------------------------------------
  // 3. POS Section APIs
  // -------------------------------------------------------------
  static const String posMenus = '$base/pos/menus';

  static String posCategories({int? menuId}) =>
      menuId != null ? '$base/pos/categories?menu_id=$menuId' : '$base/pos/categories';

  static String posItems({
    int? categoryId,
    int? menuId,
    String? search,
    String? type,
  }) {
    final params = <String>[];
    if (categoryId != null) params.add('category_id=$categoryId');
    if (menuId != null) params.add('menu_id=$menuId');
    if (search != null && search.isNotEmpty) {
      params.add('search=${Uri.encodeComponent(search)}');
    }
    if (type != null && type.isNotEmpty) params.add('type=$type');
    return params.isEmpty ? '$base/pos/items' : '$base/pos/items?${params.join('&')}';
  }

  static String posItemDetail(dynamic id) => '$base/pos/items/$id';
  static const String posOrderTypes = '$base/pos/order-types';
  static const String posTaxes = '$base/pos/taxes';
  static String posExtraCharges(String orderType) =>
      '$base/pos/extra-charges/$orderType';

  static String posCustomers({String? search}) =>
      search != null && search.isNotEmpty
          ? '$base/pos/customers?search=${Uri.encodeComponent(search)}'
          : '$base/pos/customers';

  static const String posCreateCustomer = '$base/pos/customers';
  static const String posPhoneCodes = '$base/pos/phone-codes';
  static const String posCalculateTotal = '$base/pos/calculate-total';
  static const String posOrders = '$base/pos/orders';
  static String posAddKot(dynamic id) => '$base/pos/orders/$id/kot';
  static String posOrderDetail(dynamic id) => '$base/pos/orders/$id';
  static String posUpdateOrderStatus(dynamic id) => '$base/pos/orders/$id/status';
  static String posCancelOrder(dynamic id) => '$base/pos/orders/$id/cancel';
  static String posRemoveItem(dynamic orderId, dynamic itemId) =>
      '$base/pos/orders/$orderId/items/$itemId';
  static const String posUnpaidTables = '$base/pos/unpaid-tables';
  static const String posMergeTables = '$base/pos/merge-tables';
  static String posUpdateOrderWaiter(dynamic orderId) =>
      '$base/pos/orders/$orderId/waiter';
  static const String pendingConfirmations = '$base/pos/pending-confirmations';
  static String confirmKot(dynamic id) => '$base/pos/kots/$id/confirm';
  static String updateKotStatus(dynamic id) => '$base/pos/kots/$id/status';
  static String orderBill(dynamic id) => '$base/pos/orders/$id/bill';
  static String orderTip(dynamic id) => '$base/pos/orders/$id/tip';
  static String orderPayment(dynamic id) => '$base/pos/orders/$id/payment';
  static const String posOffers = '$base/pos/offers';
  static String orderOffer(dynamic id) => '$base/pos/orders/$id/offer';

  // -------------------------------------------------------------
  // Legacy / Backward Compatibility Aliases
  // -------------------------------------------------------------
  static const String posWaiters = '/api/pos/waiters';
  static const String ajaxWaiters = '/ajax/pos/waiters';
  static String updateOrderWaiter(dynamic orderId) =>
      '/api/pos/orders/$orderId/update-waiter';
  static String ajaxUpdateOrderWaiter(dynamic orderId) =>
      '/ajax/pos/orders/$orderId/update-waiter';
  static String orderWaiterStatus(String uuid) => '/orders/$uuid/waiter/status';
  static String orderWaiterAccept(String uuid) => '/orders/$uuid/waiter/accept';
  static String orderWaiterDecline(String uuid) => '/orders/$uuid/waiter/decline';
  static String waiterRequestDetail(dynamic id) => '/waiter-requests/$id';
  static String waiterRequestEdit(dynamic id) => '/waiter-requests/$id/edit';
  static String updateWaiterRequest(dynamic id) => '/waiter-requests/$id';
  static const String bootstrap = '/api/bootstrap';
  static const String offlineOrders = '/api/bootstrap/offline/orders';
  static const String submitOrder = '/api/pos/orders';
  static const String ajaxSubmitOrder = '/ajax/pos/orders';
  static const String recentOrders = '/orders/recent';
  static const String ajaxPosItems = '/ajax/pos/items';
  static const String ajaxPosCategories = '/ajax/pos/categories';
  static String partnerOrders([String? status]) =>
      status != null && status.isNotEmpty
          ? '/api/partner/orders/$status'
          : '/api/partner/orders';
  static const String assignWaiterToTable = '/api/pos/tables/assign-waiter';
}
