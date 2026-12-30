import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/stock/retail_stock_models.dart';

class RetailStockService {
  const RetailStockService(this._authService);

  final AuthService _authService;

  Future<List<RetailWarehouse>> listWarehouses() async =>
      _list('warehouses', RetailWarehouse.fromJson);

  Future<List<RetailUnit>> listUnits() async =>
      _list('units', RetailUnit.fromJson);

  Future<RetailInventorySummary> getSummary() async =>
      RetailInventorySummary.fromJson(
        _map(await _authService.apiRequest('GET', '/stock/retail/summary')),
      );

  Future<List<RetailReceipt>> listReceipts() async =>
      _list('receipts', RetailReceipt.fromJson);

  Future<List<RetailShipment>> listShipments() async =>
      _list('shipments', RetailShipment.fromJson);

  Future<List<RetailConsumable>> listConsumables() async =>
      _list('consumables', RetailConsumable.fromJson);

  Future<RetailPayroll> getPayroll(String month) async =>
      RetailPayroll.fromJson(
        _map(
          await _authService.apiRequest(
            'GET',
            '/stock/retail/payroll?month=${Uri.encodeQueryComponent(month)}',
          ),
        ),
      );

  Future<void> createReceipt(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/retail/receipts', body: data);
  }

  Future<void> updateUnitStatus(String id, String status) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/retail/units/${Uri.encodeComponent(id)}/status',
      body: {'status': status},
    );
  }

  Future<void> createShipment(String unitId, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'POST',
      '/stock/retail/units/${Uri.encodeComponent(unitId)}/shipments',
      body: data,
    );
  }

  Future<void> createConsumableMovement(
    String code,
    Map<String, Object?> data,
  ) async {
    await _authService.apiRequest(
      'POST',
      '/stock/retail/consumables/${Uri.encodeComponent(code)}/movements',
      body: data,
    );
  }

  Future<void> updatePayrollBase(
    String month,
    Map<String, Object?> data,
  ) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/retail/payroll/${Uri.encodeComponent(month)}/base',
      body: data,
    );
  }

  Future<void> updatePayrollRecord(
    String month,
    String employeeId,
    Map<String, Object?> data,
  ) async {
    await _authService.apiRequest(
      'PATCH',
      '/stock/retail/payroll/${Uri.encodeComponent(month)}/${Uri.encodeComponent(employeeId)}',
      body: data,
    );
  }

  Future<List<T>> _list<T>(String path, T Function(RetailJson) parse) async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/retail/$path',
    );
    if (response is! List) {
      throw FormatException('Некорректный ответ списка: $path.');
    }
    return response
        .whereType<Map>()
        .map((item) => parse(Map<String, dynamic>.from(item)))
        .toList();
  }

  RetailJson _map(dynamic response) {
    if (response is! Map) {
      throw const FormatException('Некорректный ответ складского модуля.');
    }
    return Map<String, dynamic>.from(response);
  }
}
