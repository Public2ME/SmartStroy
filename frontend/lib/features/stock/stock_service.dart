import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';
import 'package:smartstroy_frontend/features/stock/stock_models.dart';

class StockService {
  const StockService(this._authService);

  final AuthService _authService;

  Future<List<StockCategoryRecord>> listCategories() async {
    final response = await _authService.apiRequest('GET', '/stock/categories');
    return _parseList(response, StockCategoryRecord.fromJson);
  }

  Future<StockInventoryOverview> getInventoryOverview() async {
    final response = await _authService.apiRequest('GET', '/stock/overview');
    if (response is! Map<String, dynamic>) {
      throw const FormatException('Некорректный ответ сводки склада.');
    }
    return StockInventoryOverview.fromJson(response);
  }

  Future<void> createCategory({
    required String name,
    required String description,
  }) async {
    await _authService.apiRequest(
      'POST',
      '/stock/categories',
      body: {'name': name, 'description': description},
    );
  }

  Future<void> updateCategory({
    required String id,
    required String name,
    required String description,
  }) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/categories/${Uri.encodeComponent(id)}',
      body: {'name': name, 'description': description},
    );
  }

  Future<void> deleteCategory(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/stock/categories/${Uri.encodeComponent(id)}',
    );
  }

  Future<List<StockItemRecord>> listItems(String categoryId) async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/categories/${Uri.encodeComponent(categoryId)}/items',
    );
    return _parseList(response, StockItemRecord.fromJson);
  }

  Future<void> createItem(String categoryId, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'POST',
      '/stock/categories/${Uri.encodeComponent(categoryId)}/items',
      body: data,
    );
  }

  Future<void> updateItem(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/items/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> deleteItem(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/stock/items/${Uri.encodeComponent(id)}',
    );
  }

  Future<List<StockWarehouseRecord>> listWarehouses() async {
    final response = await _authService.apiRequest('GET', '/stock/warehouses');
    return _parseList(response, StockWarehouseRecord.fromJson);
  }

  Future<List<StockWarehouseRecord>> listWarehouseOptions() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/warehouse-options',
    );
    return _parseList(response, StockWarehouseRecord.fromJson);
  }

  Future<List<StockStorekeeperOption>> listStorekeepers() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/storekeepers',
    );
    return _parseList(response, StockStorekeeperOption.fromJson);
  }

  Future<void> createWarehouse(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/warehouses', body: data);
  }

  Future<void> updateWarehouse(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/warehouses/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> deleteWarehouse(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/stock/warehouses/${Uri.encodeComponent(id)}',
    );
  }

  Future<List<StockSupplierOption>> listSuppliers() async {
    final response = await _authService.apiRequest('GET', '/stock/suppliers');
    return _parseList(response, StockSupplierOption.fromJson);
  }

  Future<void> receive(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/receipts', body: data);
  }

  Future<List<StockShipmentItemOption>> listShipmentItems() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/shipment-items',
    );
    return _parseList(response, StockShipmentItemOption.fromJson);
  }

  Future<List<BuyerRecord>> listShipmentBuyers() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/shipment-buyers',
    );
    return _parseList(response, BuyerRecord.fromJson);
  }

  Future<List<StockShipmentRecord>> listShipments() async {
    final response = await _authService.apiRequest('GET', '/stock/shipments');
    return _parseList(response, StockShipmentRecord.fromJson);
  }

  Future<void> createShipment(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/shipments', body: data);
  }

  Future<void> updateShipment(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/shipments/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> updateShipmentTtnDetails(
    String id,
    Map<String, Object?> data,
  ) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/shipments/${Uri.encodeComponent(id)}/ttn-details',
      body: data,
    );
  }

  Future<void> priceShipment(
    String id,
    List<Map<String, Object?>> lines,
  ) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/shipments/${Uri.encodeComponent(id)}/pricing',
      body: {'lines': lines},
    );
  }

  Future<void> confirmShipment(
    String id, {
    required String action,
    required List<Map<String, Object?>> lines,
  }) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/shipments/${Uri.encodeComponent(id)}/confirmation',
      body: {'action': action, 'lines': lines},
    );
  }

  Future<void> deleteShipment(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/stock/shipments/${Uri.encodeComponent(id)}',
    );
  }

  List<T> _parseList<T>(dynamic response, T Function(StockJson) fromJson) {
    if (response is! List) {
      throw const FormatException('Некорректный ответ складского учета.');
    }
    return response.whereType<Map<String, dynamic>>().map(fromJson).toList();
  }
}
