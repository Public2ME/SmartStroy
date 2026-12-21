import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/warehouse/warehouse_models.dart';

class WarehouseService {
  const WarehouseService(this._authService);

  final AuthService _authService;

  Future<WarehouseSnapshot> load(String month) async {
    final payload = await _authService.apiRequest(
      'GET',
      '/warehouse?month=$month',
    );
    if (payload is! Map<String, dynamic>) {
      throw const FormatException('Некорректный ответ сервера склада.');
    }
    return WarehouseSnapshot.fromJson(payload);
  }

  Future<void> updatePipe(String id, Map<String, Object?> changes) async {
    await _authService.apiRequest(
      'PATCH',
      '/warehouse/pipes/${Uri.encodeComponent(id)}',
      body: changes,
    );
  }

  Future<void> createIncoming(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/warehouse/incoming', body: data);
  }

  Future<void> createShipment(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/warehouse/shipments', body: data);
  }

  Future<void> moveConsumable(Map<String, Object?> data) async {
    await _authService.apiRequest(
      'POST',
      '/warehouse/consumables/movements',
      body: data,
    );
  }

  Future<void> saveSalary(String month, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PUT',
      '/warehouse/salary/$month',
      body: data,
    );
  }
}
