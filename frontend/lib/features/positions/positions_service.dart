import 'package:smartstroy_frontend/features/auth/auth_service.dart';
import 'package:smartstroy_frontend/features/positions/position_category.dart';
import 'package:smartstroy_frontend/features/positions/position_item.dart';

class PositionsService {
  const PositionsService(this._authService);

  final AuthService _authService;

  Future<List<PositionCategory>> list() async {
    final response = await _authService.apiRequest(
      'GET',
      '/position-categories',
    );
    if (response is! List) {
      throw const FormatException('Некорректный ответ категорий позиций.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(PositionCategory.fromJson)
        .toList();
  }

  Future<PositionItemPage> listItems(
    String categoryId, {
    required int offset,
    required int limit,
    String search = '',
  }) async {
    final parameters = <String, String>{
      'offset': '$offset',
      'limit': '$limit',
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };
    final path =
        '/position-categories/${Uri.encodeComponent(categoryId)}/items'
        '?${Uri(queryParameters: parameters).query}';
    final response = await _authService.apiRequest('GET', path);
    if (response is! Map<String, dynamic> || response['items'] is! List) {
      throw const FormatException('Некорректный ответ сортамента.');
    }
    return PositionItemPage(
      items: (response['items'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(PositionItem.fromJson)
          .toList(),
      total: response['total'] is int ? response['total'] as int : 0,
    );
  }

  Future<void> createItem(String categoryId, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'POST',
      '/position-categories/${Uri.encodeComponent(categoryId)}/items',
      body: data,
    );
  }

  Future<void> updateItem(
    String categoryId,
    String itemId,
    Map<String, Object?> data,
  ) async {
    await _authService.apiRequest(
      'PATCH',
      '/position-categories/${Uri.encodeComponent(categoryId)}'
          '/items/${Uri.encodeComponent(itemId)}',
      body: data,
    );
  }

  Future<void> deleteItem(String categoryId, String itemId) async {
    await _authService.apiRequest(
      'DELETE',
      '/position-categories/${Uri.encodeComponent(categoryId)}'
          '/items/${Uri.encodeComponent(itemId)}',
    );
  }

  Future<void> create(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/position-categories', body: data);
  }

  Future<void> update(String id, Map<String, Object?> data) async {
    await _authService.apiRequest(
      'PATCH',
      '/position-categories/${Uri.encodeComponent(id)}',
      body: data,
    );
  }

  Future<void> delete(String id) async {
    await _authService.apiRequest(
      'DELETE',
      '/position-categories/${Uri.encodeComponent(id)}',
    );
  }
}
