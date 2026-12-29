import 'package:smartstroy_frontend/features/auth/auth_service.dart';

class MbpItem {
  const MbpItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.quantity,
  });

  factory MbpItem.fromJson(Map<String, dynamic> json) => MbpItem(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    unit: json['unit']?.toString() ?? '',
    quantity: json['quantity']?.toString() ?? '0',
  );

  final String id;
  final String name;
  final String unit;
  final String quantity;
}

class MbpEmployee {
  const MbpEmployee({required this.id, required this.fullName});

  factory MbpEmployee.fromJson(Map<String, dynamic> json) => MbpEmployee(
    id: json['id']?.toString() ?? '',
    fullName: json['fullName']?.toString() ?? '',
  );

  final String id;
  final String fullName;
}

class MbpMovementRecord {
  const MbpMovementRecord({
    required this.id,
    required this.type,
    required this.itemId,
    required this.itemName,
    required this.unit,
    required this.employeeId,
    required this.employeeName,
    required this.quantity,
    required this.note,
    required this.occurredAt,
  });

  factory MbpMovementRecord.fromJson(Map<String, dynamic> json) {
    final item = json['item'] as Map<String, dynamic>? ?? const {};
    final employee = json['employee'] as Map<String, dynamic>? ?? const {};
    return MbpMovementRecord(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      itemId: item['id']?.toString() ?? '',
      itemName: item['name']?.toString() ?? '',
      unit: item['unit']?.toString() ?? '',
      employeeId: employee['id']?.toString(),
      employeeName: employee['fullName']?.toString(),
      quantity: json['quantity']?.toString() ?? '0',
      note: json['note']?.toString() ?? '',
      occurredAt: DateTime.parse(json['occurredAt'] as String),
    );
  }

  final String id;
  final String type;
  final String itemId;
  final String itemName;
  final String unit;
  final String? employeeId;
  final String? employeeName;
  final String quantity;
  final String note;
  final DateTime occurredAt;
}

class MbpService {
  const MbpService(this._authService);

  final AuthService _authService;

  Future<List<MbpItem>> listItems() async {
    final response = await _authService.apiRequest('GET', '/stock/mbp');
    if (response is! List) {
      throw const FormatException('Некорректный ответ по учету МБП.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(MbpItem.fromJson)
        .toList();
  }

  Future<List<MbpEmployee>> listEmployees() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/mbp/employees',
    );
    if (response is! List) {
      throw const FormatException('Некорректный список сотрудников.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(MbpEmployee.fromJson)
        .toList();
  }

  Future<List<MbpMovementRecord>> listMovements() async {
    final response = await _authService.apiRequest(
      'GET',
      '/stock/mbp/movements',
    );
    if (response is! List) {
      throw const FormatException('Некорректный журнал движений МБП.');
    }
    return response
        .whereType<Map<String, dynamic>>()
        .map(MbpMovementRecord.fromJson)
        .toList();
  }

  Future<void> receive(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/mbp/receipts', body: data);
  }

  Future<void> updateItem(String id, Map<String, Object?> data) async {
    await _authService.apiRequest('PATCH', '/stock/mbp/$id', body: data);
  }

  Future<void> deleteItem(String id) async {
    await _authService.apiRequest('DELETE', '/stock/mbp/$id');
  }

  Future<void> issue(Map<String, Object?> data) async {
    await _authService.apiRequest('POST', '/stock/mbp/issues', body: data);
  }

  Future<void> issueBatch(List<Map<String, Object?>> items) async {
    await _authService.apiRequest(
      'POST',
      '/stock/mbp/issues/bulk',
      body: {'items': items},
    );
  }
}
