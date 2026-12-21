import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/suppliers/supplier_model.dart';

class SuppliersService {
  const SuppliersService(this._authService);

  final AuthService _authService;

  Future<List<SupplierRecord>> list() async {
    final response = await _authService.apiRequest('GET', '/suppliers');
    if (response is! List) {
      throw const FormatException(
        'Некорректный ответ справочника поставщиков.',
      );
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(SupplierRecord.fromJson)
        .toList();
  }

  Future<void> create(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/suppliers', body: data);
  }

  Future<void> update(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/suppliers/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> delete(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/suppliers/${Uri.encodeComponent(id)}',
    );
  }
}
