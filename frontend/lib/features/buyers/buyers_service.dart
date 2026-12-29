import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/buyers/buyer_model.dart';

class BuyersService {
  const BuyersService(this._authService);

  final AuthService _authService;

  Future<List<BuyerRecord>> list() async {
    final response = await _authService.apiRequest('GET', '/buyers');
    if (response is! List) {
      throw const FormatException(
        'Некорректный ответ справочника покупателей.',
      );
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(BuyerRecord.fromJson)
        .toList();
  }

  Future<List<BuyerRecord>> listArchive() async {
    final response = await _authService.apiRequest('GET', '/buyers/archive');
    if (response is! List) {
      throw const FormatException('Некорректный ответ архива покупателей.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(BuyerRecord.fromJson)
        .toList();
  }

  Future<void> create(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/buyers', body: data);
  }

  Future<BuyerRecord> createAndReturn(Map<String, Object?> data) async {
    final response = await _authService.apiRequest(
      'POST',
      '/buyers',
      body: data,
    );
    if (response is! Map<String, dynamic>) {
      throw const FormatException('Некорректный ответ покупателя.');
    }
    return BuyerRecord.fromJson(response);
  }

  Future<void> update(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/buyers/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> delete(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/buyers/${Uri.encodeComponent(id)}',
    );
  }

  Future<void> restore(String id) async {
    await _authService.apiRequest(
      'POST',
      '/buyers/${Uri.encodeComponent(id)}/restore',
    );
  }
}
